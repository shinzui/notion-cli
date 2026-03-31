module NotionCli.Commands.Page.Types (
    PageCommand (..),
    PageGetOpts (..),
    PageCreateOpts (..),
    PageLinksOpts (..),
    PagePropsOpts (..),
    PageSetOpts (..),
    ParentRef (..),
    OutputFormat (..),
) where

import NotionCli.Prelude

data PageCommand
    = PageGet !PageGetOpts
    | PageCreate !PageCreateOpts
    | PageLinks !PageLinksOpts
    | PageProps !PagePropsOpts
    | PageSet !PageSetOpts
    deriving stock (Show)

data PageGetOpts = PageGetOpts
    { pageId :: !(Maybe Text)
    , outputFormat :: !OutputFormat
    }
    deriving stock (Show, Generic)

data PageCreateOpts = PageCreateOpts
    { parentRef :: !ParentRef
    , title :: !Text
    , markdownFile :: !(Maybe FilePath)
    , aliasKey :: !(Maybe Text)
    , autoAlias :: !Bool
    }
    deriving stock (Show, Generic)

data ParentRef
    = DatabaseRef !Text
    | DataSourceRef !Text
    | PageRef !Text
    deriving stock (Show)

data PageLinksOpts = PageLinksOpts
    { pageId :: !(Maybe Text)
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data PagePropsOpts = PagePropsOpts
    { pageId :: !(Maybe Text)
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data PageSetOpts = PageSetOpts
    { pageId :: !(Maybe Text)
    , propAssignments :: ![(Text, Text)]
    , fileAssignments :: ![(Text, FilePath)]
    }
    deriving stock (Show, Generic)

data OutputFormat = Human | Json | Markdown
    deriving stock (Show)
