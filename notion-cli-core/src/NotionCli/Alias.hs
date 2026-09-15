module NotionCli.Alias
  ( -- * Types
    ResourceType (..),
    Alias (..),
    resourceTypeToText,
    resourceTypeFromText,

    -- * Database operations
    withAliasDb,
    setAlias,
    getAlias,
    listAliases,
    removeAlias,

    -- * Resolution
    resolveIdOrAlias,
    resolveIdOrAliasAmong,
    looksLikeUUID,
  )
where

import NotionCli.Alias.Db (getAlias, listAliases, removeAlias, setAlias, withAliasDb)
import NotionCli.Alias.Resolve (looksLikeUUID, resolveIdOrAlias, resolveIdOrAliasAmong)
import NotionCli.Alias.Types (Alias (..), ResourceType (..), resourceTypeFromText, resourceTypeToText)
