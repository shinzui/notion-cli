module NotionCli.RuntimeTest
  ( tests,
  )
where

import Data.Text qualified as Text
import Notion.V1 (ClientConfig (..), RetryOptions (..))
import Notion.V1.Error (APIErrorCode (..), NotionError (..))
import NotionCli.ClientConfig (notionClientConfig)
import NotionCli.Error (formatNotionError)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Runtime"
    [ testCase "client uses the 0.10 configured defaults" $ do
        timeout notionClientConfig @?= Just 60
        notionVersion notionClientConfig @?= "2026-03-11"
        maxRetries (retryOptions notionClientConfig) @?= 2
        initialRetryDelay (retryOptions notionClientConfig) @?= 1
        maxRetryDelay (retryOptions notionClientConfig) @?= 60
        assertBool "expected versioned User-Agent" $
          maybe False ("notion-client-haskell/0.10.0.0" `Text.isPrefixOf`) (userAgent notionClientConfig),
      testCase "typed API error includes request id" $
        formatNotionError (notionError ValidationError (Just "req-123"))
          @?= "ntn: validation_error: bad property (request id: req-123)",
      testCase "typed API error omits absent request id" $
        formatNotionError (notionError (UnknownErrorCode "future_error") Nothing)
          @?= "ntn: future_error: bad property"
    ]

notionError :: APIErrorCode -> Maybe Text.Text -> NotionError
notionError code requestId =
  NotionError
    { object = "error",
      status = 400,
      code,
      message = "bad property",
      requestId,
      additionalData = Nothing,
      details = Nothing,
      response = Nothing
    }
