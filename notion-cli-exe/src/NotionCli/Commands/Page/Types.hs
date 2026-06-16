module NotionCli.Commands.Page.Types (
    PageCommand (..),
    PageGetOpts (..),
    PageCreateOpts (..),
    PageLinksOpts (..),
    PagePropsOpts (..),
    PageSetOpts (..),
    ParentRef (..),
    OutputFormat (..),
    AssignOp (..),
    MarkdownSource (..),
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
    , markdownSource :: !MarkdownSource
    , propAssignments :: ![(Text, AssignOp, Text)]
    , fileAssignments :: ![(Text, FilePath)]
    , aliasKey :: !(Maybe Text)
    , autoAlias :: !Bool
    }
    deriving stock (Show, Generic)

{- | Source of the page body's markdown content.

'ParsedMarkdown' routes the file through the client-side cmark-gfm
translator and sends the result as typed Notion blocks. 'RawMarkdown'
preserves the old server-side pass-through (deprecated) for operators
whose documents happen to render acceptably under Notion's parser.
-}
data MarkdownSource
    = NoMarkdown
    | ParsedMarkdown !FilePath
    | RawMarkdown !FilePath
    deriving stock (Show)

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
    , propAssignments :: ![(Text, AssignOp, Text)]
    , fileAssignments :: ![(Text, FilePath)]
    , createMissingOptions :: !Bool
    }
    deriving stock (Show, Generic)

-- | Assignment operator for property updates.
data AssignOp
    = -- | Replace the entire property value
      OpReplace
    | -- | Append to a list property (relations, people)
      OpAppend
    | -- | Remove from a list property (relations, people)
      OpRemove
    deriving stock (Show, Eq)

data OutputFormat = Human | Json | Markdown
    deriving stock (Show)
