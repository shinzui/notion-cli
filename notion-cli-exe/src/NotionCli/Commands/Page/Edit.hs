-- | Pure request building for @ntn page edit@.
--
-- The handler reads files and stdin, then hands the flags to
-- 'buildEditRequest', which enforces every combination rule so it can be
-- unit tested without Notion.
module NotionCli.Commands.Page.Edit
  ( EditInputs (..),
    EditUsageError (..),
    MatchProblem (..),
    buildEditRequest,
    decodeReplaceFile,
    diagnoseMismatches,
    renderMismatch,
    requestUpdates,
    summarizeNotionMessage,
  )
where

import Control.Monad (when)
import Data.Aeson ((.:), (.:?))
import Data.Aeson qualified as Aeson
import Data.Aeson.Types qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Maybe (catMaybes, isJust)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector qualified as Vector
import Notion.V1.Pages (ContentUpdate, InsertPosition (..), UpdatePageMarkdown (..))
import Notion.V1.Pages qualified as Pages

-- | Flags with file contents already read. 'replaceFileUpdates' is the
-- decoded --replace-file (Nothing when the flag is absent); 'content' is
-- --content or the contents of --content-file.
data EditInputs = EditInputs
  { replaceOlds :: [Text],
    replaceNews :: [Text],
    replaceFileUpdates :: Maybe [ContentUpdate],
    replaceAll :: Bool,
    replaceRange :: Maybe Text,
    insertAfter :: Maybe Text,
    insertStart :: Bool,
    insertEnd :: Bool,
    content :: Maybe Text,
    -- | How many of --content / --content-file were given.
    contentSourceCount :: Int,
    allowDeletingContent :: Bool
  }

newtype EditUsageError = EditUsageError Text
  deriving stock (Eq, Show)

-- | Why a search string would not apply to the current page markdown.
data MatchProblem
  = NotFound Text
  | MultipleMatches Text Int
  deriving stock (Eq, Show)

data Operation
  = OpReplace
  | OpReplaceRange Text
  | OpInsertAfter Text
  | OpInsertStart
  | OpInsertEnd

buildEditRequest :: EditInputs -> Either EditUsageError UpdatePageMarkdown
buildEditRequest inputs@EditInputs {replaceOlds, replaceNews, replaceFileUpdates, replaceAll, replaceRange, insertAfter, insertStart, insertEnd, allowDeletingContent} = do
  let usesReplaceFlags = not (null replaceOlds)
      usesReplaceFile = isJust replaceFileUpdates
      selected =
        catMaybes
          [ if usesReplaceFlags || usesReplaceFile then Just OpReplace else Nothing,
            OpReplaceRange <$> replaceRange,
            OpInsertAfter <$> insertAfter,
            if insertStart then Just OpInsertStart else Nothing,
            if insertEnd then Just OpInsertEnd else Nothing
          ]
  when (not usesReplaceFlags && not (null replaceNews)) $
    usage "--with requires a matching --replace"
  op <- case selected of
    [single] -> Right single
    _ -> usage "choose exactly one of --replace, --replace-file, --replace-range, --insert-after, --insert-start, --insert-end"
  case op of
    OpReplace -> buildReplace inputs
    OpReplaceRange selection -> do
      rejectReplaceOnly
      markdown <- requireSelectionAndContent selection
      Right $
        ReplaceContentRange
          Pages.ReplaceContentRangeRequest
            { Pages.content = markdown,
              Pages.contentRange = selection,
              Pages.allowDeletingContent = deletingFlag
            }
    OpInsertAfter selection -> do
      rejectReplaceOnly
      rejectDeleting
      markdown <- requireSelectionAndContent selection
      Right $ insert markdown (Just selection) Nothing
    OpInsertStart -> do
      rejectReplaceOnly
      rejectDeleting
      markdown <- requireContent
      Right $ insert markdown Nothing (Just InsertAtStart)
    OpInsertEnd -> do
      rejectReplaceOnly
      rejectDeleting
      markdown <- requireContent
      Right $ insert markdown Nothing (Just InsertAtEnd)
  where
    deletingFlag = if allowDeletingContent then Just True else Nothing
    rejectReplaceOnly =
      when replaceAll $ usage "--replace-all can only be used with --replace or --replace-file"
    rejectDeleting =
      when allowDeletingContent $ usage "--allow-deleting-content cannot be used with insert operations"
    requireContent = case (contentSourceCount inputs, content inputs) of
      (1, Just markdown) -> Right markdown
      (0, _) -> usage "this operation needs --content or --content-file"
      _ -> usage "give only one of --content and --content-file"
    requireSelectionAndContent selection = do
      when (Text.null selection) $ usage "the selection must not be empty"
      requireContent
    insert markdown after position =
      InsertContent Pages.InsertContentRequest {Pages.content = markdown, Pages.after = after, Pages.position = position}

