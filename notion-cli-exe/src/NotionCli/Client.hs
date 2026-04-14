module NotionCli.Client (
    withNotionClient,
) where

import Notion.V1 (Methods, getClientEnv, makeMethods)
import NotionCli.Config.Types (ResolvedConfig (..))

withNotionClient :: ResolvedConfig -> (Methods -> IO a) -> IO a
withNotionClient ResolvedConfig{token, baseUrl} action = do
    clientEnv <- getClientEnv baseUrl
    let methods = makeMethods clientEnv token
    action methods
