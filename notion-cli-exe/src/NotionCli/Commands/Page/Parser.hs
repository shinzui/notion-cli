module NotionCli.Commands.Page.Parser
  ( pageCommandParser,
  )
where

import Data.Text qualified as Text
import NotionCli.Commands.Page.Types (AssignOp (..), MarkdownSource (..), OutputFormat (..), PageCommand (..), PageCreateOpts (..), PageDeleteOpts (..), PageEditOpts (..), PageGetOpts (..), PageLinksOpts (..), PagePropsOpts (..), PageSetOpts (..), ParentRef (..))
import Options.Applicative

pageCommandParser :: Parser PageCommand
pageCommandParser =
  subparser
    ( command "get" (info (PageGet <$> pageGetParser <**> helper) (progDesc "Get a page and its content"))
        <> command "create" (info (PageCreate <$> pageCreateParser <**> helper) (progDesc "Create a new page in a database"))
        <> command "links" (info (PageLinks <$> pageLinksParser <**> helper) (progDesc "Extract links from a page"))
        <> command "props" (info (PageProps <$> pagePropsParser <**> helper) (progDesc "View all properties on a page"))
        <> command "set" (info (PageSet <$> pageSetParser <**> helper) (progDesc "Set properties on a page"))
        <> command "edit" (info (PageEdit <$> pageEditParser <**> helper) (progDesc "Edit page content with exact-match markdown replacements or insertions"))
        <> command "delete" (info (PageDelete <$> pageDeleteParser <**> helper) (progDesc "Move a page to Notion's trash (asks for terminal confirmation unless --yes)"))
    )

