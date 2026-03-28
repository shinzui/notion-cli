module NotionCli.Commands.Page.Parser (
    pageCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Page.Types (PageCommand (..), PageGetOpts (..))
import Options.Applicative

pageCommandParser :: Parser PageCommand
pageCommandParser =
    subparser
        (command "get" (info (PageGet <$> pageGetParser <**> helper) (progDesc "Get a page and its content")))

pageGetParser :: Parser PageGetOpts
pageGetParser =
    PageGetOpts
        <$> (Text.pack <$> strArgument (metavar "PAGE_ID" <> help "The Notion page ID"))
        <*> switch (long "json" <> help "Output raw JSON instead of formatted text")
