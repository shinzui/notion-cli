module NotionCli.UrlTest (tests) where

import Data.Text (Text)
import NotionCli.Url (extractIdFromUrl, looksLikeNotionUrl)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
    testGroup
        "NotionCli.Url"
        [ looksLikeNotionUrlTests
        , extractIdFromUrlTests
        ]

looksLikeNotionUrlTests :: TestTree
looksLikeNotionUrlTests =
    testGroup
        "looksLikeNotionUrl"
        [ testGroup
            "notion.so URLs"
            [ testCase "recognises https://www.notion.so/ with workspace and slug" $
                looksLikeNotionUrl "https://www.notion.so/workspace/My-Page-abc123def456789012345678abcdef01"
                    @?= True
            , testCase "recognises https://notion.so/ without www" $
                looksLikeNotionUrl "https://notion.so/workspace/abc123def456789012345678abcdef01"
                    @?= True
            , testCase "recognises bare ID after host" $
                looksLikeNotionUrl "https://www.notion.so/abc123def456789012345678abcdef01"
                    @?= True
            , testCase "recognises URL with query parameters" $
                looksLikeNotionUrl "https://www.notion.so/ws/abc123def456789012345678abcdef01?v=def456"
                    @?= True
            ]
        , testGroup
            "notion.site URLs (published pages)"
            [ testCase "recognises workspace.notion.site URLs" $
                looksLikeNotionUrl "https://acme.notion.site/Handbook-abc123def456789012345678abcdef01"
                    @?= True
            , testCase "recognises notion.site with bare ID" $
                looksLikeNotionUrl "https://myorg.notion.site/abc123def456789012345678abcdef01"
                    @?= True
            ]
        , testGroup
            "non-Notion URLs"
            [ testCase "rejects plain UUID" $
                looksLikeNotionUrl "abc123def456789012345678abcdef01"
                    @?= False
            , testCase "rejects http (non-TLS)" $
                looksLikeNotionUrl "http://www.notion.so/workspace/abc123def456789012345678abcdef01"
                    @?= False
            , testCase "rejects other domains" $
                looksLikeNotionUrl "https://example.com/abc123def456789012345678abcdef01"
                    @?= False
            , testCase "rejects alias-like strings" $
                looksLikeNotionUrl "my-page-alias"
                    @?= False
            , testCase "rejects empty string" $
                looksLikeNotionUrl ""
                    @?= False
            ]
        ]

