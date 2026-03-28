module NotionCli.Pagination (
    fetchAll,
) where

import Data.Text (Text)
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.ListOf (ListOf (..))

fetchAll :: (Maybe Text -> IO (ListOf a)) -> IO (Vector a)
fetchAll fetcher = go Nothing Vector.empty
  where
    go cursor acc = do
        List{results, hasMore, nextCursor} <- fetcher cursor
        let newAcc = acc <> results
        if hasMore
            then go nextCursor newAcc
            else pure newAcc
