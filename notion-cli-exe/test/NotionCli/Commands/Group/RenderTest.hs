module NotionCli.Commands.Group.RenderTest (tests) where

import Data.Text (Text)
import Data.Text qualified as Text
import NotionCli.Commands.Group.Render (renderMemberRow)
import NotionCli.Group (GroupMemberResourceType (..), MemberKind (..))
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
    testGroup
        "Group.renderMemberRow"
        [ testCase "direct-id member with cached title shows the title and (direct id)" $ do
            let row =
                    renderMemberRow
                        1
                        GroupPage
                        (DirectId "33299d8a8dd8814599baf6670eaf100d")
                        (Just "33299d8a8dd8814599baf6670eaf100d")
                        (Just "Weekly Notes")
            assertContains "Weekly Notes" row
            assertContains "(direct id)" row
            assertContains "33299d8a8dd8" row
        , testCase "alias-reference member with cached title shows title and (alias: KEY)" $ do
            let row =
                    renderMemberRow
                        2
                        GroupPage
                        (AliasRef "tasks")
                        (Just "ab12cdef9876543210abcdef98765432")
                        (Just "Task Tracker")
            assertContains "Task Tracker" row
            assertContains "(alias: tasks)" row
        , testCase "alias-reference member missing cache shows the not-cached sentinel" $ do
            let row =
                    renderMemberRow
                        3
                        GroupDatabase
                        (AliasRef "inbox")
                        (Just "fe98dcba1234567890fedcba12345678")
                        Nothing
            assertContains "not cached" row
            assertContains "ntn group refresh" row
            assertContains "(alias: inbox)" row
        , testCase "alias-reference member whose alias is missing shows (alias 'KEY' missing)" $ do
            let row =
                    renderMemberRow
                        4
                        GroupPage
                        (AliasRef "tasks")
                        Nothing
                        Nothing
            assertContains "(alias 'tasks' missing)" row
            assertContains "(alias: tasks)" row
        , testCase "direct-id data-source member shows type 'data-source' and (direct id)" $ do
            let row =
                    renderMemberRow
                        5
                        GroupDataSource
                        (DirectId "e3f4a2b0111122223333444455556677")
                        (Just "e3f4a2b0111122223333444455556677")
                        (Just "Engineering Tasks")
            assertContains "data-source" row
            assertContains "Engineering Tasks" row
            assertContains "(direct id)" row
        , testCase "alias-reference data-source member shows type and (alias: KEY)" $ do
            let row =
                    renderMemberRow
                        6
                        GroupDataSource
                        (AliasRef "sprint-velocity")
                        (Just "ff11aa22334455667788aabbccddeeff")
                        (Just "Sprint Velocity")
            assertContains "data-source" row
            assertContains "Sprint Velocity" row
            assertContains "(alias: sprint-velocity)" row
        ]

assertContains :: Text -> Text -> Assertion
assertContains needle haystack =
    assertBool
        ("expected " <> show needle <> " in " <> show haystack)
        (Text.isInfixOf needle haystack)
