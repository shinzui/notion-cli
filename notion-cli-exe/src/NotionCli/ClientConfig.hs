module NotionCli.ClientConfig
  ( notionClientConfig,
  )
where

import Notion.V1 (ClientConfig, defaultClientConfig)

notionClientConfig :: ClientConfig
notionClientConfig = defaultClientConfig
