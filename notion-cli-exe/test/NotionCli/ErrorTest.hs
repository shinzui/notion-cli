module NotionCli.ErrorTest (tests, runProbe) where

import Control.Exception (AsyncException (..), throwIO)
import Data.Text qualified as Text
import Notion.V1.Error (APIErrorCode (..), HttpErrorResponse (..), NotionError (..))
import NotionCli.Error (withNotionErrorBoundary)
import System.Environment (getExecutablePath)
import System.Exit (ExitCode (..), exitWith)
import System.Process (readProcessWithExitCode)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Notion error boundary"
    [ testCase "prints one sanitized line without response metadata" $ do
        exe <- getExecutablePath
        (code, out, err) <- readProcessWithExitCode exe ["--error-probe", "notion"] ""
        code @?= ExitFailure 1
        out @?= ""
        err @?= "Error: ntn: validation_error: bad property  rejected (request id: req-123)\n"
        mapM_
          (\marker -> assertBool marker (not (Text.pack marker `Text.isInfixOf` Text.pack err)))
          ["set-cookie", "COOKIE-SECRET", "HEADER-MARKER", "BODY-MARKER", "Uncaught exception", "HasCallStack"],
      testCase "preserves explicit exit status" $ do
        exe <- getExecutablePath
        (code, _, err) <- readProcessWithExitCode exe ["--error-probe", "exit"] ""
        code @?= ExitFailure 3
        err @?= "",
      testCase "unrelated exceptions propagate" $ do
        exe <- getExecutablePath
        (_, _, err) <- readProcessWithExitCode exe ["--error-probe", "other"] ""
        assertBool "IO error propagated" ("unrelated-error" `Text.isInfixOf` Text.pack err),
      testCase "asynchronous exceptions propagate" $ do
        exe <- getExecutablePath
        (_, _, err) <- readProcessWithExitCode exe ["--error-probe", "async"] ""
        assertBool "ThreadKilled propagated" ("thread killed" `Text.isInfixOf` Text.pack err)
    ]

runProbe :: String -> IO ()
runProbe mode = withNotionErrorBoundary $ case mode of
  "exit" -> exitWith (ExitFailure 3)
  "other" -> ioError (userError "unrelated-error")
  "async" -> throwIO ThreadKilled
  _ ->
    throwIO
      NotionError
        { object = "error",
          status = 400,
          code = ValidationError,
          message = "bad property\r\nrejected",
          requestId = Just "req-123",
          additionalData = Nothing,
          details = Nothing,
          response =
            Just
              HttpErrorResponse
                { httpStatus = 400,
                  errorHeaders = [("set-cookie", "COOKIE-SECRET"), ("x-probe", "HEADER-MARKER")],
                  notionRequestId = Nothing,
                  rayId = Nothing,
                  errorBody = "BODY-MARKER"
                }
        }
