module NotionCli.Commands.Comment.Print
  ( printComments,
    printDiscussionComments,
    printCommentsJson,
    printCreatedComment,
    printCreatedCommentJson,
    createdCommentLine,
    createdCommentJson,
    commentAuthorLabel,
  )
where

import Data.Aeson (Value (..))
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Time.Clock.POSIX (POSIXTime, posixSecondsToUTCTime)
import Data.Time.Format (defaultTimeLocale, formatTime)
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.Comments (CommentDisplayName (CommentDisplayName, resolvedName), CommentObject (..), CommentResponse (..))
import Notion.V1.Common (Parent (..), UUID (..))
import Notion.V1.RichText (RichText (..))
import Notion.V1.Users (UserReference (..))

printComments :: (Text -> IO Text) -> Vector CommentObject -> IO ()
printComments resolveUser comments
  | Vector.null comments = Text.putStrLn "No comments found."
  | otherwise = Vector.forM_ comments $ \comment -> do
      printComment resolveUser comment
      Text.putStrLn ""

-- | Keep first-seen discussion order and the API's order within each thread.
printDiscussionComments :: (Text -> IO Text) -> Vector CommentObject -> IO ()
printDiscussionComments resolveUser comments
  | Vector.null comments = Text.putStrLn "No comments found."
  | otherwise = go comments
  where
    key CommentObject {parent, discussionId = UUID did} = (Aeson.toJSON parent, did)
    go remaining = case Vector.uncons remaining of
      Nothing -> pure ()
      Just (first@CommentObject {parent, discussionId = UUID did}, _) -> do
        let (thread, rest) = Vector.partition ((== key first) . key) remaining
            label = case parent of
              PageParent {pageId = UUID pid} -> "Page " <> pid
              BlockParent {blockId = UUID bid} -> "Block " <> bid
              _ -> "Parent " <> Text.pack (show parent)
        Text.putStrLn $ label <> " — discussion " <> did
        printComments resolveUser thread
        go rest

printComment :: (Text -> IO Text) -> CommentObject -> IO ()
printComment resolveUser comment@CommentObject {createdTime, richText} = do
  let timestamp = formatTimestamp createdTime
      body = extractCommentText richText
  displayName <- commentAuthorLabel resolveUser comment
  Text.putStrLn $ displayName <> " (" <> timestamp <> "):"
  Text.putStrLn $ "  " <> body

printCommentsJson :: Vector CommentObject -> IO ()
printCommentsJson comments =
  LBS.putStrLn $
    Aeson.Pretty.encodePretty $
      Aeson.object
        [ ("comments", Array $ Vector.map commentToJson comments)
        ]

commentToJson :: CommentObject -> Value
commentToJson CommentObject {id = commentId, parent, createdTime, createdBy, richText, discussionId, displayName} =
  let UserReference {id = UUID userId} = createdBy
   in Aeson.object $
        [ ("id", Aeson.toJSON commentId),
          ("parent", Aeson.toJSON parent),
          ("discussion_id", Aeson.toJSON discussionId),
          ("created_time", String $ formatTimestamp createdTime),
          ("created_by", String userId),
          ("text", String $ extractCommentText richText)
        ]
          <> maybe [] (\label -> [("display_name", Aeson.toJSON label)]) displayName

-- | Server-resolved author labels do not require users-directory access.
commentAuthorLabel :: (Text -> IO Text) -> CommentObject -> IO Text
commentAuthorLabel resolveUser CommentObject {displayName, createdBy = UserReference {id = UUID userId}} =
  case displayName of
    Just CommentDisplayName {resolvedName = Just label}
      | not (Text.null (Text.strip label)) -> pure label
    _ -> resolveUser userId

extractCommentText :: Vector RichText -> Text
extractCommentText = Text.concat . Vector.toList . Vector.map (\RichText {plainText} -> plainText)

printCreatedComment :: CommentResponse -> IO ()
printCreatedComment = Text.putStrLn . createdCommentLine

createdCommentLine :: CommentResponse -> Text
createdCommentLine = \case
  FullComment CommentObject {id = UUID commentId, richText} -> do
    let body = extractCommentText richText
    "Created comment " <> commentId <> ": " <> body
  PartialComment (UUID commentId) ->
    "Created comment " <> commentId <> " (details unavailable)"

printCreatedCommentJson :: CommentResponse -> IO ()
printCreatedCommentJson = LBS.putStrLn . Aeson.Pretty.encodePretty . createdCommentJson

createdCommentJson :: CommentResponse -> Value
createdCommentJson = \case
  FullComment comment -> commentToJson comment
  PartialComment commentId ->
    Aeson.object [("id", Aeson.toJSON commentId), ("partial", Bool True)]

formatTimestamp :: POSIXTime -> Text
formatTimestamp t = Text.pack $ formatTime defaultTimeLocale "%Y-%m-%d %H:%M" (posixSecondsToUTCTime t)
