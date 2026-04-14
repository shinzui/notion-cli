module NotionCli.Commands.Comment.Print (
    printComments,
    printCommentsJson,
    printCreatedComment,
    printCreatedCommentJson,
) where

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
import Notion.V1.Comments (CommentObject (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.RichText (RichText (..))
import Notion.V1.Users (UserReference (..))

printComments :: (Text -> IO Text) -> Vector CommentObject -> IO ()
printComments resolveUser comments
    | Vector.null comments = Text.putStrLn "No comments found."
    | otherwise = Vector.forM_ comments $ \comment -> do
        printComment resolveUser comment
        Text.putStrLn ""

printComment :: (Text -> IO Text) -> CommentObject -> IO ()
printComment resolveUser CommentObject{createdTime, createdBy, richText} = do
    let UserReference{id = UUID userId} = createdBy
        timestamp = formatTimestamp createdTime
        body = extractCommentText richText
    displayName <- resolveUser userId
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
commentToJson CommentObject{id = commentId, parent, createdTime, createdBy, richText, discussionId} =
    let UserReference{id = UUID userId} = createdBy
     in Aeson.object
            [ ("id", Aeson.toJSON commentId)
            , ("parent", Aeson.toJSON parent)
            , ("discussion_id", Aeson.toJSON discussionId)
            , ("created_time", String $ formatTimestamp createdTime)
            , ("created_by", String userId)
            , ("text", String $ extractCommentText richText)
            ]

extractCommentText :: Vector RichText -> Text
extractCommentText = Text.concat . Vector.toList . Vector.map (\RichText{plainText} -> plainText)

printCreatedComment :: CommentObject -> IO ()
printCreatedComment CommentObject{id = UUID commentId, richText} = do
    let body = extractCommentText richText
    Text.putStrLn $ "Created comment " <> commentId <> ": " <> body

printCreatedCommentJson :: CommentObject -> IO ()
printCreatedCommentJson comment =
    LBS.putStrLn $ Aeson.Pretty.encodePretty $ commentToJson comment

formatTimestamp :: POSIXTime -> Text
formatTimestamp t = Text.pack $ formatTime defaultTimeLocale "%Y-%m-%d %H:%M" (posixSecondsToUTCTime t)
