module NotionCli.Commands.Page.Handler (
    handlePageCommand,
) where

import Data.String (fromString)
import Data.Text qualified as Text
import Notion.V1 (Methods (..))
import NotionCli.Commands.Page.Print (printPage, printPageJson)
import NotionCli.Commands.Page.Types (PageCommand (..), PageGetOpts (..))
import NotionCli.Pagination (fetchAll)

handlePageCommand :: Methods -> PageCommand -> IO ()
handlePageCommand methods = \case
    PageGet PageGetOpts{pageId, jsonOutput} -> do
        let uuid = fromString (Text.unpack pageId)
        page <- retrievePage methods uuid
        blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
        if jsonOutput
            then printPageJson page blocks
            else printPage page blocks
