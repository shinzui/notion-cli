module NotionCli.Client
  ( withNotionClient,
  )
where

import Notion.V1 (Methods, getClientEnv, makeMethodsWithEnv)
import NotionCli.ClientConfig (notionClientConfig)
import NotionCli.Config.Types (ResolvedConfig (..))

withNotionClient :: ResolvedConfig -> (Methods -> IO a) -> IO a
withNotionClient ResolvedConfig {token, baseUrl} action = do
  clientEnv <- getClientEnv baseUrl
  let methods = makeMethodsWithEnv notionClientConfig clientEnv token
  action methods
