module NotionCli.Commands.DataSource.Parser (
    dataSourceCommandParser,
) where

import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import NotionCli.Commands.DataSource.Types (DSAddOptionOpts (..), DSAddPropOpts (..), DSGetOpts (..), DSQueryOpts (..), DSRemovePropOpts (..), DSRenamePropOpts (..), DSSearchOpts (..), DSViewsOpts (..), DataSourceCommand (..), FilterExpr (..), FilterLogic (..), FilterOp (..), SortDir (..), SortSpec (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import Numeric.Natural (Natural)
import Options.Applicative
import Options.Applicative qualified as Opt

dataSourceCommandParser :: Parser DataSourceCommand
dataSourceCommandParser =
    subparser
        ( command "get" (info (DSGet <$> dsGetParser <**> helper) (progDesc "Get data source metadata and schema"))
            <> command "query" (info (DSQuery <$> dsQueryParser <**> helper) (progDesc "Query pages in a data source"))
            <> command "views" (info (DSViews <$> dsViewsParser <**> helper) (progDesc "List views on a data source"))
            <> command "search" (info (DSSearch <$> dsSearchParser <**> helper) (progDesc "Search for data sources by name"))
            <> command "add-prop" (info (DSAddProp <$> dsAddPropParser <**> helper) (progDesc "Add a new property to the schema"))
            <> command "add-option" (info (DSAddOption <$> dsAddOptionParser <**> helper) (progDesc "Add options to a select/multi_select/status property (non-destructive)"))
            <> command "remove-prop" (info (DSRemoveProp <$> dsRemovePropParser <**> helper) (progDesc "Remove a property from the schema"))
            <> command "rename-prop" (info (DSRenameProp <$> dsRenamePropParser <**> helper) (progDesc "Rename a property in the schema"))
        )

dsGetParser :: Parser DSGetOpts
dsGetParser =
    DSGetOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> outputFormatParser

dsQueryParser :: Parser DSQueryOpts
dsQueryParser =
    DSQueryOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> outputFormatParser
        <*> optional (Text.pack <$> strOption (long "filter-status" <> metavar "VALUE" <> help "Filter by Status property value"))
        <*> filterSelectParser
        <*> many (option parseSortSpec (long "sort" <> metavar "PROPERTY:asc|desc" <> help "Sort by property (repeatable, first is primary)"))
        <*> many (option parseFilterExpr (long "where" <> metavar "PROPERTY:OP[:VALUE]" <> help "Filter by property (repeatable, schema-aware)"))
        <*> filterLogicParser
        <*> optional (option parseLimit (long "limit" <> metavar "N" <> help "Maximum number of results to return (default: unlimited)"))

parseLimit :: ReadM Natural
parseLimit = eitherReader $ \s -> case reads s :: [(Integer, String)] of
    [(n, "")] | n > 0 -> Right (fromInteger n)
    [(0, "")] -> Left "Expected a positive integer for --limit"
    [(n, "")] | n < 0 -> Left "Expected a non-negative integer for --limit"
    _ -> Left ("Could not parse '" <> s <> "' as an integer")

filterSelectParser :: Parser (Map.Map Text.Text Text.Text)
filterSelectParser =
    Map.fromList <$> many (option parseKeyValue (long "filter" <> metavar "PROPERTY=VALUE" <> help "Filter by select property (repeatable)"))
  where
    parseKeyValue :: ReadM (Text.Text, Text.Text)
    parseKeyValue = eitherReader $ \s ->
        case break (== '=') s of
            (_, []) -> Left "Expected PROPERTY=VALUE format"
            (k, _ : v) -> Right (Text.pack k, Text.pack v)

parseSortSpec :: ReadM SortSpec
parseSortSpec = eitherReader $ \s ->
    case breakOnLast ':' s of
        Nothing -> Left "Expected PROPERTY:asc or PROPERTY:desc"
        Just (prop, dirStr) ->
            case dirStr of
                "asc" -> Right SortSpec{sortProperty = Text.pack prop, sortDirection = SortAsc}
                "desc" -> Right SortSpec{sortProperty = Text.pack prop, sortDirection = SortDesc}
                _ -> Left ("Invalid sort direction '" <> dirStr <> "', expected 'asc' or 'desc'")

parseFilterExpr :: ReadM FilterExpr
parseFilterExpr = eitherReader $ \s ->
    case breakOnFirst ':' s of
        Nothing -> Left "Expected PROPERTY:OPERATOR or PROPERTY:OPERATOR:VALUE"
        Just (prop, rest) ->
            case breakOnFirst ':' rest of
                Nothing ->
                    -- No value segment: PROPERTY:OPERATOR
                    case parseOp rest of
                        Nothing -> Left ("Unknown filter operator '" <> rest <> "'")
                        Just op -> Right FilterExpr{property = Text.pack prop, operator = op, value = Nothing}
                Just (opStr, val) ->
                    case parseOp opStr of
                        Nothing -> Left ("Unknown filter operator '" <> opStr <> "'")
                        Just op -> Right FilterExpr{property = Text.pack prop, operator = op, value = Just (Text.pack val)}

parseOp :: String -> Maybe FilterOp
parseOp = \case
    "eq" -> Just OpEq
    "neq" -> Just OpNeq
    "contains" -> Just OpContains
    "not_contains" -> Just OpNotContains
    "gt" -> Just OpGt
    "gte" -> Just OpGte
    "lt" -> Just OpLt
    "lte" -> Just OpLte
    "starts_with" -> Just OpStartsWith
    "ends_with" -> Just OpEndsWith
    "empty" -> Just OpEmpty
    "not_empty" -> Just OpNotEmpty
    "before" -> Just OpBefore
    "after" -> Just OpAfter
    "on_or_before" -> Just OpOnOrBefore
    "on_or_after" -> Just OpOnOrAfter
    "past_week" -> Just OpPastWeek
    "past_month" -> Just OpPastMonth
    "past_year" -> Just OpPastYear
    "this_week" -> Just OpThisWeek
    "next_week" -> Just OpNextWeek
    "next_month" -> Just OpNextMonth
    "next_year" -> Just OpNextYear
    _ -> Nothing

filterLogicParser :: Parser FilterLogic
filterLogicParser =
    option readLogic (long "filter-logic" <> metavar "and|or" <> Opt.value LogicAnd <> help "How to combine filters (default: and)")
  where
    readLogic :: ReadM FilterLogic
    readLogic = eitherReader $ \case
        "and" -> Right LogicAnd
        "or" -> Right LogicOr
        other -> Left ("Invalid filter logic '" <> other <> "', expected 'and' or 'or'")

-- | Split a string on the last occurrence of a character.
breakOnLast :: Char -> String -> Maybe (String, String)
breakOnLast c s =
    case reverse (zip [0 :: Int ..] s) of
        [] -> Nothing
        xs -> case filter (\(_, ch) -> ch == c) xs of
            [] -> Nothing
            ((i, _) : _) -> Just (take i s, drop (i + 1) s)

-- | Split a string on the first occurrence of a character.
breakOnFirst :: Char -> String -> Maybe (String, String)
breakOnFirst c s =
    case break (== c) s of
        (_, []) -> Nothing
        (before, _ : after) -> Just (before, after)

dsViewsParser :: Parser DSViewsOpts
dsViewsParser =
    DSViewsOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> switch (long "json" <> help "Output raw JSON")
        <*> switch
            ( long "include-linked"
                <> help "Include views from linked_db blocks on other pages (off by default)"
            )

dsSearchParser :: Parser DSSearchOpts
dsSearchParser =
    DSSearchOpts
        <$> (Text.pack <$> strArgument (metavar "QUERY" <> help "Search query text"))
        <*> switch (long "json" <> help "Output raw JSON")

dsAddPropParser :: Parser DSAddPropOpts
dsAddPropParser =
    DSAddPropOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> (Text.pack <$> strOption (long "name" <> metavar "NAME" <> help "Name of the new property"))
        <*> (Text.pack <$> strOption (long "type" <> metavar "TYPE" <> help "Property type (e.g. rich_text, number, select, checkbox, date, url, email, phone_number, people, files, formula, relation, status)"))
        <*> optional (Text.pack <$> strOption (long "options" <> metavar "OPT1,OPT2,..." <> help "Comma-separated options for select, multi_select, or status types"))
        <*> optional (Text.pack <$> strOption (long "number-format" <> metavar "FORMAT" <> help "Number format (e.g. number, percent, dollar, euro)"))
        <*> optional (Text.pack <$> strOption (long "formula" <> metavar "EXPRESSION" <> help "Formula expression"))
        <*> optional (Text.pack <$> strOption (long "related-ds" <> metavar "DS_ID" <> help "Related data source ID for relation type"))

dsAddOptionParser :: Parser DSAddOptionOpts
dsAddOptionParser =
    DSAddOptionOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> (Text.pack <$> strOption (long "prop" <> metavar "NAME" <> help "Name of the select/multi_select/status property"))
        <*> some (Text.pack <$> strOption (long "option" <> metavar "VALUE[:color]" <> help "Option to add (repeatable). Optional :color is one of default, gray, brown, orange, yellow, green, blue, purple, pink, red."))

dsRemovePropParser :: Parser DSRemovePropOpts
dsRemovePropParser =
    DSRemovePropOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> (Text.pack <$> strOption (long "name" <> metavar "NAME" <> help "Name of the property to remove"))

dsRenamePropParser :: Parser DSRenamePropOpts
dsRenamePropParser =
    DSRenamePropOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> (Text.pack <$> strOption (long "name" <> metavar "NAME" <> help "Current name of the property"))
        <*> (Text.pack <$> strOption (long "to" <> metavar "NEW_NAME" <> help "New name for the property"))

outputFormatParser :: Parser OutputFormat
outputFormatParser =
    flag' Json (long "json" <> help "Output raw JSON")
        <|> pure Human