extractIdFromUrlTests :: TestTree
extractIdFromUrlTests =
    testGroup
        "extractIdFromUrl"
        [ pageUrlTests
        , databaseUrlTests
        , peekModeUrlTests
        , blockLinkUrlTests
        , notionSiteUrlTests
        , hexCaseTests
        , failureCaseTests
        ]
  where
    exampleId :: Text
    exampleId = "33301cd01a4981ddbdbbf0d845218d78"

    pageUrlTests :: TestTree
    pageUrlTests =
        testGroup
            "page URLs"
            [ testCase "extracts ID from page URL with workspace and title slug" $
                extractIdFromUrl
                    "https://www.notion.so/topagentnetwork/Notification-hub-channel-evolution-33301cd01a4981ddbdbbf0d845218d78"
                    @?= Just exampleId
            , testCase "extracts ID from page URL with workspace and title slug and query params" $
                extractIdFromUrl
                    "https://www.notion.so/topagentnetwork/Notification-hub-channel-evolution-33301cd01a4981ddbdbbf0d845218d78?source=copy_link"
                    @?= Just exampleId
            , testCase "extracts ID from page URL with workspace, no title" $
                extractIdFromUrl
                    "https://www.notion.so/myworkspace/33301cd01a4981ddbdbbf0d845218d78"
                    @?= Just exampleId
            , testCase "extracts ID from page URL without workspace (bare ID path)" $
                extractIdFromUrl
                    "https://www.notion.so/33301cd01a4981ddbdbbf0d845218d78"
                    @?= Just exampleId
            , testCase "extracts ID from page URL with title but no workspace" $
                extractIdFromUrl
                    "https://www.notion.so/My-Page-Title-33301cd01a4981ddbdbbf0d845218d78"
                    @?= Just exampleId
            , testCase "extracts ID from URL without www" $
                extractIdFromUrl
                    "https://notion.so/topagentnetwork/Some-Page-33301cd01a4981ddbdbbf0d845218d78"
                    @?= Just exampleId
            , testCase "extracts ID from URL with pvs tracking parameter" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/Page-33301cd01a4981ddbdbbf0d845218d78?pvs=4"
                    @?= Just exampleId
            , testCase "extracts ID from URL with multiple query parameters" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/Page-33301cd01a4981ddbdbbf0d845218d78?pvs=21&source=copy_link"
                    @?= Just exampleId
            , testCase "extracts ID from URL with trailing slash" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/Page-33301cd01a4981ddbdbbf0d845218d78/"
                    @?= Just exampleId
            ]

    databaseUrlTests :: TestTree
    databaseUrlTests =
        testGroup
            "database URLs"
            [ testCase "extracts ID from database URL with workspace" $
                extractIdFromUrl
                    "https://www.notion.so/myorg/8511b9fc522249f79b90768b832599cc"
                    @?= Just dbId
            , testCase "extracts ID from database URL with title slug" $
                extractIdFromUrl
                    "https://www.notion.so/myorg/Project-Tracker-8511b9fc522249f79b90768b832599cc"
                    @?= Just dbId
            , testCase "extracts ID from database URL with view parameter" $
                extractIdFromUrl
                    "https://www.notion.so/myorg/8511b9fc522249f79b90768b832599cc?v=1f9c545770334b2091e52c906492143c"
                    @?= Just dbId
            , testCase "extracts ID from database URL with title and view parameter" $
                extractIdFromUrl
                    "https://www.notion.so/myorg/Project-Tracker-8511b9fc522249f79b90768b832599cc?v=1f9c545770334b2091e52c906492143c"
                    @?= Just dbId
            , testCase "extracts ID from database URL with view and pvs parameters" $
                extractIdFromUrl
                    "https://www.notion.so/myorg/8511b9fc522249f79b90768b832599cc?v=1f9c545770334b2091e52c906492143c&pvs=4"
                    @?= Just dbId
            ]
      where
        dbId :: Text
        dbId = "8511b9fc522249f79b90768b832599cc"

    peekModeUrlTests :: TestTree
    peekModeUrlTests =
        testGroup
            "peek mode URLs (page opened from database)"
            [ testCase "extracts database ID from peek mode URL (page context in query params)" $
                extractIdFromUrl
                    "https://www.notion.so/myorg/8511b9fc522249f79b90768b832599cc?v=1f9c545770334b2091e52c906492143c&p=abc123def456789012345678abcdef01&pm=s"
                    @?= Just "8511b9fc522249f79b90768b832599cc"
            ]

    blockLinkUrlTests :: TestTree
    blockLinkUrlTests =
        testGroup
            "block link URLs (with fragment)"
            [ testCase "extracts page ID, ignoring block fragment" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/My-Page-33301cd01a4981ddbdbbf0d845218d78#a1b2c3d4e5f6789012345678abcdef01"
                    @?= Just exampleId
            , testCase "extracts page ID from block link with query params and fragment" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/My-Page-33301cd01a4981ddbdbbf0d845218d78?pvs=4#a1b2c3d4e5f6789012345678abcdef01"
                    @?= Just exampleId
            ]

    notionSiteUrlTests :: TestTree
    notionSiteUrlTests =
        testGroup
            "notion.site URLs (published pages)"
            [ testCase "extracts ID from notion.site URL with title" $
                extractIdFromUrl
                    "https://acme.notion.site/Company-Handbook-ba4fb02f62e7432c8e596b5038b1f198"
                    @?= Just siteId
            , testCase "extracts ID from notion.site URL with bare ID" $
                extractIdFromUrl
                    "https://myorg.notion.site/ba4fb02f62e7432c8e596b5038b1f198"
                    @?= Just siteId
            , testCase "extracts ID from notion.site URL with query parameters" $
                extractIdFromUrl
                    "https://acme.notion.site/Handbook-ba4fb02f62e7432c8e596b5038b1f198?pvs=4"
                    @?= Just siteId
            ]
      where
        siteId :: Text
        siteId = "ba4fb02f62e7432c8e596b5038b1f198"

    hexCaseTests :: TestTree
    hexCaseTests =
        testGroup
            "uppercase hex characters"
            [ testCase "extracts ID with uppercase hex" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/Page-33301CD01A4981DDBDBBF0D845218D78"
                    @?= Just "33301CD01A4981DDBDBBF0D845218D78"
            , testCase "extracts ID with mixed case hex" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/Page-33301cd01A4981dDbdbbf0D845218d78"
                    @?= Just "33301cd01A4981dDbdbbf0D845218d78"
            ]

    failureCaseTests :: TestTree
    failureCaseTests =
        testGroup
            "failure cases"
            [ testCase "returns Nothing for URL with truncated ID" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/33301cd01a49"
                    @?= Nothing
            , testCase "returns Nothing for URL with non-hex characters in ID position" $
                extractIdFromUrl
                    "https://www.notion.so/workspace/This-Is-Not-A-Valid-Notion-Ident"
                    @?= Nothing
            , testCase "returns Nothing for URL with no path segment" $
                extractIdFromUrl
                    "https://www.notion.so/"
                    @?= Nothing
            , testCase "returns Nothing for empty string" $
                extractIdFromUrl ""
                    @?= Nothing
            , testCase "returns Nothing for Unique ID URL (TASK-123 pattern)" $
                extractIdFromUrl
                    "https://www.notion.so/TASK-123"
                    @?= Nothing
            , testCase "returns Nothing for short path segments" $
                extractIdFromUrl
                    "https://www.notion.so/workspace"
                    @?= Nothing
            ]
