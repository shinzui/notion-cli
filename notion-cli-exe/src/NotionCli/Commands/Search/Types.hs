module NotionCli.Commands.Search.Types
  ( SearchCommand (..),
    SearchOpts (..),
    SearchOrder (..),
  )
where

import NotionCli.Prelude

data SearchCommand
  = Search !SearchOpts
  deriving stock (Show)

data SearchOpts = SearchOpts
  { queryText :: !Text,
    filterPages :: !Bool,
    filterDataSources :: !Bool,
    sortOrder :: !(Maybe SearchOrder),
    jsonOutput :: !Bool
  }
  deriving stock (Show, Generic)

data SearchOrder
  = Relevance
  | LastEditedAscending
  | LastEditedDescending
  deriving stock (Eq, Show, Generic)
