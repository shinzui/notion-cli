module NotionCli.Config.CommentDisplayTest (tests) where

import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import KDL qualified
import NotionCli.Config.Types
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Comment.Config"
    [ testCase "workspace preference accepts user" $ checkConfig "comment-display-as \"user\";" (Just CommentAsUser),
      testCase "workspace preference accepts integration" $ checkConfig "comment-display-as \"integration\";" (Just CommentAsIntegration),
      testCase "old workspace keeps preference absent" $ checkConfig "" Nothing,
      testCase "invalid preference gives accepted choices" $
        case decode "comment-display-as \"other\";" of
          Left err -> assertBool "useful config error" ("Expected user or integration" `Text.isInfixOf` KDL.renderDecodeError err)
          Right _ -> assertFailure "invalid preference accepted",
      testCase "explicit integration overrides user preference" $
        selectCommentDisplayAs (Just CommentAsIntegration) (Just CommentAsUser) @?= Just CommentAsIntegration,
      testCase "explicit user overrides integration preference" $
        selectCommentDisplayAs (Just CommentAsUser) (Just CommentAsIntegration) @?= Just CommentAsUser,
      testCase "unset flag uses preference" $
        selectCommentDisplayAs Nothing (Just CommentAsUser) @?= Just CommentAsUser,
      testCase "both unset retain Notion default" $
        selectCommentDisplayAs Nothing Nothing @?= Nothing
    ]
  where
    decode pref = KDL.decodeWith userConfigDecoder ("workspace \"test\" { token \"test-token\"; " <> pref <> " }\n")
    checkConfig pref expected = case decode pref of
      Left err -> assertFailure (show err)
      Right cfg -> case Map.lookup "test" (workspaces cfg) of
        Just WorkspaceConfig {commentDisplayAs} -> commentDisplayAs @?= expected
        Nothing -> assertFailure "workspace missing"
