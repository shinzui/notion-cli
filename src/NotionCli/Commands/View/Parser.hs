module NotionCli.Commands.View.Parser (
    viewCommandParser,
) where

import Data.Text qualified as Text
import Notion.V1.Views (ViewType (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Commands.View.Types (SortDir (..), SortSpec (..), VCreateOpts (..), VDeleteOpts (..), VGetOpts (..), VUpdateOpts (..), ViewCommand (..))
import Options.Applicative

viewCommandParser :: Parser ViewCommand
viewCommandParser =
    subparser
        ( command "get" (info (VGet <$> vGetParser <**> helper) (progDesc "Get view details"))
            <> command "create" (info (VCreate <$> vCreateParser <**> helper) (progDesc "Create a new view on a data source"))
            <> command "update" (info (VUpdate <$> vUpdateParser <**> helper) (progDesc "Update an existing view"))
            <> command "delete" (info (VDelete <$> vDeleteParser <**> helper) (progDesc "Delete a view"))
        )

vGetParser :: Parser VGetOpts
vGetParser =
    VGetOpts
        <$> optional (Text.pack <$> strArgument (metavar "VIEW_ID_OR_ALIAS" <> help "A Notion view ID, alias, or share URL (uses FZF if not provided)"))
        <*> outputFormatParser

vCreateParser :: Parser VCreateOpts
vCreateParser =
    VCreateOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> optional (Text.pack <$> strOption (long "database" <> metavar "DATABASE_ID" <> help "Parent database ID (required by the Notion API)"))
        <*> (Text.pack <$> strOption (long "name" <> metavar "NAME" <> help "Name of the view"))
        <*> option parseViewType (long "type" <> metavar "TYPE" <> help "View type (table, board, list, calendar, timeline, gallery, form, chart, map, dashboard)")
        <*> many (option parseSortSpec (long "sort" <> metavar "PROPERTY:asc|desc" <> help "Sort by property (repeatable, first is primary)"))
        <*> optional (Text.pack <$> strOption (long "filter-json" <> metavar "JSON" <> help "Raw JSON filter object"))
        <*> optional (Text.pack <$> strOption (long "config-json" <> metavar "JSON" <> help "Raw JSON view configuration object"))
        <*> outputFormatParser

vUpdateParser :: Parser VUpdateOpts
vUpdateParser =
    VUpdateOpts
        <$> optional (Text.pack <$> strArgument (metavar "VIEW_ID_OR_ALIAS" <> help "A Notion view ID, alias, or share URL (uses FZF if not provided)"))
        <*> optional (Text.pack <$> strOption (long "name" <> metavar "NAME" <> help "New name for the view"))
        <*> many (option parseSortSpec (long "sort" <> metavar "PROPERTY:asc|desc" <> help "Sort by property (repeatable, first is primary)"))
        <*> optional (Text.pack <$> strOption (long "filter-json" <> metavar "JSON" <> help "Raw JSON filter object"))
        <*> optional (Text.pack <$> strOption (long "config-json" <> metavar "JSON" <> help "Raw JSON view configuration object"))
        <*> outputFormatParser

vDeleteParser :: Parser VDeleteOpts
vDeleteParser =
    VDeleteOpts
        <$> optional (Text.pack <$> strArgument (metavar "VIEW_ID_OR_ALIAS" <> help "A Notion view ID, alias, or share URL (uses FZF if not provided)"))

parseViewType :: ReadM ViewType
parseViewType = eitherReader $ \case
    "table" -> Right TableView
    "board" -> Right BoardView
    "list" -> Right ListViewType
    "calendar" -> Right CalendarView
    "timeline" -> Right TimelineView
    "gallery" -> Right GalleryView
    "form" -> Right FormView
    "chart" -> Right ChartView
    "map" -> Right MapView
    "dashboard" -> Right DashboardView
    other -> Left ("Unknown view type '" <> other <> "'. Expected: table, board, list, calendar, timeline, gallery, form, chart, map, dashboard")

parseSortSpec :: ReadM SortSpec
parseSortSpec = eitherReader $ \s ->
    case breakOnLast ':' s of
        Nothing -> Left "Expected PROPERTY:asc or PROPERTY:desc"
        Just (prop, dirStr) ->
            case dirStr of
                "asc" -> Right SortSpec{sortProperty = Text.pack prop, sortDirection = SortAsc}
                "desc" -> Right SortSpec{sortProperty = Text.pack prop, sortDirection = SortDesc}
                _ -> Left ("Invalid sort direction '" <> dirStr <> "', expected 'asc' or 'desc'")

breakOnLast :: Char -> String -> Maybe (String, String)
breakOnLast c s =
    case reverse (zip [0 :: Int ..] s) of
        [] -> Nothing
        xs -> case filter (\(_, ch) -> ch == c) xs of
            [] -> Nothing
            ((i, _) : _) -> Just (take i s, drop (i + 1) s)

outputFormatParser :: Parser OutputFormat
outputFormatParser =
    flag' Json (long "json" <> help "Output raw JSON")
        <|> pure Human
