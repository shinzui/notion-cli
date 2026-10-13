module NotionCli.Commands.Page.DeleteTest (tests) where

import Control.Exception (bracket, throwIO, try)
import Data.Aeson (toJSON, (.=))
import Data.Aeson qualified as Aeson
import Data.IORef (modifyIORef', newIORef, readIORef)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as TextIO
import Data.Vector qualified as Vector
import Notion.V1.Common (ObjectType (..), Parent (..), UUID (..))
import Notion.V1.Error (APIErrorCode (..), NotionError (..))
import Notion.V1.Pages (PageObject (..))
import Notion.V1.PropertyValue (titleValue)
import Notion.V1.Users (UserReference (..))
import NotionCli.Alias (Alias (..), ResourceType (..), getAlias, resolveIdOrAlias, setAlias, withAliasDb)
import NotionCli.Commands.Page.Delete
import NotionCli.Commands.Page.Types (PageDeleteOpts (..))
import NotionCli.Error (withNotionErrorBoundary)
import NotionCli.RichText (mkPlainRichText)
import System.Directory (createDirectory, getTemporaryDirectory, removeDirectoryRecursive, removeFile)
import System.Exit (ExitCode (..))
import System.IO (Handle, SeekMode (..), hClose, hFlush, hSeek, openTempFile)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Page.Delete"
    [ testCase "confirmation policy" $ do
        confirmationPolicy False False @?= Refuse
        confirmationPolicy False True @?= Prompt
        confirmationPolicy True False @?= Approve
        confirmationPolicy True True @?= Approve,
      testCase "only y/yes approve" $ do
        mapM_ (\answer -> approvesDeletion (Just answer) @?= True) ["y", "Y", "yes", "YeS", " YES "]
        mapM_ (\answer -> approvesDeletion answer @?= False) [Nothing, Just "", Just "no", Just "n", Just "maybe", Just "yes please"],
      testCase "request only changes in_trash" $
        toJSON trashRequest @?= Aeson.object ["in_trash" .= True],
      testCase "terminal approvals write once with canonical ID" $
        mapM_ (\answer -> runCase True False False answer 1 "Trashed page: Scratch") ["y\n", "YES\n"],
      testCase "decline, blank, other answer and EOF write nothing" $
        mapM_ (\answer -> runCase True False False answer 0 "Cancelled") ["no\n", "\n", "maybe\n", ""],
      testCase "nonterminal refuses with exit 1 and no reads or writes" $
        withHandles "yes\n" $ \input output errors -> do
          calls <- newIORef (0 :: Int)
          result <-
            try @ExitCode $
              runPageDelete
                False
                input
                output
                errors
                (\_ -> modifyIORef' calls (+ 1) >> pure canonicalText)
                (\_ -> assertFailure "retrieved after refusal" >> pure (fixture False))
                (\_ _ -> assertFailure "updated after refusal" >> pure (fixture True))
                (PageDeleteOpts "scratch" False)
          result @?= Left (ExitFailure 1)
          readIORef calls >>= (@?= 0)
          TextIO.hGetLine input >>= (@?= "yes")
          readHandle output >>= (@?= "")
          err <- readHandle errors
          assertBool "actionable --yes instruction" ("--yes" `Text.isInfixOf` err),
      testCase "--yes does not read stdin or prompt" $
        withHandles "untouched\n" $ \input output errors -> do
          calls <- newIORef (0 :: Int)
          runPageDelete
            False
            input
            output
            errors
            pure
            (\_ -> pure (fixture False))
            (\_ _ -> modifyIORef' calls (+ 1) >> pure (fixture True))
            (PageDeleteOpts canonicalText True)
          readIORef calls >>= (@?= 1)
          TextIO.hGetLine input >>= (@?= "untouched")
          readHandle errors >>= (@?= ""),
      testCase "already trashed is a repeatable no-op" $
        runCase True False True "" 0 "Page already in trash: Scratch",
      testCase "retrieve failures make no writes or success output" $
        failureCase True,
      testCase "update failures make no success output" $
        failureCase False,
      testCase "raw UUID, share URL and page alias resolve; trash preserves alias" $
        withTempDir $ \dir -> do
          withAliasDb dir $ \conn -> setAlias conn "test" "scratch" PageResource canonicalText Nothing
          let resolve = resolveIdOrAlias dir "test" (Just PageResource)
          mapM_
            ( \target -> withHandles "" $ \input output errors ->
                runPageDelete
                  False
                  input
                  output
                  errors
                  resolve
                  (\(UUID resolved) -> (Text.filter (/= '-') resolved @?= Text.filter (/= '-') canonicalText) >> pure (fixture False))
                  ( \uuid request -> do
                      uuid @?= UUID canonicalText
                      toJSON request @?= toJSON trashRequest
                      pure (fixture True)
                  )
                  (PageDeleteOpts target True)
            )
            [canonicalText, "https://www.notion.so/Scratch-33299d8a8dd8814599baf6670eaf100d", "https://app.notion.com/p/test/Scratch-33299d8a8dd8814599baf6670eaf100d", "scratch"]
          withAliasDb dir $ \conn -> do
            alias <- getAlias conn "test" "scratch"
            fmap (\Alias {resourceId} -> resourceId) alias @?= Just canonicalText
          -- The alias still resolves after the delete action.
          resolve "scratch" >>= (@?= canonicalText),
      testCase "wrong-resource and unknown aliases stop before retrieve/update" $
        withTempDir $ \dir -> do
          withAliasDb dir $ \conn -> setAlias conn "test" "database" DatabaseResource canonicalText Nothing
          mapM_
            ( \target -> withHandles "" $ \input output errors -> do
                result <-
                  try @ExitCode $
                    runPageDelete
                      False
                      input
                      output
                      errors
                      (resolveIdOrAlias dir "test" (Just PageResource))
                      (\_ -> assertFailure "unexpected retrieve" >> pure (fixture False))
                      (\_ _ -> assertFailure "unexpected update" >> pure (fixture True))
                      (PageDeleteOpts target True)
                result @?= Left (ExitFailure 1)
            )
            ["database", "missing"]
    ]

runCase :: Bool -> Bool -> Bool -> Text -> Int -> Text -> IO ()
runCase terminal yes trashed answer expectedWrites expectedOutput =
  withHandles answer $ \input output errors -> do
    writes <- newIORef (0 :: Int)
    retrieves <- newIORef (0 :: Int)
    runPageDelete
      terminal
      input
      output
      errors
      pure
      (\_ -> modifyIORef' retrieves (+ 1) >> pure (fixture trashed))
      ( \uuid request -> do
          uuid @?= UUID canonicalText
          toJSON request @?= Aeson.object ["in_trash" .= True]
          modifyIORef' writes (+ 1)
          pure (fixture True)
      )
      (PageDeleteOpts "compact-resolved-input" yes)
    readIORef retrieves >>= (@?= 1)
    readIORef writes >>= (@?= expectedWrites)
    out <- readHandle output
    assertBool "expected result" (expectedOutput `Text.isInfixOf` out)
    err <- readHandle errors
    if trashed || yes
      then err @?= ""
      else do
        assertBool "prompt names title" ("Scratch" `Text.isInfixOf` err)
        assertBool "prompt names canonical ID" (canonicalText `Text.isInfixOf` err)
    if expectedWrites > 0 || trashed
      then assertBool "result names canonical ID" (canonicalText `Text.isInfixOf` out)
      else pure ()

failureCase :: Bool -> IO ()
failureCase failRetrieve =
  withHandles "" $ \input output errors -> do
    writes <- newIORef (0 :: Int)
    result <-
      try @ExitCode $
        withNotionErrorBoundary $
          runPageDelete
            False
            input
            output
            errors
            pure
            (\_ -> if failRetrieve then throwIO apiError else pure (fixture False))
            (\_ _ -> modifyIORef' writes (+ 1) >> throwIO apiError)
            (PageDeleteOpts canonicalText True)
    result @?= Left (ExitFailure 1)
    readIORef writes >>= (@?= if failRetrieve then 0 else 1)
    readHandle output >>= (@?= "")

apiError :: NotionError
apiError = NotionError "error" 400 ValidationError "delete rejected" Nothing Nothing Nothing Nothing

canonicalText :: Text
canonicalText = "33299d8a-8dd8-8145-99ba-f6670eaf100d"

fixture :: Bool -> PageObject
fixture trashed =
  PageObject
    { id = UUID canonicalText,
      createdTime = 0,
      lastEditedTime = 0,
      createdBy = user,
      lastEditedBy = user,
      cover = Nothing,
      icon = Nothing,
      parent = WorkspaceParent True,
      inTrash = trashed,
      isLocked = Nothing,
      isArchived = Nothing,
      properties = Map.singleton "Name" (titleValue (Vector.singleton (mkPlainRichText "Scratch"))),
      url = "https://notion.test/page",
      publicUrl = Nothing,
      object = Page
    }
  where
    user = UserReference (UUID "user") "user"

withHandles :: Text -> (Handle -> Handle -> Handle -> IO a) -> IO a
withHandles answer action = withTempHandle $ \input -> withTempHandle $ \output -> withTempHandle $ \errors -> do
  TextIO.hPutStr input answer
  hSeek input AbsoluteSeek 0
  action input output errors

withTempHandle :: (Handle -> IO a) -> IO a
withTempHandle action = do
  tmp <- getTemporaryDirectory
  bracket (openTempFile tmp "ntn-delete-test") (\(path, handle) -> hClose handle >> removeFile path) (action . snd)

readHandle :: Handle -> IO Text
readHandle handle = hFlush handle >> hSeek handle AbsoluteSeek 0 >> TextIO.hGetContents handle

withTempDir :: (FilePath -> IO a) -> IO a
withTempDir action = do
  tmp <- getTemporaryDirectory
  bracket
    ( do
        (path, handle) <- openTempFile tmp "ntn-delete-alias-test"
        hClose handle
        removeFile path
        createDirectory path
        pure path
    )
    removeDirectoryRecursive
    action