pageDeleteParser :: Parser PageDeleteOpts
pageDeleteParser =
  PageDeleteOpts
    <$> (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL"))
    <*> switch (long "yes" <> help "Skip confirmation; required when stdin is not a terminal")

pageGetParser :: Parser PageGetOpts
pageGetParser =
  PageGetOpts
    <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL (uses FZF if not provided)"))
    <*> outputFormatParser
    <*> switch (long "strict" <> help "With --markdown, exit with status 3 if Notion's markdown is truncated or has unrendered blocks")

-- | @--json@ and @--markdown@ combine: both together select 'MarkdownJson'.
outputFormatParser :: Parser OutputFormat
outputFormatParser =
  select
    <$> switch (long "json" <> help "Output JSON response data; with --markdown, output the markdown response (markdown, truncated, unknown_block_ids) as JSON")
    <*> switch (long "markdown" <> help "Output page content as Notion-flavored markdown; warns on stderr when Notion returns incomplete markdown")
  where
    select True True = MarkdownJson
    select True False = Json
    select False True = Markdown
    select False False = Human

pageCreateParser :: Parser PageCreateOpts
pageCreateParser =
  PageCreateOpts
    <$> parentRefParser
    <*> (Text.pack <$> strOption (long "title" <> metavar "TITLE" <> help "The title for the new page"))
    <*> markdownSourceParser
    <*> many (option parsePropAssignment (long "prop" <> metavar "NAME=VALUE" <> help "Set a property value on the new page (repeatable)"))
    <*> many (option parseFileAssignment (long "file" <> metavar "NAME=PATH" <> help "Upload a local file to a file property (repeatable)"))
    <*> optional (Text.pack <$> strOption (long "alias" <> metavar "KEY" <> help "Create an alias for the new page with this key"))
    <*> switch (long "auto-alias" <> help "Automatically create an alias derived from the page title")
    <*> switch (long "json" <> help "Print the created page as one JSON object after all blocks and alias work succeed")

markdownSourceParser :: Parser MarkdownSource
markdownSourceParser =
  let parsed = ParsedMarkdown <$> strOption (long "markdown" <> metavar "FILE" <> help "Path to a markdown file; parsed client-side into Notion blocks")
      raw = RawMarkdown <$> strOption (long "markdown-raw" <> metavar "FILE" <> help "Path to a markdown file; sent to Notion's server-side parser (DEPRECATED — see --markdown)")
   in parsed <|> raw <|> pure NoMarkdown

pageLinksParser :: Parser PageLinksOpts
pageLinksParser =
  PageLinksOpts
    <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL (uses FZF if not provided)"))
    <*> switch (long "json" <> help "Output links as JSON")

pagePropsParser :: Parser PagePropsOpts
pagePropsParser =
  PagePropsOpts
    <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL (uses FZF if not provided)"))
    <*> switch (long "json" <> help "Output properties as JSON")

pageSetParser :: Parser PageSetOpts
pageSetParser =
  PageSetOpts
    <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL (uses FZF if not provided)"))
    <*> many (option parsePropAssignment (long "prop" <> metavar "NAME=VALUE" <> help "Set a property value (use += to append, -= to remove for relations; repeats on one property apply in order)"))
    <*> many (option parseFileAssignment (long "file" <> metavar "NAME=PATH" <> help "Upload a local file to a file property (repeatable)"))
    <*> switch (long "create-missing-options" <> help "For select/multi_select/status, create the option if the value does not exist yet")

pageEditParser :: Parser PageEditOpts
pageEditParser =
  PageEditOpts
    <$> (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL"))
    <*> many (Text.pack <$> strOption (long "replace" <> metavar "OLD" <> help "Exact page markdown to replace; pair each --replace with a --with (repeatable)"))
    <*> many (Text.pack <$> strOption (long "with" <> metavar "NEW" <> help "Replacement markdown for the --replace at the same position (repeatable)"))
    <*> optional (strOption (long "replace-file" <> metavar "PATH" <> help "JSON array of {\"old_str\", \"new_str\", \"replace_all_matches\"?} objects; - reads stdin"))
    <*> switch (long "replace-all" <> help "Replace every occurrence of each search string instead of requiring exactly one")
    <*> optional (Text.pack <$> strOption (long "replace-range" <> metavar "SELECTION" <> help "Replace the passage matched by SELECTION (start...end) with --content"))
    <*> optional (Text.pack <$> strOption (long "insert-after" <> metavar "SELECTION" <> help "Insert --content after the passage matched by SELECTION"))
    <*> switch (long "insert-start" <> help "Insert --content at the start of the page")
    <*> switch (long "insert-end" <> help "Insert --content at the end of the page")
    <*> optional (Text.pack <$> strOption (long "content" <> metavar "MARKDOWN" <> help "Markdown to insert or to replace a range with"))
    <*> optional (strOption (long "content-file" <> metavar "PATH" <> help "Read --content markdown from a file; - reads stdin"))
    <*> switch (long "allow-deleting-content" <> help "Allow the edit to delete child pages or databases (off by default)")
    <*> switch (long "json" <> help "Print Notion's full response as JSON instead of the page markdown")

parsePropAssignment :: ReadM (Text.Text, AssignOp, Text.Text)
parsePropAssignment = eitherReader $ \s ->
  case splitAssignment s of
    Nothing -> Left "Expected NAME=VALUE, NAME+=VALUE, or NAME-=VALUE format"
    Just (k, op, v) -> Right (Text.pack k, op, Text.pack v)

splitAssignment :: String -> Maybe (String, AssignOp, String)
splitAssignment s = findOp s

findOp :: String -> Maybe (String, AssignOp, String)
findOp s =
  -- Try += first, then -=, then plain =
  case breakOnSubstr "+=" s of
    Just (k, v) | not (null k) -> Just (k, OpAppend, v)
    _ -> case breakOnSubstr "-=" s of
      Just (k, v) | not (null k) -> Just (k, OpRemove, v)
      _ -> case break (== '=') s of
        (_, []) -> Nothing
        (k, _ : v) -> Just (k, OpReplace, v)

breakOnSubstr :: String -> String -> Maybe (String, String)
breakOnSubstr _ [] = Nothing
breakOnSubstr pat s@(c : rest)
  | take (length pat) s == pat = Just ([], drop (length pat) s)
  | otherwise = case breakOnSubstr pat rest of
      Just (before, after) -> Just (c : before, after)
      Nothing -> Nothing

parseFileAssignment :: ReadM (Text.Text, FilePath)
parseFileAssignment = eitherReader $ \s ->
  case break (== '=') s of
    (_, []) -> Left "Expected NAME=PATH format"
    (k, _ : v) -> Right (Text.pack k, v)

parentRefParser :: Parser ParentRef
parentRefParser =
  (DatabaseRef . Text.pack <$> strOption (long "database" <> metavar "DATABASE_ID_OR_ALIAS" <> help "The target Notion database ID, alias, or share URL"))
    <|> (DataSourceRef . Text.pack <$> strOption (long "data-source" <> metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "The target Notion data source ID, alias, or share URL"))
    <|> (PageRef . Text.pack <$> strOption (long "page" <> metavar "PAGE_ID_OR_ALIAS" <> help "The target Notion page ID, alias, or share URL (creates a child page)"))
