module NotionCli.Alias (
    -- * Types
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
) where

import NotionCli.Alias.Db (getAlias, listAliases, removeAlias, setAlias, withAliasDb)
import NotionCli.Alias.Resolve (resolveIdOrAlias)
import NotionCli.Alias.Types (Alias (..), ResourceType (..), resourceTypeFromText, resourceTypeToText)
