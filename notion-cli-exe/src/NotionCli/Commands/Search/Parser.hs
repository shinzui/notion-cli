module NotionCli.Commands.Search.Parser (
    searchCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Search.Types (SearchCommand (..), SearchOpts (..))
import Options.Applicative

searchCommandParser :: Parser SearchCommand
searchCommandParser = Search <$> searchOptsParser

searchOptsParser :: Parser SearchOpts
searchOptsParser =
    SearchOpts
        <$> (Text.pack <$> strArgument (metavar "QUERY" <> help "Search query text"))
        <*> switch (long "pages" <> help "Only return pages")
        <*> switch (long "datasources" <> help "Only return data sources")
        <*> optional (Text.pack <$> strOption (long "sort" <> metavar "DIRECTION" <> help "Sort by last edited time (ascending or descending)"))
        <*> switch (long "json" <> help "Output raw JSON")
