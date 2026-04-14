module NotionCli.Commands.Search.Types (
    SearchCommand (..),
    SearchOpts (..),
) where

import NotionCli.Prelude

data SearchCommand
    = Search !SearchOpts
    deriving stock (Show)

data SearchOpts = SearchOpts
    { queryText :: !Text
    , filterPages :: !Bool
    , filterDataSources :: !Bool
    , sortDirection :: !(Maybe Text)
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)
