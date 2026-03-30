module NotionCli.Commands.DataSource.Types (
    DataSourceCommand (..),
    DSGetOpts (..),
    DSQueryOpts (..),
    DSViewsOpts (..),
    DSSearchOpts (..),
) where

import Data.Map.Strict (Map)
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Prelude

data DataSourceCommand
    = DSGet !DSGetOpts
    | DSQuery !DSQueryOpts
    | DSViews !DSViewsOpts
    | DSSearch !DSSearchOpts
    deriving stock (Show)

data DSGetOpts = DSGetOpts
    { dataSourceId :: !Text
    , outputFormat :: !OutputFormat
    }
    deriving stock (Show, Generic)

data DSQueryOpts = DSQueryOpts
    { dataSourceId :: !Text
    , outputFormat :: !OutputFormat
    , filterStatus :: !(Maybe Text)
    , filterSelect :: !(Map Text Text)
    }
    deriving stock (Show, Generic)

data DSViewsOpts = DSViewsOpts
    { dataSourceId :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data DSSearchOpts = DSSearchOpts
    { queryText :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)
