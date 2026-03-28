module NotionCli.Config (
    AppConfig (..),
    loadConfig,
    withNotionClient,
) where

import Data.Text qualified as Text
import Notion.V1 (Methods, getClientEnv, makeMethods)
import NotionCli.Prelude
import System.Environment (lookupEnv)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

data AppConfig = AppConfig
    { notionToken :: !Text
    , notionBaseUrl :: !Text
    }
    deriving stock (Show, Generic)

loadConfig :: IO AppConfig
loadConfig = do
    mToken <- lookupEnv "NOTION_TOKEN"
    case mToken of
        Nothing -> do
            hPutStrLn stderr "Error: NOTION_TOKEN environment variable is not set."
            hPutStrLn stderr "Please set it to your Notion integration token."
            exitFailure
        Just token ->
            pure
                AppConfig
                    { notionToken = Text.pack token
                    , notionBaseUrl = "https://api.notion.com/v1"
                    }

withNotionClient :: AppConfig -> (Methods -> IO a) -> IO a
withNotionClient AppConfig{notionToken, notionBaseUrl} action = do
    clientEnv <- getClientEnv notionBaseUrl
    let methods = makeMethods clientEnv notionToken
    action methods
