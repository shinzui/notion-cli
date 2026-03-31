module NotionCli.Commands.DataSource.Types (
    DataSourceCommand (..),
    DSGetOpts (..),
    DSQueryOpts (..),
    DSViewsOpts (..),
    DSSearchOpts (..),
    SortSpec (..),
    SortDir (..),
    FilterExpr (..),
    FilterOp (..),
    FilterLogic (..),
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
    }
    deriving stock (Show, Generic)

data DSViewsOpts = DSViewsOpts
    { dataSourceId :: !(Maybe Text)
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data DSSearchOpts = DSSearchOpts
    { queryText :: !Text
    , jsonOutput :: !Bool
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
    deriving stock (Show)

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
    deriving stock (Show)

-- | How to combine multiple filters.
data FilterLogic = LogicAnd | LogicOr
    deriving stock (Show)
