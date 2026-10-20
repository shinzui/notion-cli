module NotionCli.UserNameResolverTest (tests) where

import Control.Exception (throwIO, try)
import Data.IORef
import Data.Map.Strict qualified as Map
import Notion.V1.Error (APIErrorCode (..), NotionError (..), RequestTimeoutError (..))
import NotionCli.UserNameResolver (newUserNameResolver)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "UserNameResolver"
    [ testCase "denied directory loads once and never saves or clears existing names" $ do
        names <- newIORef (Map.singleton "cached" "Cached Name")
        calls <- newIORef (0 :: Int)
        saves <- newIORef (0 :: Int)
        -- Simulate a cache that reports empty but still has a readable entry.
        resolver <-
          newUserNameResolver
            (\uid -> Map.lookup uid <$> readIORef names)
            (pure False)
            (modifyIORef' calls (+ 1) >> throwIO (apiError RestrictedResource))
            (\() -> modifyIORef' saves (+ 1) >> writeIORef names Map.empty)
        resolver "missing" >>= (@?= "missing")
        resolver "cached" >>= (@?= "Cached Name")
        resolver "another" >>= (@?= "another")
        readIORef calls >>= (@?= 1)
        readIORef saves >>= (@?= 0)
        readIORef names >>= (@?= Map.singleton "cached" "Cached Name"),
      testCase "populated workspace cache skips directory entirely" $ do
        resolver <-
          newUserNameResolver
            (\uid -> pure (if uid == "cached" then Just "Name" else Nothing))
            (pure True)
            (fail "directory called")
            (\() -> fail "save called")
        resolver "cached" >>= (@?= "Name")
        resolver "missing" >>= (@?= "missing"),
      testCase "successful load is saved once and used immediately" $ do
        names <- newIORef Map.empty
        calls <- newIORef (0 :: Int)
        resolver <-
          newUserNameResolver
            (\uid -> Map.lookup uid <$> readIORef names)
            (pure False)
            (modifyIORef' calls (+ 1) >> pure (Map.singleton "user" "Loaded Name"))
            (writeIORef names)
        resolver "user" >>= (@?= "Loaded Name")
        resolver "user" >>= (@?= "Loaded Name")
        readIORef calls >>= (@?= 1),
      testCase "unauthorized is not swallowed" $ do
        resolver <-
          newUserNameResolver
            (const (pure Nothing))
            (pure False)
            (throwIO (apiError Unauthorized))
            (\() -> fail "save called")
        result <- try @NotionError (resolver "user")
        result @?= Left (apiError Unauthorized),
      testCase "transport timeout is not swallowed" $ do
        resolver <-
          newUserNameResolver
            (const (pure Nothing))
            (pure False)
            (throwIO RequestTimeoutError)
            (\() -> fail "save called")
        result <- try @RequestTimeoutError (resolver "user")
        result @?= Left RequestTimeoutError,
      testCase "restriction from cache save is not treated as directory denial" $ do
        resolver <-
          newUserNameResolver
            (const (pure Nothing))
            (pure False)
            (pure ())
            (\() -> throwIO (apiError RestrictedResource))
        result <- try @NotionError (resolver "user")
        result @?= Left (apiError RestrictedResource)
    ]

apiError :: APIErrorCode -> NotionError
apiError code = NotionError "error" 403 code "fixture rejection" Nothing Nothing Nothing Nothing
