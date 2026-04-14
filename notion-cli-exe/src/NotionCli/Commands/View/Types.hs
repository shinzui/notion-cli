module NotionCli.Commands.View.Types (
    ViewCommand (..),
    VGetOpts (..),
    VCreateOpts (..),
    VUpdateOpts (..),
    VDeleteOpts (..),
    SortSpec (..),
    SortDir (..),
) where

import Notion.V1.Views (ViewType)
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Prelude

data ViewCommand
    = VGet !VGetOpts
    | VCreate !VCreateOpts
    | VUpdate !VUpdateOpts
    | VDelete !VDeleteOpts
    deriving stock (Show)

data VGetOpts = VGetOpts
    { viewId :: !(Maybe Text)
    , outputFormat :: !OutputFormat
    }
    deriving stock (Show, Generic)

data VCreateOpts = VCreateOpts
    { dataSourceId :: !(Maybe Text)
    , databaseId :: !(Maybe Text)
    , viewName :: !Text
    , viewType :: !ViewType
    , sorts :: ![SortSpec]
    , filterJson :: !(Maybe Text)
    , configJson :: !(Maybe Text)
    , outputFormat :: !OutputFormat
    }
    deriving stock (Show, Generic)

data VUpdateOpts = VUpdateOpts
    { viewId :: !(Maybe Text)
    , viewName :: !(Maybe Text)
    , sorts :: ![SortSpec]
    , filterJson :: !(Maybe Text)
    , configJson :: !(Maybe Text)
    , outputFormat :: !OutputFormat
    }
    deriving stock (Show, Generic)

data VDeleteOpts = VDeleteOpts
    { viewId :: !(Maybe Text)
    }
    deriving stock (Show, Generic)

data SortSpec = SortSpec
    { sortProperty :: !Text
    , sortDirection :: !SortDir
    }
    deriving stock (Show)

data SortDir = SortAsc | SortDesc
    deriving stock (Show)
