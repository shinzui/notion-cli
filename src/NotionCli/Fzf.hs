module NotionCli.Fzf (
    -- * Config
    FzfConfig (..),
    detectFzfConfig,
    isFzfAvailable,

    -- * Options
    FzfOpts,
    withPrompt,
    withHeader,
    withPreview,
    withHeight,
    withAnsi,
    withNoSort,

    -- * Candidates and Results
    Candidate (..),
    FzfResult (..),

    -- * Running
    runFzf,
) where

import Control.Exception (SomeException, try)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import NotionCli.Prelude
import System.Directory (findExecutable)
import System.Exit (ExitCode (..))
import System.IO (IOMode (..), hClose, hGetContents, hIsTerminalDevice, hPutStrLn, openFile, stdin, stdout)
import System.Process (CreateProcess (..), StdStream (..), createProcess, proc, waitForProcess)
import Text.Read (readMaybe)

-- | Runtime capability detection for fzf.
data FzfConfig = FzfConfig
    { fzfBinary :: !FilePath
    , fzfAvailable :: !Bool
    , stdinIsTerminal :: !Bool
    , stdoutIsTerminal :: !Bool
    , ttyAvailable :: !Bool
    }
    deriving stock (Show)

-- | Detect fzf availability and terminal capabilities.
detectFzfConfig :: IO FzfConfig
detectFzfConfig = do
    mFzf <- findExecutable "fzf"
    stdinTerm <- hIsTerminalDevice stdin
    stdoutTerm <- hIsTerminalDevice stdout
    ttyOk <- checkTtyAvailable
    pure
        FzfConfig
            { fzfBinary = fromMaybe "fzf" mFzf
            , fzfAvailable = isJust mFzf
            , stdinIsTerminal = stdinTerm
            , stdoutIsTerminal = stdoutTerm
            , ttyAvailable = ttyOk
            }

{- | Check whether @\/dev\/tty@ can be opened for reading.

This matters because fzf can read user input directly from the terminal
device even when stdin is piped, enabling use inside shell pipelines.
-}
checkTtyAvailable :: IO Bool
checkTtyAvailable = do
    result <- try @SomeException $ openFile "/dev/tty" ReadMode
    case result of
        Left _ -> pure False
        Right h -> hClose h >> pure True

{- | Returns 'True' when fzf is installed and a terminal is reachable
(either stdin is a terminal or @\/dev\/tty@ is available).
-}
isFzfAvailable :: FzfConfig -> Bool
isFzfAvailable cfg = fzfAvailable cfg && (stdinIsTerminal cfg || ttyAvailable cfg)

{- | Composable fzf options. Combine with '<>'.

'Maybe' fields are right-biased (the rightmost 'Just' wins).
'Bool' fields are sticky-true (once set, they stay set).
-}
data FzfOpts = FzfOpts
    { fzfPrompt :: !(Maybe Text)
    , fzfHeader :: !(Maybe Text)
    , fzfPreview :: !(Maybe Text)
    , fzfHeight :: !(Maybe Text)
    , fzfAnsi :: !Bool
    , fzfNoSort :: !Bool
    }
    deriving stock (Show)

instance Semigroup FzfOpts where
    a <> b =
        FzfOpts
            { fzfPrompt = fzfPrompt b <|> fzfPrompt a
            , fzfHeader = fzfHeader b <|> fzfHeader a
            , fzfPreview = fzfPreview b <|> fzfPreview a
            , fzfHeight = fzfHeight b <|> fzfHeight a
            , fzfAnsi = fzfAnsi a || fzfAnsi b
            , fzfNoSort = fzfNoSort a || fzfNoSort b
            }
      where
        (<|>) :: Maybe a -> Maybe a -> Maybe a
        (<|>) Nothing y = y
        (<|>) x _ = x

instance Monoid FzfOpts where
    mempty = FzfOpts Nothing Nothing Nothing Nothing False False

