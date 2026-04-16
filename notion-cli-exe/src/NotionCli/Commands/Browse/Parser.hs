module NotionCli.Commands.Browse.Parser (
    browseCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Browse.Types (BrowseCommand (..), BrowseOpts (..))
import NotionCli.Prelude
import Options.Applicative

browseCommandParser :: Parser BrowseCommand
browseCommandParser = Browse <$> browseOptsParser

browseOptsParser :: Parser BrowseOpts
browseOptsParser =
    BrowseOpts
        <$> optional
            ( Text.pack
                <$> strArgument
                    ( metavar "PAGE_OR_DATABASE"
                        <> help "A Notion page or database alias, UUID, or share URL. If omitted, an fzf picker of page and database aliases is shown."
                    )
            )
