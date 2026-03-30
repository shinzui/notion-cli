module NotionCli.Commands.Database.Types (
    DatabaseCommand (..),
    DatabaseGetOpts (..),
    DatabaseListDSOpts (..),
) where

import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Prelude

data DatabaseCommand
    = DatabaseGet !DatabaseGetOpts
    | DatabaseListDataSources !DatabaseListDSOpts
    deriving stock (Show)

data DatabaseGetOpts = DatabaseGetOpts
    { databaseId :: !(Maybe Text)
    , outputFormat :: !OutputFormat
    }
    deriving stock (Show, Generic)

data DatabaseListDSOpts = DatabaseListDSOpts
    { databaseId :: !(Maybe Text)
    }
    deriving stock (Show, Generic)