withPrompt :: Text -> FzfOpts
withPrompt p = mempty{fzfPrompt = Just p}

withHeader :: Text -> FzfOpts
withHeader h = mempty{fzfHeader = Just h}

withPreview :: Text -> FzfOpts
withPreview p = mempty{fzfPreview = Just p}

withHeight :: Text -> FzfOpts
withHeight h = mempty{fzfHeight = Just h}

withAnsi :: FzfOpts
withAnsi = mempty{fzfAnsi = True}

withNoSort :: FzfOpts
withNoSort = mempty{fzfNoSort = True}

-- | Convert options to fzf command-line arguments.
optsToArgs :: FzfOpts -> [String]
optsToArgs opts =
    concat
        [ maybe [] (\p -> ["--prompt", Text.unpack p]) (fzfPrompt opts)
        , maybe [] (\h -> ["--header", Text.unpack h]) (fzfHeader opts)
        , maybe [] (\p -> ["--preview", Text.unpack p]) (fzfPreview opts)
        , maybe [] (\h -> ["--height", Text.unpack h]) (fzfHeight opts)
        , ["--ansi" | fzfAnsi opts]
        , ["--no-sort" | fzfNoSort opts]
        ]

-- | A selectable item in the fzf list.
data Candidate a = Candidate
    { candidateDisplay :: !Text
    , candidateValue :: !a
    }
    deriving stock (Show, Functor)

-- | The result of an fzf selection.
data FzfResult a
    = -- | The user selected an item.
      FzfSelected !a
    | -- | No matches found (exit code 1).
      FzfNoMatch
    | -- | The user cancelled (Escape or Ctrl-C, exit code 130).
      FzfCancelled
    | -- | An error occurred.
      FzfError !Text
    deriving stock (Show, Functor)

{- | Run fzf with the given options and candidates.

Returns the selected candidate's value, or a status indicating
what happened (no match, cancellation, or error).
-}
runFzf :: FzfConfig -> FzfOpts -> [Candidate a] -> IO (FzfResult a)
runFzf _ _ [] = pure FzfNoMatch
runFzf cfg _ _ | not (isFzfAvailable cfg) = pure $ FzfError "fzf is not available"
runFzf cfg opts candidates = do
    let indexed = zip [0 :: Int ..] candidates
        valueMap = Map.fromList [(i, candidateValue c) | (i, c) <- indexed]
        inputLines = [show i <> "\t" <> Text.unpack (candidateDisplay c) | (i, c) <- indexed]
        args = ["-1", "--with-nth=2.."] ++ optsToArgs opts
        processSpec =
            (proc (fzfBinary cfg) args)
                { std_in = CreatePipe
                , std_out = CreatePipe
                , std_err = Inherit
                , delegate_ctlc = True
                }
    result <- try @SomeException $ do
        (Just hIn, Just hOut, _, ph) <- createProcess processSpec
        mapM_ (hPutStrLn hIn) inputLines
        hClose hIn
        outputStr <- hGetContents hOut
        exitCode <- waitForProcess ph
        let output = Text.strip (Text.pack outputStr)
        pure (exitCode, output)
    case result of
        Left err -> pure $ FzfError (Text.pack $ show err)
        Right (exitCode, output) -> case exitCode of
            ExitSuccess -> pure $ parseSelection valueMap output
            ExitFailure 1 -> pure FzfNoMatch
            ExitFailure 130 -> pure FzfCancelled
            ExitFailure n -> pure $ FzfError ("fzf exited with code " <> Text.pack (show n))

-- | Parse the index from fzf output and look up the value.
parseSelection :: Map Int a -> Text -> FzfResult a
parseSelection valueMap output =
    let indexText = Text.takeWhile (/= '\t') output
     in case readMaybe (Text.unpack indexText) of
            Nothing -> FzfError "failed to parse fzf selection"
            Just idx -> case Map.lookup idx valueMap of
                Nothing -> FzfError "fzf selection index out of range"
                Just val -> FzfSelected val
