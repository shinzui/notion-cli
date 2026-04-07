module NotionCli.Commands.Kit (
    KitCommand (..),
    kitCommandParser,
    handleKitCommand,
)
where

import Control.Exception (IOException, try)
import Control.Monad (forM)
import Data.Aeson (eitherDecodeFileStrict')
import Data.List (isPrefixOf, isSuffixOf)
import Data.Text qualified as T
import Data.Text.IO qualified as TIO
import NotionCli.Fzf (Candidate (..), FzfResult (..), detectFzfConfig, isFzfAvailable, runFzf, withAnsi, withHeight, withNoSort, withPrompt)
import NotionCli.Prelude
import NotionCli.Pretty (bold, dim)
import Options.Applicative
import System.Directory (
    copyFile,
    createDirectoryIfMissing,
    doesDirectoryExist,
    doesFileExist,
    getCurrentDirectory,
    getHomeDirectory,
    listDirectory,
    removeDirectoryRecursive,
    removeFile,
 )
import System.Exit (ExitCode (..), exitFailure)
import System.FilePath (takeFileName, (</>))
import System.IO (hPutStrLn, stderr)
import System.Process (readProcessWithExitCode)

--------------------------------------------------------------------------------
-- Types
--------------------------------------------------------------------------------

data KitCommand
    = KitList
    | KitInstall !KitInstallOpts
    | KitUpdate !KitUpdateOpts
    | KitUninstall !KitUninstallOpts
    | KitStatus
    deriving stock (Show)

data KitInstallOpts = KitInstallOpts
    { itemName :: !(Maybe Text)
    , projectScope :: !Bool
    }
    deriving stock (Generic, Show)

data KitUpdateOpts = KitUpdateOpts
    { itemName :: !(Maybe Text)
    }
    deriving stock (Generic, Show)

data KitUninstallOpts = KitUninstallOpts
    { itemName :: !Text
    , projectScope :: !Bool
    }
    deriving stock (Generic, Show)

data KitScope
    = UserScope
    | ProjectScope
    deriving stock (Show)

--------------------------------------------------------------------------------
-- Manifest types
--------------------------------------------------------------------------------

data KitManifest = KitManifest
    { version :: !Int
    , skills :: ![SkillEntry]
    , agents :: ![AgentEntry]
    }
    deriving stock (Generic, Show)
    deriving anyclass (FromJSON)

data SkillEntry = SkillEntry
    { name :: !Text
    , description :: !Text
    , path :: !Text
    , files :: ![Text]
    }
    deriving stock (Generic, Show)
    deriving anyclass (FromJSON)

data AgentEntry = AgentEntry
    { name :: !Text
    , description :: !Text
    , path :: !Text
    }
    deriving stock (Generic, Show)
    deriving anyclass (FromJSON)

data KitItem
    = KitSkillItem !SkillEntry
    | KitAgentItem !AgentEntry

--------------------------------------------------------------------------------
-- Constants
--------------------------------------------------------------------------------

defaultKitRepoUrl :: String
defaultKitRepoUrl = "https://github.com/shinzui/notion-kit.git"

--------------------------------------------------------------------------------
-- Parsers
--------------------------------------------------------------------------------

kitCommandParser :: Parser KitCommand
kitCommandParser =
    hsubparser
        ( command "list" (info (pure KitList) (progDesc "List available skills and subagents"))
            <> command "install" (info installParser (progDesc "Install a skill or subagent"))
            <> command "update" (info updateParser (progDesc "Update installed skills and subagents"))
            <> command "uninstall" (info uninstallParser (progDesc "Uninstall a skill or subagent"))
            <> command "status" (info (pure KitStatus) (progDesc "Show installed skills and subagents"))
        )
        <|> pure KitList

installParser :: Parser KitCommand
installParser =
    KitInstall
        <$> ( KitInstallOpts
                <$> optional (strArgument (metavar "NAME" <> help "Name of the skill or subagent to install (omit for interactive selection)"))
                <*> switch (long "project" <> help "Install to project scope (.ntn/agents/) instead of user scope")
            )

updateParser :: Parser KitCommand
updateParser =
    KitUpdate
        <$> ( KitUpdateOpts
                <$> optional (strArgument (metavar "NAME" <> help "Name of a specific item to update (default: all)"))
            )

uninstallParser :: Parser KitCommand
uninstallParser =
    KitUninstall
        <$> ( KitUninstallOpts
                <$> strArgument (metavar "NAME" <> help "Name of the skill or subagent to uninstall")
                <*> switch (long "project" <> help "Uninstall from project scope (.ntn/agents/) instead of user scope")
            )

--------------------------------------------------------------------------------
-- Command dispatch
--------------------------------------------------------------------------------

handleKitCommand :: KitCommand -> IO ()
handleKitCommand = \case
    KitList -> listAvailable
    KitInstall (KitInstallOpts n proj) -> installItem n (scopeFromBool proj)
    KitUpdate (KitUpdateOpts n) -> updateKit n
    KitUninstall (KitUninstallOpts n proj) -> uninstallItem n (scopeFromBool proj)
    KitStatus -> kitStatus

scopeFromBool :: Bool -> KitScope
scopeFromBool True = ProjectScope
scopeFromBool False = UserScope

--------------------------------------------------------------------------------
-- kit list
--------------------------------------------------------------------------------

listAvailable :: IO ()
listAvailable = do
    repoDir <- ensureKitRepo
    manifest <- loadManifest repoDir
    let sk = skills manifest
        ag = agents manifest
    if null sk && null ag
        then TIO.putStrLn "No items available in the kit."
        else do
            unless (null sk) $ do
                TIO.putStrLn "Skills:"
                let maxLen = maximum $ map (T.length . skillName) sk
                mapM_ (printEntry maxLen . skillNameDesc) sk
            unless (null ag) $ do
                unless (null sk) (TIO.putStrLn "")
                TIO.putStrLn "Agents:"
                let maxLen = maximum $ map (T.length . agentNameOf) ag
                mapM_ (printEntry maxLen . agentNameDesc) ag
  where
    printEntry maxLen (n, desc) =
        TIO.putStrLn $ "  " <> T.justifyLeft (maxLen + 2) ' ' n <> desc

--------------------------------------------------------------------------------
-- kit install
--------------------------------------------------------------------------------

formatKitCandidate :: KitItem -> Candidate KitItem
formatKitCandidate item =
    Candidate
        { candidateDisplay = display
        , candidateValue = item
        }
  where
    display = case item of
        KitSkillItem entry ->
            bold (skillName entry) <> "  " <> dim "skill" <> "  " <> dim (skillDesc entry)
        KitAgentItem entry ->
            bold (agentNameOf entry) <> "  " <> dim "agent" <> "  " <> dim (agentDesc entry)

selectKitItem :: KitManifest -> IO KitItem
selectKitItem manifest = do
    fzfConfig <- detectFzfConfig
    if isFzfAvailable fzfConfig
        then do
            let items =
                    map KitSkillItem (skills manifest)
                        ++ map KitAgentItem (agents manifest)
                candidates = map formatKitCandidate items
                opts =
                    withPrompt "install kit item> "
                        <> withHeight "40%"
                        <> withAnsi
                        <> withNoSort
            result <- runFzf fzfConfig opts candidates
            case result of
                FzfSelected item -> pure item
                FzfNoMatch -> do
                    hPutStrLn stderr "No items available in the kit."
                    exitFailure
                FzfCancelled -> exitFailure
                FzfError msg -> do
                    hPutStrLn stderr $ "Error: " <> T.unpack msg
                    exitFailure
        else do
            hPutStrLn stderr "No item name specified. Install fzf for interactive selection: https://github.com/junegunn/fzf"
            hPutStrLn stderr "Usage: ntn kit install NAME"
            exitFailure

installItem :: Maybe Text -> KitScope -> IO ()
installItem mName scope = do
    repoDir <- ensureKitRepo
    manifest <- loadManifest repoDir
    item <- case mName of
        Just itemN -> case lookupItem itemN manifest of
            Nothing -> do
                hPutStrLn stderr $ "Error: '" <> T.unpack itemN <> "' not found in kit manifest."
                exitFailure
            Just i -> pure i
        Nothing -> selectKitItem manifest
    doInstall repoDir item scope
    let (typeLabel, itemN) = case item of
            KitSkillItem entry -> ("skill", skillName entry)
            KitAgentItem entry -> ("agent", agentNameOf entry)
    targetBase <- resolveTargetDir scope
    TIO.putStrLn $
        "Installed " <> typeLabel <> " '" <> itemN <> "' to " <> T.pack targetBase

doInstall :: FilePath -> KitItem -> KitScope -> IO ()
doInstall repoDir (KitSkillItem entry) scope = do
    targetBase <- resolveTargetDir scope
    let targetDir = targetBase </> ".claude" </> "skills" </> T.unpack (skillName entry)
    createDirectoryIfMissing True targetDir
    mapM_ (copySkillFile repoDir entry targetDir) (files entry)
doInstall repoDir (KitAgentItem entry) scope = do
    targetBase <- resolveTargetDir scope
    let agentDir = targetBase </> ".claude" </> "agents"
        srcFile = repoDir </> T.unpack (agentPathOf entry)
        dstFile = agentDir </> takeFileName (T.unpack (agentPathOf entry))
    createDirectoryIfMissing True agentDir
    copyFile srcFile dstFile

copySkillFile :: FilePath -> SkillEntry -> FilePath -> Text -> IO ()
copySkillFile repoDir entry targetDir fileName =
    let src = repoDir </> T.unpack (skillPathOf entry) </> T.unpack fileName
        dst = targetDir </> T.unpack fileName
     in copyFile src dst

--------------------------------------------------------------------------------
-- kit update
--------------------------------------------------------------------------------

updateKit :: Maybe Text -> IO ()
updateKit mName = do
    cacheDir <- kitCacheDir
    exists <- doesDirectoryExist cacheDir
    if exists
        then do
            pullKitRepo cacheDir
            TIO.putStrLn "Kit repository updated."
        else do
            _ <- ensureKitRepo
            TIO.putStrLn "Kit repository cloned."
    manifest <- loadManifest =<< kitCacheDir
    case mName of
        Just n -> do
            reinstallIfPresent n UserScope manifest
            reinstallIfPresent n ProjectScope manifest
        Nothing ->
            reinstallAllPresent manifest

reinstallIfPresent :: Text -> KitScope -> KitManifest -> IO ()
reinstallIfPresent n scope manifest = do
    installed <- isInstalled n scope
    when installed $
        case lookupItem n manifest of
            Nothing -> pure ()
            Just item -> do
                repoDir <- kitCacheDir
                doInstall repoDir item scope
                TIO.putStrLn $ "Updated '" <> n <> "' (" <> scopeLabel scope <> ")"

reinstallAllPresent :: KitManifest -> IO ()
reinstallAllPresent manifest = do
    let allNames =
            map skillName (skills manifest)
                ++ map agentNameOf (agents manifest)
    repoDir <- kitCacheDir
    updated <- fmap sum $ forM allNames $ \n -> do
        userInstalled <- isInstalled n UserScope
        projectInstalled <- isInstalled n ProjectScope
        let count = (if userInstalled then 1 else 0) + (if projectInstalled then 1 else 0) :: Int
        when userInstalled $
            case lookupItem n manifest of
                Nothing -> pure ()
                Just item -> doInstall repoDir item UserScope
        when projectInstalled $
            case lookupItem n manifest of
                Nothing -> pure ()
                Just item -> doInstall repoDir item ProjectScope
        pure count
    TIO.putStrLn $ "Updated " <> T.pack (show updated) <> " item(s)."

--------------------------------------------------------------------------------
-- kit uninstall
--------------------------------------------------------------------------------

uninstallItem :: Text -> KitScope -> IO ()
uninstallItem n scope = do
    targetBase <- resolveTargetDir scope
    let skillDir = targetBase </> ".claude" </> "skills" </> T.unpack n
        agentFile = targetBase </> ".claude" </> "agents" </> T.unpack n <> ".md"
    skillExists <- doesDirectoryExist skillDir
    agentExists <- doesFileExist agentFile
    case (skillExists, agentExists) of
        (True, _) -> do
            removeDirectoryRecursive skillDir
            TIO.putStrLn $ "Uninstalled skill '" <> n <> "' from " <> scopeLabel scope <> " scope."
        (_, True) -> do
            removeFile agentFile
            TIO.putStrLn $ "Uninstalled agent '" <> n <> "' from " <> scopeLabel scope <> " scope."
        _ ->
            TIO.putStrLn $ "'" <> n <> "' is not installed in " <> scopeLabel scope <> " scope."

--------------------------------------------------------------------------------
-- kit status
--------------------------------------------------------------------------------

kitStatus :: IO ()
kitStatus = do
    userDir <- resolveTargetDir UserScope
    projectDir <- resolveTargetDir ProjectScope
    userItems <- scanInstalled userDir
    projectItems <- scanInstalled projectDir
    let allItems =
            map (\(n, t) -> (n, t, "user" :: Text)) userItems
                ++ map (\(n, t) -> (n, t, "project" :: Text)) projectItems
    if null allItems
        then TIO.putStrLn "No kit items installed."
        else do
            let nameW = max 4 $ maximum $ map (\(n, _, _) -> T.length n) allItems
                typeW = max 4 $ maximum $ map (\(_, t, _) -> T.length t) allItems
                hdr =
                    T.justifyLeft (nameW + 2) ' ' "NAME"
                        <> T.justifyLeft (typeW + 2) ' ' "TYPE"
                        <> "SCOPE"
            TIO.putStrLn hdr
            mapM_ (printStatusRow nameW typeW) allItems

printStatusRow :: Int -> Int -> (Text, Text, Text) -> IO ()
printStatusRow nameW typeW (n, t, s) =
    TIO.putStrLn $
        T.justifyLeft (nameW + 2) ' ' n
            <> T.justifyLeft (typeW + 2) ' ' t
            <> s

scanInstalled :: FilePath -> IO [(Text, Text)]
scanInstalled baseDir = do
    skillItems <- scanSkills (baseDir </> ".claude" </> "skills")
    agentItems <- scanAgents (baseDir </> ".claude" </> "agents")
    pure (skillItems ++ agentItems)

scanSkills :: FilePath -> IO [(Text, Text)]
scanSkills dir = do
    exists <- doesDirectoryExist dir
    if exists
        then do
            entries <- listDirectory dir
            pure $ map (\e -> (T.pack e, "skill")) $ filter (not . ("." `isPrefixOf`)) entries
        else pure []

scanAgents :: FilePath -> IO [(Text, Text)]
scanAgents dir = do
    exists <- doesDirectoryExist dir
    if exists
        then do
            entries <- listDirectory dir
            let mdFiles = filter (\f -> ".md" `isSuffixOf` f && not ("." `isPrefixOf` f)) entries
            pure $ map (\f -> (T.pack (take (length f - 3) f), "agent")) mdFiles
        else pure []

--------------------------------------------------------------------------------
-- Git operations
--------------------------------------------------------------------------------

ensureKitRepo :: IO FilePath
ensureKitRepo = do
    cacheDir <- kitCacheDir
    exists <- doesDirectoryExist (cacheDir </> ".git")
    if exists
        then do
            pullKitRepo cacheDir
            pure cacheDir
        else do
            TIO.putStrLn "Fetching notion-kit..."
            createDirectoryIfMissing True cacheDir
            (exitCode, _, errOut) <-
                readProcessWithExitCode
                    "git"
                    ["clone", "--depth", "1", defaultKitRepoUrl, cacheDir]
                    ""
            case exitCode of
                ExitSuccess -> pure cacheDir
                ExitFailure _ -> do
                    manifestExists <- doesFileExist (cacheDir </> "kit.json")
                    if manifestExists
                        then do
                            hPutStrLn stderr $ "Warning: git clone failed, using cached data. " <> errOut
                            pure cacheDir
                        else do
                            hPutStrLn stderr $ "Error: Failed to fetch notion-kit: " <> errOut
                            exitFailure

pullKitRepo :: FilePath -> IO ()
pullKitRepo cacheDir = do
    result <-
        try @IOException $
            readProcessWithExitCode "git" ["-C", cacheDir, "pull", "--ff-only", "--quiet"] ""
    case result of
        Right (ExitSuccess, _, _) -> pure ()
        Right (ExitFailure _, _, errOut) ->
            hPutStrLn stderr $ "Warning: git pull failed, using cached data. " <> errOut
        Left e ->
            hPutStrLn stderr $ "Warning: git pull failed: " <> show e

--------------------------------------------------------------------------------
-- Manifest operations
--------------------------------------------------------------------------------

loadManifest :: FilePath -> IO KitManifest
loadManifest repoDir = do
    let manifestPath = repoDir </> "kit.json"
    exists <- doesFileExist manifestPath
    unless exists $ do
        hPutStrLn stderr "Error: kit.json not found in notion-kit repository."
        exitFailure
    result <- eitherDecodeFileStrict' manifestPath
    case result of
        Left err -> do
            hPutStrLn stderr $ "Error: Failed to parse kit.json: " <> err
            exitFailure
        Right m -> pure m

lookupItem :: Text -> KitManifest -> Maybe KitItem
lookupItem n manifest =
    case filter (\e -> skillName e == n) (skills manifest) of
        (s : _) -> Just (KitSkillItem s)
        [] -> case filter (\e -> agentNameOf e == n) (agents manifest) of
            (a : _) -> Just (KitAgentItem a)
            [] -> Nothing

--------------------------------------------------------------------------------
-- Directory helpers
--------------------------------------------------------------------------------

kitCacheDir :: IO FilePath
kitCacheDir = do
    home <- getHomeDirectory
    pure (home </> ".cache" </> "ntn" </> "kit")

resolveTargetDir :: KitScope -> IO FilePath
resolveTargetDir UserScope = do
    home <- getHomeDirectory
    pure (home </> ".config" </> "ntn" </> "agents")
resolveTargetDir ProjectScope = do
    cwd <- getCurrentDirectory
    pure (cwd </> ".ntn" </> "agents")

scopeLabel :: KitScope -> Text
scopeLabel UserScope = "user"
scopeLabel ProjectScope = "project"

isInstalled :: Text -> KitScope -> IO Bool
isInstalled n scope = do
    targetBase <- resolveTargetDir scope
    let skillDir = targetBase </> ".claude" </> "skills" </> T.unpack n
        agentFile = targetBase </> ".claude" </> "agents" </> T.unpack n <> ".md"
    skillExists <- doesDirectoryExist skillDir
    agentExists <- doesFileExist agentFile
    pure (skillExists || agentExists)

--------------------------------------------------------------------------------
-- Record field accessors (avoid DuplicateRecordFields ambiguity)
--------------------------------------------------------------------------------

skillName :: SkillEntry -> Text
skillName (SkillEntry n _ _ _) = n

skillPathOf :: SkillEntry -> Text
skillPathOf (SkillEntry _ _ p _) = p

agentNameOf :: AgentEntry -> Text
agentNameOf (AgentEntry n _ _) = n

agentPathOf :: AgentEntry -> Text
agentPathOf (AgentEntry _ _ p) = p

skillNameDesc :: SkillEntry -> (Text, Text)
skillNameDesc (SkillEntry n d _ _) = (n, d)

agentNameDesc :: AgentEntry -> (Text, Text)
agentNameDesc (AgentEntry n d _) = (n, d)

skillDesc :: SkillEntry -> Text
skillDesc (SkillEntry _ d _ _) = d

agentDesc :: AgentEntry -> Text
agentDesc (AgentEntry _ d _) = d
