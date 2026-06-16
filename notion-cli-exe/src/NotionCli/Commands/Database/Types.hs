module NotionCli.Commands.Database.Types (
    DatabaseCommand (..),
    DatabaseGetOpts (..),
    DatabaseListDSOpts (..),
    DatabaseCreateOpts (..),
    DBPropSpec (..),
) where

import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Prelude

data DatabaseCommand
    = DatabaseGet !DatabaseGetOpts
    | DatabaseListDataSources !DatabaseListDSOpts
    | DatabaseCreate !DatabaseCreateOpts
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

{- | A single initial-property specification for @database create@.

Parsed from @--prop NAME:TYPE[:OPT1,OPT2,...]@. @specOptions@ is the raw
comma-separated options string (only meaningful for select/multi_select/status);
it is fed verbatim to 'NotionCli.Commands.DataSource.SchemaParse.buildPropertySchema'.
-}
data DBPropSpec = DBPropSpec
    { specName :: !Text
    , specType :: !Text
    , specOptions :: !(Maybe Text)
    }
    deriving stock (Show, Generic)

data DatabaseCreateOpts = DatabaseCreateOpts
    { parentPage :: !Text
    , title :: !Text
    , propSpecs :: ![DBPropSpec]
    , titlePropName :: !Text
    , aliasKey :: !(Maybe Text)
    , autoAlias :: !Bool
    , outputFormat :: !OutputFormat
    }
    deriving stock (Show, Generic)
