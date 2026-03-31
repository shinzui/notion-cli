module NotionCli.Alias.Types (
    ResourceType (..),
    Alias (..),
    resourceTypeToText,
    resourceTypeFromText,
) where

import NotionCli.Prelude

data ResourceType
    = PageResource
    | DatabaseResource
    | DataSourceResource
    | ViewResource
    deriving stock (Show, Eq)

data Alias = Alias
    { key :: !Text
    , workspace :: !Text
    , resourceType :: !ResourceType
    , resourceId :: !Text
    , description :: !(Maybe Text)
    , createdAt :: !Text
    }
    deriving stock (Show, Eq)

resourceTypeToText :: ResourceType -> Text
resourceTypeToText = \case
    PageResource -> "page"
    DatabaseResource -> "database"
    DataSourceResource -> "data-source"
    ViewResource -> "view"

resourceTypeFromText :: Text -> Maybe ResourceType
resourceTypeFromText = \case
    "page" -> Just PageResource
    "database" -> Just DatabaseResource
    "data-source" -> Just DataSourceResource
    "view" -> Just ViewResource
    _ -> Nothing
