module NotionCli.Commands.CommentTest
  ( tests,
  )
where

import Data.Aeson qualified as Aeson
import Data.Aeson.Key (Key)
import Data.Aeson.KeyMap qualified as KeyMap
import Data.Vector qualified as Vector
import Notion.V1.Comments (CommentDisplayName (CommentDisplayName), CommentObject (..), CommentResponse (..))
import Notion.V1.Common (ObjectType (..), Parent (..), UUID (..))
import Notion.V1.Users (UserReference (..))
import NotionCli.Commands.Comment.Print (commentAuthorLabel, createdCommentJson, createdCommentLine)
import NotionCli.Commands.Comment.Request (buildCommentRequest)
import NotionCli.Config.Types (CommentDisplayAs (..))
import NotionCli.RichText (mkPlainRichText)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Comment"
    [ testCase "resolved label bypasses directory and preserves creator JSON" $ do
        let comment = sampleComment {displayName = Just (CommentDisplayName "user" Nothing Nothing (Just "Resolved Author"))}
        commentAuthorLabel (const (fail "directory called")) comment >>= (@?= "Resolved Author")
        let json = createdCommentJson (FullComment comment)
        jsonField "created_by" json @?= Just (Aeson.String "user")
        jsonField "display_name" json @?= Just (Aeson.object [("type", Aeson.String "user"), ("resolved_name", Aeson.String "Resolved Author")]),
      testCase "absent and blank labels use creator lookup" $ do
        mapM_
          ( \label -> do
              let comment = sampleComment {displayName = label}
              commentAuthorLabel (\uid -> (uid @?= "user") >> pure "Fallback") comment >>= (@?= "Fallback")
          )
          [Nothing, Just (CommentDisplayName "user" Nothing Nothing Nothing), Just (CommentDisplayName "user" Nothing Nothing (Just " \n "))],
      testCase "absent label keeps old JSON shape" $
        assertKeys ["created_by", "id", "text"] ["display_name"] (createdCommentJson fullResponse),
      testGroup
        "explicit display"
        [ testCase (show (mode, markdown, reply, parent)) $ do
            let request = Aeson.toJSON (buildCommentRequest parent reply markdown "body" (Just mode))
            jsonField "display_name" request @?= Just (Aeson.object [("type", Aeson.String label)])
            assertKeys [if markdown then "markdown" else "rich_text", if reply == Nothing then "parent" else "discussion_id"] [] request
        | (mode, label) <- [(CommentAsUser, "user"), (CommentAsIntegration, "integration")],
          markdown <- [False, True],
          reply <- [Nothing, Just "discussion"],
          parent <- [targetParent, BlockParent (UUID "block")]
        ],
      testCase "plain mode sends rich_text only" $
        assertKeys ["parent", "rich_text"] ["markdown", "discussion_id", "display_name"] $
          Aeson.toJSON (buildCommentRequest targetParent Nothing False "plain" Nothing),
      testCase "Markdown mode sends markdown only" $
        assertKeys ["parent", "markdown"] ["rich_text", "discussion_id", "display_name"] $
          Aeson.toJSON (buildCommentRequest targetParent Nothing True "**bold**" Nothing),
      testCase "discussion reply omits parent" $
        assertKeys ["discussion_id", "markdown"] ["parent", "rich_text"] $
          Aeson.toJSON (buildCommentRequest targetParent (Just "discussion") True "reply" Nothing),
      testCase "plain reply preserves literal syntax and omits parent" $ do
        let body = "**bold** `code` [link](https://example.com)"
            request = Aeson.toJSON (buildCommentRequest targetParent (Just "discussion") False body Nothing)
        assertKeys ["discussion_id", "rich_text"] ["parent", "markdown"] request
        jsonField "rich_text" request @?= Just (Aeson.toJSON [mkPlainRichText body]),
      testCase "Markdown request preserves tags verbatim" $ do
        let body = "<mention-page url=\"e62befc8-9da3-492f-8d4b-7c2ee2684cfb\"/>"
        jsonField "markdown" (Aeson.toJSON (buildCommentRequest targetParent Nothing True body Nothing)) @?= Just (Aeson.String body),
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
fullResponse = FullComment sampleComment

sampleComment :: CommentObject
sampleComment =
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
