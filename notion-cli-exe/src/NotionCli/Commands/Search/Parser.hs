module NotionCli.Commands.Search.Parser
  ( searchCommandParser,
  )
where

import Data.Text qualified as Text
import NotionCli.Commands.Search.Types (SearchCommand (..), SearchOpts (..), SearchOrder (..))
import Options.Applicative

searchCommandParser :: Parser SearchCommand
searchCommandParser = Search <$> searchOptsParser

searchOptsParser :: Parser SearchOpts
searchOptsParser =
  SearchOpts
    <$> (Text.pack <$> strArgument (metavar "QUERY" <> help "Search query text"))
    <*> switch (long "pages" <> help "Only return pages")
    <*> switch (long "datasources" <> help "Only return data sources")
    <*> optional (option (eitherReader parseSearchOrder) (long "sort" <> metavar "relevance|ascending|descending" <> help "Sort by relevance or last edited time"))
    <*> switch (long "json" <> help "Output raw JSON")

parseSearchOrder :: String -> Either String SearchOrder
parseSearchOrder = \case
  "relevance" -> Right Relevance
  "ascending" -> Right LastEditedAscending
  "descending" -> Right LastEditedDescending
  other -> Left $ "unknown sort order '" <> other <> "' (expected relevance, ascending, or descending)"
