module NotionCli.Commands.DataSource.Types (
    DataSourceCommand (..),
    DSGetOpts (..),
    DSQueryOpts (..),
    DSViewsOpts (..),
    DSSearchOpts (..),
    DSAddPropOpts (..),
    DSAddOptionOpts (..),
    DSUpdateOptionOpts (..),
    DSRemoveOptionOpts (..),
    DSRemovePropOpts (..),
    DSRenamePropOpts (..),
    SortSpec (..),
    SortDir (..),
    FilterExpr (..),
    FilterOp (..),
    FilterLogic (..),
) where

import Data.Map.Strict (Map)
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Prelude
import Numeric.Natural (Natural)

data DataSourceCommand
    = DSGet !DSGetOpts
    | DSQuery !DSQueryOpts
    | DSViews !DSViewsOpts
    | DSSearch !DSSearchOpts
    | DSAddProp !DSAddPropOpts
    | DSAddOption !DSAddOptionOpts
    | DSUpdateOption !DSUpdateOptionOpts
    | DSRemoveOption !DSRemoveOptionOpts
    | DSRemoveProp !DSRemovePropOpts
    | DSRenameProp !DSRenamePropOpts
    deriving stock (Show)

data DSGetOpts = DSGetOpts
    { dataSourceId :: !(Maybe Text)
    , outputFormat :: !OutputFormat
    }
    deriving stock (Show, Generic)

data DSQueryOpts = DSQueryOpts
    { dataSourceId :: !(Maybe Text)
    , outputFormat :: !OutputFormat
    , filterStatus :: !(Maybe Text)
    , filterSelect :: !(Map Text Text)
    , sorts :: ![SortSpec]
    , whereExprs :: ![FilterExpr]
    , filterLogic :: !FilterLogic
    , limit :: !(Maybe Natural)
    }
    deriving stock (Show, Generic)

data DSViewsOpts = DSViewsOpts
    { dataSourceId :: !(Maybe Text)
    , jsonOutput :: !Bool
    , includeLinked :: !Bool
    }
    deriving stock (Show, Generic)

data DSSearchOpts = DSSearchOpts
    { queryText :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data DSAddPropOpts = DSAddPropOpts
    { dataSourceId :: !(Maybe Text)
    , propName :: !Text
    , propType :: !Text
    , options :: !(Maybe Text)
    , numberFormat :: !(Maybe Text)
    , formula :: !(Maybe Text)
    , relatedDs :: !(Maybe Text)
    }
    deriving stock (Show, Generic)

data DSAddOptionOpts = DSAddOptionOpts
    { dataSourceId :: !(Maybe Text)
    , propName :: !Text
    , options :: ![Text]
    -- ^ Raw @VALUE@ or @VALUE:color@ specs; parsed and validated in the handler.
    }
    deriving stock (Show, Generic)

data DSUpdateOptionOpts = DSUpdateOptionOpts
    { dataSourceId :: !(Maybe Text)
    , propName :: !Text
    , optionName :: !Text
    -- ^ Current option name to match.
    , newName :: !(Maybe Text)
    -- ^ --to: new option name (id preserved for a non-destructive rename).
    , newColor :: !(Maybe Text)
    -- ^ --color: raw color token, validated in the handler.
    }
    deriving stock (Show, Generic)

data DSRemoveOptionOpts = DSRemoveOptionOpts
    { dataSourceId :: !(Maybe Text)
    , propName :: !Text
    , optionNames :: ![Text]
    -- ^ Repeatable --option: names to remove.
    , force :: !Bool
    -- ^ --force: confirm the data-affecting removal.
    }
    deriving stock (Show, Generic)

data DSRemovePropOpts = DSRemovePropOpts
    { dataSourceId :: !(Maybe Text)
    , propName :: !Text
    }
    deriving stock (Show, Generic)

data DSRenamePropOpts = DSRenamePropOpts
    { dataSourceId :: !(Maybe Text)
    , propName :: !Text
    , newName :: !Text
    }
    deriving stock (Show, Generic)

-- | Parsed sort specification from the --sort flag.
data SortSpec = SortSpec
    { sortProperty :: !Text
    , sortDirection :: !SortDir
    }
    deriving stock (Show)

-- | Sort direction for CLI sort specifications.
data SortDir = SortAsc | SortDesc
    deriving stock (Show)

-- | A parsed but not yet typed filter expression from the --where flag.
data FilterExpr = FilterExpr
    { property :: !Text
    , operator :: !FilterOp
    , value :: !(Maybe Text)
    }
    deriving stock (Show, Eq)

-- | Filter operators supported by the --where flag.
data FilterOp
    = OpEq
    | OpNeq
    | OpContains
    | OpNotContains
    | OpGt
    | OpGte
    | OpLt
    | OpLte
    | OpStartsWith
    | OpEndsWith
    | OpEmpty
    | OpNotEmpty
    | OpBefore
    | OpAfter
    | OpOnOrBefore
    | OpOnOrAfter
    | OpPastWeek
    | OpPastMonth
    | OpPastYear
    | OpThisWeek
    | OpNextWeek
    | OpNextMonth
    | OpNextYear
    deriving stock (Show, Eq)

-- | How to combine multiple filters.
data FilterLogic = LogicAnd | LogicOr
    deriving stock (Show)
