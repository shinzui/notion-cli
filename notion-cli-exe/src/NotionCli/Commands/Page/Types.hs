module NotionCli.Commands.Page.Types
  ( PageCommand (..),
    PageGetOpts (..),
    PageCreateOpts (..),
    PageLinksOpts (..),
    PagePropsOpts (..),
    PageSetOpts (..),
    PageEditOpts (..),
    PageDeleteOpts (..),
    ParentRef (..),
    OutputFormat (..),
    AssignOp (..),
    MarkdownSource (..),
  )
where

import NotionCli.Prelude

data PageCommand
  = PageGet !PageGetOpts
  | PageCreate !PageCreateOpts
  | PageLinks !PageLinksOpts
  | PageProps !PagePropsOpts
  | PageSet !PageSetOpts
  | PageEdit !PageEditOpts
  | PageDelete !PageDeleteOpts
  deriving stock (Show)

data PageDeleteOpts = PageDeleteOpts
  { pageId :: !Text,
    yes :: !Bool
  }
  deriving stock (Show, Generic)

data PageGetOpts = PageGetOpts
  { pageId :: !(Maybe Text),
    outputFormat :: !OutputFormat,
    -- | @--strict@: exit 3 when Notion's markdown is incomplete
    strict :: !Bool
  }
  deriving stock (Show, Generic)

data PageCreateOpts = PageCreateOpts
  { parentRef :: !ParentRef,
    title :: !Text,
    markdownSource :: !MarkdownSource,
    propAssignments :: ![(Text, AssignOp, Text)],
    fileAssignments :: ![(Text, FilePath)],
    aliasKey :: !(Maybe Text),
    autoAlias :: !Bool,
    jsonOutput :: !Bool
  }
  deriving stock (Show, Generic)

-- | Source of the page body's markdown content.
--
-- 'ParsedMarkdown' routes the file through the client-side cmark-gfm
-- translator and sends the result as typed Notion blocks. 'RawMarkdown'
-- preserves the old server-side pass-through (deprecated) for operators
-- whose documents happen to render acceptably under Notion's parser.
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
  { pageId :: !(Maybe Text),
    jsonOutput :: !Bool
  }
  deriving stock (Show, Generic)

data PagePropsOpts = PagePropsOpts
  { pageId :: !(Maybe Text),
    jsonOutput :: !Bool
  }
  deriving stock (Show, Generic)

data PageSetOpts = PageSetOpts
  { pageId :: !(Maybe Text),
    propAssignments :: ![(Text, AssignOp, Text)],
    fileAssignments :: ![(Text, FilePath)],
    createMissingOptions :: !Bool
  }
  deriving stock (Show, Generic)

-- | Flags for @ntn page edit@. Combination rules are enforced by
-- 'NotionCli.Commands.Page.Edit.buildEditRequest', not the parser.
data PageEditOpts = PageEditOpts
  { pageId :: !Text,
    replaceOlds :: ![Text],
    replaceNews :: ![Text],
    replaceFile :: !(Maybe FilePath),
    replaceAll :: !Bool,
    replaceRange :: !(Maybe Text),
    insertAfter :: !(Maybe Text),
    insertStart :: !Bool,
    insertEnd :: !Bool,
    contentText :: !(Maybe Text),
    contentFile :: !(Maybe FilePath),
    allowDeletingContent :: !Bool,
    jsonOutput :: !Bool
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

-- | 'MarkdownJson' is @--markdown --json@ on @page get@: the markdown
-- response with its completeness fields, as JSON.
data OutputFormat = Human | Json | Markdown | MarkdownJson
  deriving stock (Show, Eq)
