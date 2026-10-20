{-# OPTIONS_GHC -Wno-missing-fields #-}

module NotionCli.Commands.Page.PeopleResolveTest (tests) where

import Control.Exception (throwIO, try)
import Data.Either (isLeft)
import Data.IORef
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (ObjectType (..), UUID (..))
import Notion.V1.Error (APIErrorCode (..), NotionError (..), RequestTimeoutError (..))
import Notion.V1.ListOf (ListOf (..))
import Notion.V1.Users (PersonUser (..), UserObject (..), UserType (..))
import NotionCli.Commands.Page.PeopleResolve
import NotionCli.Url (normalizeUUID)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, testCase, (@?=))

uid, otherId :: Text
uid = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
otherId = "11111111-2222-3333-4444-555555555555"

personUser :: Text -> Maybe Text -> UserObject
personUser userId email =
  UserObject
    { id = UUID userId,
      name = Nothing,
      avatarUrl = Nothing,
      type_ = Person,
      person = Just (PersonUser email),
      bot = Nothing,
      object = User
    }

tests :: TestTree
tests =
  testGroup
    "People resolution"
    [ testCase "restricted email lookup is explanatory, memoized, and leaves UUIDs usable" $ do
        calls <- newIORef (0 :: Int)
        resolver <- newPeopleResolver (modifyIORef' calls (+ 1) >> throwIO (apiError RestrictedResource))
        mapM_
          ( \email -> do
              result <- resolver email
              case result of
                Left err -> do
                  assertBool "input identified" (email `Text.isInfixOf` err)
                  assertBool "capability explained" ("cannot access the users directory" `Text.isInfixOf` err)
                  assertBool "known UUID recommended" ("known user UUID" `Text.isInfixOf` err)
                  assertBool "no unsupported user list advice" (not ("user list" `Text.isInfixOf` err))
                Right _ -> fail "denial must not produce an empty successful assignment"
          )
          ["alice@example.com", "bob@example.com"]
        resolver uid >>= (@?= Right [UUID uid])
        resolver " " >>= (@?= Right [])
        readIORef calls >>= (@?= 1),
      testCase "unauthorized directory still propagates" $ do
        resolver <- newPeopleResolver (throwIO (apiError Unauthorized))
        result <- try @NotionError (resolver "alice@example.com")
        result @?= Left (apiError Unauthorized),
      testCase "transport directory failure still propagates" $ do
        resolver <- newPeopleResolver (throwIO RequestTimeoutError)
        result <- try @RequestTimeoutError (resolver "alice@example.com")
        result @?= Left RequestTimeoutError,
      testCase "mixed emails and UUIDs trim whitespace and fold case" $
        resolvePeopleEntries users (" ALICE@EXAMPLE.COM , " <> otherId)
          @?= Right [UUID uid, UUID otherId],
      testCase "empty and whitespace-only inputs clear" $ do
        resolvePeopleEntries users "" @?= Right []
        resolvePeopleEntries users "  " @?= Right [],
      testCase "unknown email names offending entry" $
        resolvePeopleEntries users "missing@example.invalid"
          @?= Left "No visible workspace person matches email 'missing@example.invalid'. Use a user UUID from 'ntn user list'.",
      testCase "duplicate email directory entries are ambiguous" $
        resolvePeopleEntries (users <> Vector.singleton (personUser otherId (Just "ALICE@example.com"))) "alice@example.com"
          @?= Left "Ambiguous workspace email 'alice@example.com': more than one person matches. Use a user UUID.",
      testCase "bots and people without visible emails cannot match" $ do
        let hidden = personUser uid Nothing
            botUser = UserObject {id = UUID otherId, name = Nothing, avatarUrl = Nothing, type_ = Bot, person = Just (PersonUser (Just "bot@example.com")), bot = Nothing, object = User}
        assertBool "bot excluded" (isLeft (resolvePeopleEntries (Vector.fromList [hidden, botUser]) "bot@example.com")),
      testCase "invalid entries and empty comma entries fail" $
        mapM_
          (\raw -> assertBool (show raw) (isLeft (resolvePeopleEntries users raw)))
          ["not-a-uuid", "alice@example.com,", ",alice@example.com", "alice@example.com,,", "alice@", "@example.com", "a b@example.com"],
      testCase "strict UUID syntax and normalized case" $ do
        normalizeUUID "AAAAAAAABBBBCCCCDDDDEEEEEEEEEEEE" @?= Right uid
        normalizeUUID "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE" @?= Right uid
        mapM_
          (\raw -> assertBool (show raw) (isLeft (normalizeUUID raw)))
          ["aaaaaaaa-bbbbcccc-dddd-eeee-eeeeeeee", "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeeg", "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeee", " aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"],
      testCase "UUID-only input never loads directory" $ do
        resolver <- newPeopleResolver (fail "directory should not be requested")
        resolver uid >>= (@?= Right [UUID uid])
        resolver " " >>= (@?= Right []),
      testCase "two properties share one directory load" $ do
        count <- newIORef (0 :: Int)
        resolver <- newPeopleResolver (modifyIORef' count (+ 1) >> pure users)
        resolver "alice@example.com" >>= (@?= Right [UUID uid])
        resolver "ALICE@EXAMPLE.COM" >>= (@?= Right [UUID uid])
        readIORef count >>= (@?= 1),
      testCase "invalid mixed input is classified before loading directory" $ do
        resolver <- newPeopleResolver (fail "invalid input should fail before directory request")
        result <- resolver "alice@example.com,not-a-uuid"
        assertBool "invalid" (isLeft result),
      testCase "match on second cursor page and full directory memoized" $ do
        calls <- newIORef []
        let methods =
              Methods
                { listUsers = \size cursor -> do
                    size @?= Just 100
                    modifyIORef' calls (<> [cursor])
                    pure $ case cursor of
                      Nothing -> List Vector.empty (Just "second") True Nothing Nothing Nothing
                      Just "second" -> List users Nothing False Nothing Nothing Nothing
                      _ -> error "unexpected cursor"
                }
        resolver <- newMethodsPeopleResolver methods
        resolver "alice@example.com" >>= (@?= Right [UUID uid])
        resolver "alice@example.com" >>= (@?= Right [UUID uid])
        readIORef calls >>= (@?= [Nothing, Just "second"])
    ]
  where
    users = Vector.singleton (personUser uid (Just "alice@example.com"))

apiError :: APIErrorCode -> NotionError
apiError code = NotionError "error" 403 code "fixture rejection" Nothing Nothing Nothing Nothing