buildReplace :: EditInputs -> Either EditUsageError UpdatePageMarkdown
buildReplace EditInputs {replaceOlds, replaceNews, replaceFileUpdates, replaceAll, contentSourceCount, allowDeletingContent} = do
  updates <- case replaceFileUpdates of
    Just fileUpdates
      | not (null replaceOlds) -> usage "--replace/--with and --replace-file cannot be combined"
      | otherwise -> Right (map applyReplaceAllDefault fileUpdates)
    Nothing -> do
      when (length replaceOlds /= length replaceNews) $
        usage "--replace and --with must be given the same number of times"
      Right (zipWith mkUpdate replaceOlds replaceNews)
  when (contentSourceCount > 0) $
    usage "--content and --content-file cannot be used with --replace or --replace-file"
  when (any (Text.null . updateOld) updates) $
    usage "--replace values must not be empty"
  when (null updates) $
    usage "--replace-file must contain at least one replacement"
  when (length updates > 100) $
    usage "at most 100 replacements can be sent in one edit"
  Right $
    UpdateContent
      Pages.UpdateContentRequest
        { Pages.contentUpdates = Vector.fromList updates,
          Pages.allowDeletingContent = if allowDeletingContent then Just True else Nothing
        }
  where
    replaceAllFlag = if replaceAll then Just True else Nothing
    mkUpdate old new =
      Pages.ContentUpdate {Pages.oldStr = old, Pages.newStr = new, Pages.replaceAllMatches = replaceAllFlag}
    applyReplaceAllDefault update@Pages.ContentUpdate {Pages.replaceAllMatches = explicit} =
      case explicit of
        Just _ -> update
        Nothing -> update {Pages.replaceAllMatches = replaceAllFlag}

usage :: Text -> Either EditUsageError a
usage = Left . EditUsageError

updateOld :: ContentUpdate -> Text
updateOld Pages.ContentUpdate {Pages.oldStr = old} = old

-- | Decode a --replace-file: a JSON array of objects with string fields
-- @old_str@ and @new_str@ and an optional boolean @replace_all_matches@.
decodeReplaceFile :: LBS.ByteString -> Either Text [ContentUpdate]
decodeReplaceFile bytes =
  case Aeson.eitherDecode bytes of
    Left err -> Left (prefix <> Text.pack err)
    Right value -> case Aeson.parseEither parseUpdates value of
      Left err -> Left (prefix <> Text.pack err)
      Right updates -> Right updates
  where
    prefix = "--replace-file must be a JSON array of {\"old_str\", \"new_str\", \"replace_all_matches\"?} objects: "
    parseUpdates = Aeson.withArray "replacements" (traverse parseUpdate . Vector.toList)
    parseUpdate = Aeson.withObject "replacement" $ \o -> do
      old <- o .: "old_str"
      new <- o .: "new_str"
      replaceAllMatches <- o .:? "replace_all_matches"
      pure Pages.ContentUpdate {Pages.oldStr = old, Pages.newStr = new, Pages.replaceAllMatches = replaceAllMatches}

-- | Report each update whose search string does not occur exactly once in
-- the page markdown (or at least once when replace_all_matches is set).
diagnoseMismatches :: Text -> [ContentUpdate] -> [MatchProblem]
diagnoseMismatches pageMarkdown = concatMap check
  where
    check Pages.ContentUpdate {Pages.oldStr = old, Pages.replaceAllMatches = allMatches}
      | Text.null old = []
      | n == 0 = [NotFound old]
      | n > 1 && allMatches /= Just True = [MultipleMatches old n]
      | otherwise = []
      where
        n = Text.count old pageMarkdown

-- | One stderr line per problem; newlines in the search string are escaped
-- so each problem stays on one line.
renderMismatch :: MatchProblem -> Text
renderMismatch = \case
  NotFound old -> "  not found: " <> quote old
  MultipleMatches old n -> "  matches " <> Text.pack (show n) <> " times (use --replace-all): " <> quote old
  where
    quote s = "\"" <> Text.replace "\n" "\\n" s <> "\""

requestUpdates :: UpdatePageMarkdown -> Maybe [ContentUpdate]
requestUpdates = \case
  UpdateContent Pages.UpdateContentRequest {Pages.contentUpdates = updates} -> Just (Vector.toList updates)
  _ -> Nothing

-- | Notion's selector errors embed the whole current page after
-- @<target>@; keep only the part before it.
summarizeNotionMessage :: Text -> Text
summarizeNotionMessage message =
  case Text.breakOn marker message of
    (before, rest) | not (Text.null rest) -> before
    _ -> message
  where
    marker = " in current version of the page <target>"
