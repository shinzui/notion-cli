module NotionCli.Commands.CommentTest
  ( tests,
  )
where

import Data.Aeson qualified as Aeson
import Data.Aeson.Key (Key)
import Data.Aeson.KeyMap qualified as KeyMap
import Data.Vector qualified as Vector
import Notion.V1.Comments (CommentObject (..), CommentResponse (..))
import Notion.V1.Common (ObjectType (..), Parent (..), UUID (..))
import Notion.V1.Users (UserReference (..))
import NotionCli.Commands.Comment.Print (createdCommentJson, createdCommentLine)
import NotionCli.Commands.Comment.Request (buildCommentRequest)
import NotionCli.RichText (mkPlainRichText)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Comment"
    [ testCase "plain mode sends rich_text only" $
        assertKeys ["parent", "rich_text"] ["markdown", "discussion_id"] $
          Aeson.toJSON (buildCommentRequest targetParent Nothing False "plain"),
      testCase "Markdown mode sends markdown only" $
        assertKeys ["parent", "markdown"] ["rich_text", "discussion_id"] $
          Aeson.toJSON (buildCommentRequest targetParent Nothing True "**bold**"),
      testCase "discussion reply omits parent" $
        assertKeys ["discussion_id", "markdown"] ["parent", "rich_text"] $
          Aeson.toJSON (buildCommentRequest targetParent (Just "discussion") True "reply"),
      testCase "plain reply preserves literal syntax and omits parent" $ do
        let body = "**bold** `code` [link](https://example.com)"
            request = Aeson.toJSON (buildCommentRequest targetParent (Just "discussion") False body)
        assertKeys ["discussion_id", "rich_text"] ["parent", "markdown"] request
        jsonField "rich_text" request @?= Just (Aeson.toJSON [mkPlainRichText body]),
      testCase "Markdown request preserves tags verbatim" $ do
        let body = "<mention-page url=\"e62befc8-9da3-492f-8d4b-7c2ee2684cfb\"/>"
        jsonField "markdown" (Aeson.toJSON (buildCommentRequest targetParent Nothing True body)) @?= Just (Aeson.String body),
      testCase "full response has stable human and JSON output" $ do
        createdCommentLine fullResponse @?= "Created comment full-comment: hello"
        jsonField "id" (createdCommentJson fullResponse) @?= Just (Aeson.String "full-comment"),
      testCase "partial response has stable human and JSON output" $ do
        let response = PartialComment (UUID "partial-comment")
        createdCommentLine response @?= "Created comment partial-comment (details unavailable)"
        jsonField "partial" (createdCommentJson response) @?= Just (Aeson.Bool True)
    ]

assertKeys :: [Key] -> [Key] -> Aeson.Value -> IO ()
assertKeys present absent = \case
  Aeson.Object object -> do
    mapM_ (\key -> assertBool ("missing key " <> show key) (KeyMap.member key object)) present
    mapM_ (\key -> assertBool ("unexpected key " <> show key) (not (KeyMap.member key object))) absent
  other -> assertFailure ("expected object, got " <> show other)

jsonField :: Key -> Aeson.Value -> Maybe Aeson.Value
jsonField key = \case
  Aeson.Object object -> KeyMap.lookup key object
  _ -> Nothing

targetParent :: Parent
targetParent = PageParent (UUID "page")

fullResponse :: CommentResponse
fullResponse =
  FullComment
    CommentObject
      { id = UUID "full-comment",
        parent = targetParent,
        discussionId = UUID "discussion",
        createdTime = 1,
        lastEditedTime = 1,
        createdBy = UserReference {id = UUID "user", object = "user"},
        richText = Vector.singleton (mkPlainRichText "hello"),
        attachments = Nothing,
        displayName = Nothing,
        object = Comment
      }
