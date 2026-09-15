{-# LANGUAGE DataKinds #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE TypeOperators #-}

-- | Small runtime glue used by handlers that have migrated to
-- 'Notion.V1.Effectful'. Exposes one idiomatic way to start an
-- 'Eff' stack from the CLI entry point and a pagination helper that
-- mirrors 'Notion.V1.Pagination.paginateAll' for 'Eff'-typed fetchers.
module NotionCli.Effectful
  ( runCli,
    paginateAllEff,
    formatNotionError,
    dieWithNotionError,
  )
where

import Data.Text qualified as Text
import Data.Text.IO qualified as Text.IO
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Effectful (Eff, IOE, runEff)
import Effectful.Error.Static (Error, runErrorNoCallStack)
import Notion.V1 (Methods)
import Notion.V1.Effectful (Notion, runNotion)
import Notion.V1.Error (NotionError (..), apiErrorCodeText)
import Notion.V1.ListOf (ListOf (..))
import System.Exit (exitFailure)
import System.IO (stderr)

-- | Run an 'Eff' computation with the 'Notion' and 'Error NotionError'
-- effects handled. 'NotionError' is returned as 'Left'; other
-- exceptions (network failures, decoding errors) escape as 'IO'
-- exceptions — matching the contract of the underlying
-- 'Notion.V1.Methods' value.
runCli ::
  Methods ->
  Eff '[Notion, Error NotionError, IOE] a ->
  IO (Either NotionError a)
runCli methods eff =
  runEff . runErrorNoCallStack @NotionError $ runNotion methods eff

-- | 'Eff'-typed counterpart of 'Notion.V1.Pagination.paginateAll'.
-- Given a cursor-accepting fetcher, walks 'nextCursor' / 'hasMore'
-- until exhausted and returns the concatenated 'Vector'.
paginateAllEff ::
  (Maybe Text.Text -> Eff es (ListOf a)) ->
  Eff es (Vector a)
paginateAllEff fetch = go Nothing Vector.empty
  where
    go cursor acc = do
      List {results, nextCursor, hasMore} <- fetch cursor
      let acc' = acc <> results
      if hasMore
        then case nextCursor of
          Just nc -> go (Just nc) acc'
          Nothing -> pure acc'
        else pure acc'

-- | Print a 'NotionError' to stderr and exit with status 1.
-- Used by handlers that let API errors bubble up through the
-- 'Error NotionError' effect instead of interpreting them inline.
dieWithNotionError :: NotionError -> IO a
dieWithNotionError err = do
  Text.IO.hPutStrLn stderr (formatNotionError err)
  exitFailure

formatNotionError :: NotionError -> Text.Text
formatNotionError NotionError {code, message, requestId} =
  "ntn: "
    <> apiErrorCodeText code
    <> ": "
    <> message
    <> maybe "" (" (request id: " <>) requestId
    <> maybe "" (const ")") requestId
