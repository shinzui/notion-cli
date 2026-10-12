module NotionCli.Commands.DataSource.Query
  ( QueryCompletenessError (..),
    allRowsFilterFor,
    paginateAllComplete,
  )
where

import Data.Text (Text)
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.DataSourceRows (AllRowsFilter (..))
import Notion.V1.Filter (Filter (..))
import Notion.V1.ListOf (ListOf (..), RequestStatus (..), RequestStatusType (..))

data QueryCompletenessError
  = IncompleteQueryResults
  deriving stock (Eq, Show)

-- | Convert only filters that the all-row helper can safely combine with its
-- created-time window. The outer 'Maybe' distinguishes an absent filter from
-- an incompatible top-level 'Or'.
allRowsFilterFor :: Maybe Filter -> Maybe (Maybe AllRowsFilter)
allRowsFilterFor = \case
  Nothing -> Just Nothing
  Just (PropertyFilter property condition) -> Just (Just (AllRowsPropertyFilter property condition))
  Just (TimestampFilter timestamp condition) -> Just (Just (AllRowsTimestampFilter timestamp condition))
  Just (And filters)
    | validCompound 1 (And filters) -> Just (Just (AllRowsAnd filters))
    | otherwise -> Nothing
  Just (Or _) -> Nothing
  Just (UnknownFilter _) -> Nothing

-- The helper appends its bound to the outer And rather than wrapping it.
-- Both the original filter and each later window therefore retain two levels.
validCompound :: Int -> Filter -> Bool
validCompound depth = \case
  And fs -> depth <= 2 && not (null fs) && all (validCompound (depth + 1)) fs
  Or fs -> depth <= 2 && not (null fs) && all (validCompound (depth + 1)) fs
  UnknownFilter _ -> False
  _ -> True

-- | Collect cursor pages while refusing to label a server-truncated
-- unlimited query as complete.
paginateAllComplete :: (Maybe Text -> IO (ListOf a)) -> IO (Either QueryCompletenessError (Vector a))
paginateAllComplete fetch = go Nothing Vector.empty
  where
    go cursor acc = do
      response@List {results, nextCursor, hasMore} <- fetch cursor
      if isIncomplete response
        then pure (Left IncompleteQueryResults)
        else do
          let acc' = acc <> results
          if hasMore
            then case nextCursor of
              Just next -> go (Just next) acc'
              Nothing -> pure (Left IncompleteQueryResults)
            else pure (Right acc')

    isIncomplete List {requestStatus = Just RequestStatus {type_ = RequestIncomplete}} = True
    isIncomplete _ = False
