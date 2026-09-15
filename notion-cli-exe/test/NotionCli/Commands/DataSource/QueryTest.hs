{-# LANGUAGE TypeApplications #-}

module NotionCli.Commands.DataSource.QueryTest
  ( tests,
  )
where

import Control.Exception (try)
import Data.IORef (IORef, atomicModifyIORef', newIORef, readIORef)
import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import Data.Vector qualified as Vector
import Notion.V1.Common (ObjectType (..), Parent (..), UUID (..))
import Notion.V1.DataSourceRows (DataSourceRowsError (..), collectAllDataSourceRows)
import Notion.V1.DataSources qualified as DataSources
import Notion.V1.Filter (Filter (..), PropertyCondition (..), TextCondition (..))
import Notion.V1.ListOf (IncompleteReason (..), ListOf (..), RequestStatus (..), RequestStatusType (..))
import Notion.V1.Pages qualified as Pages
import Notion.V1.Users (UserReference (..))
import NotionCli.Commands.DataSource.Query (QueryCompletenessError (..), allRowsFilterFor, paginateAllComplete)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "DataSource.Query"
    [ testCase "ordinary cursor pagination completes" $ do
        calls <- newIORef (0 :: Int)
        result <- paginateAllComplete (ordinaryPages calls)
        fmap Vector.length result @?= Right 2
        readIORef calls >>= (@?= 2),
      testCase "incomplete fallback is reported" $ do
        result <- paginateAllComplete (const (pure (page [partialPage "partial"] Nothing False incomplete)))
        case result of
          Left IncompleteQueryResults -> pure ()
          Right rows -> assertFailure ("expected incomplete result, got " <> show (Vector.length rows) <> " rows"),
      testCase "missing cursor cannot silently end a has-more response" $ do
        result <- paginateAllComplete (const (pure (page [1 :: Int] Nothing True complete)))
        result @?= Left IncompleteQueryResults,
      testCase "top-level OR cannot use the all-row helper" $
        case allRowsFilterFor (Just (Or [textFilter])) of
          Nothing -> pure ()
          Just _ -> assertFailure "expected incompatible filter",
      testCase "all-row helper advances an incomplete window and deduplicates" $ do
        calls <- newIORef (0 :: Int)
        rows <- collectAllDataSourceRows (allRowsPages calls) DataSources._QueryDataSource Nothing
        Vector.length rows @?= 2
        readIORef calls >>= (@?= 2),
      testCase "all-row helper refuses an incomplete window without progress" $ do
        result <-
          try @DataSourceRowsError $
            collectAllDataSourceRows
              (const (pure (page [partialPage "no-created-time"] Nothing False incomplete)))
              DataSources._QueryDataSource
              Nothing
        case result of
          Left (CannotMakeProgress Nothing) -> pure ()
          other -> assertFailure ("expected CannotMakeProgress Nothing, got " <> showOutcome other)
    ]

ordinaryPages :: IORef Int -> Maybe Text.Text -> IO (ListOf Int)
ordinaryPages calls cursor = do
  atomicModifyIORef' calls (\count -> (count + 1, ()))
  pure $ case cursor of
    Nothing -> page [1] (Just "next") True complete
    Just "next" -> page [2] Nothing False complete
    Just _ -> page [] Nothing False complete

allRowsPages :: IORef Int -> DataSources.QueryDataSource -> IO (ListOf DataSources.PageOrDataSource)
allRowsPages calls _ = do
  call <- atomicModifyIORef' calls (\count -> (count + 1, count))
  pure $ case call of
    0 -> page [fullPage "one" 1] Nothing False incomplete
    _ -> page [fullPage "one" 1, fullPage "two" 2] Nothing False complete

page :: [a] -> Maybe Text.Text -> Bool -> Maybe RequestStatus -> ListOf a
page values cursor more status =
  List
    { results = Vector.fromList values,
      nextCursor = cursor,
      hasMore = more,
      type_ = Nothing,
      object = Nothing,
      requestStatus = status
    }

complete :: Maybe RequestStatus
complete = Just RequestStatus {type_ = RequestComplete, incompleteReason = Nothing}

incomplete :: Maybe RequestStatus
incomplete = Just RequestStatus {type_ = RequestIncomplete, incompleteReason = Just QueryResultLimitReached}

textFilter :: Filter
textFilter = PropertyFilter "Name" (RichTextCondition TextIsNotEmpty)

partialPage :: Text.Text -> DataSources.PageOrDataSource
partialPage pageId = DataSources.PartialPageResult (Pages.PartialPageObject (UUID pageId))

fullPage :: Text.Text -> Rational -> DataSources.PageOrDataSource
fullPage pageId created =
  DataSources.PageResult
    Pages.PageObject
      { Pages.id = UUID pageId,
        Pages.createdTime = fromRational created,
        Pages.lastEditedTime = fromRational created,
        Pages.createdBy = user,
        Pages.lastEditedBy = user,
        Pages.cover = Nothing,
        Pages.icon = Nothing,
        Pages.parent = WorkspaceParent True,
        Pages.inTrash = False,
        Pages.isLocked = Nothing,
        Pages.isArchived = Nothing,
        Pages.properties = Map.empty,
        Pages.url = "https://notion.test/page",
        Pages.publicUrl = Nothing,
        Pages.object = Page
      }

user :: UserReference
user = UserReference {id = UUID "user", object = "user"}

showOutcome :: Either DataSourceRowsError (Vector.Vector DataSources.PageOrDataSource) -> String
showOutcome = \case
  Left err -> show err
  Right rows -> "Right " <> show (Vector.length rows) <> " rows"
