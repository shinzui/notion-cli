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
                    ( metavar "PAGE_ID_OR_ALIAS"
                        <> help "A Notion page ID, alias, or share URL. If omitted, an fzf picker of page aliases is shown."
                    )
            )
