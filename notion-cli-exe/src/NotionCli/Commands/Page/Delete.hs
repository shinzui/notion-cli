-- | Confirmation and execution of reversible page deletion.
module NotionCli.Commands.Page.Delete
  ( ConfirmationPolicy (..),
    confirmationPolicy,
    approvesDeletion,
    confirmPageDeletion,
    trashRequest,
    runPageDelete,
  )
where

import Control.Exception (catch, throwIO)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as TextIO
import Notion.V1.Common (UUID (..))
import Notion.V1.Pages (PageObject (..), UpdatePage, mkUpdatePage)
import Notion.V1.Pages qualified as Pages
import NotionCli.Commands.Page.Print (extractTitle)
import NotionCli.Commands.Page.Types (PageDeleteOpts (..))
import System.Exit (exitFailure)
import System.IO (Handle, hFlush)
import System.IO.Error (isEOFError)

data ConfirmationPolicy = Approve | Prompt | Refuse
  deriving stock (Eq, Show)

confirmationPolicy :: Bool -> Bool -> ConfirmationPolicy
confirmationPolicy yes isTerminal
  | yes = Approve
  | isTerminal = Prompt
  | otherwise = Refuse

approvesDeletion :: Maybe Text -> Bool
approvesDeletion = maybe False ((`elem` ["y", "yes"]) . Text.toCaseFold . Text.strip)

-- | Only EOF is cancellation; other input failures propagate before any write.
confirmPageDeletion :: Bool -> Bool -> Handle -> Handle -> Text -> Text -> IO Bool
confirmPageDeletion yes isTerminal input errors title canonicalId =
  case confirmationPolicy yes isTerminal of
    Approve -> pure True
    Refuse -> do
      TextIO.hPutStrLn errors "Error: page delete requires terminal stdin for confirmation; pass --yes to delete noninteractively."
      exitFailure
    Prompt -> do
      TextIO.hPutStr errors $ "Move page " <> Text.pack (show title) <> " (" <> canonicalId <> ") to trash? [y/N] "
      hFlush errors
      answer <-
        (Just <$> TextIO.hGetLine input) `catch` \err ->
          if isEOFError err then pure Nothing else throwIO err
      pure (approvesDeletion answer)

trashRequest :: UpdatePage
trashRequest = (mkUpdatePage Map.empty) {Pages.inTrash = Just True}

-- | Callbacks keep the real resolve/retrieve/confirm/update path testable.
runPageDelete :: Bool -> Handle -> Handle -> Handle -> (Text -> IO Text) -> (UUID -> IO PageObject) -> (UUID -> UpdatePage -> IO PageObject) -> PageDeleteOpts -> IO ()
runPageDelete isTerminal input output errors resolve retrieve update PageDeleteOpts {pageId, yes} = do
  -- Refuse a piped invocation even if the page is already in trash.
  case confirmationPolicy yes isTerminal of
    Refuse -> do
      _ <- confirmPageDeletion yes isTerminal input errors "" ""
      pure ()
    _ -> pure ()
  resolvedId <- resolve pageId
  PageObject {id = canonicalId@(UUID idText), properties, inTrash} <- retrieve (UUID resolvedId)
  let title = extractTitle properties
      identity = title <> " (" <> idText <> ")"
  if inTrash
    then TextIO.hPutStrLn output $ "Page already in trash: " <> identity
    else do
      approved <- confirmPageDeletion yes isTerminal input errors title idText
      if approved
        then do
          _ <- update canonicalId trashRequest
          TextIO.hPutStrLn output $ "Trashed page: " <> identity
        else TextIO.hPutStrLn output "Cancelled; page was not trashed."
