module NotionCli.Group.Types (
    Group (..),
    GroupMember (..),
    MemberKind (..),
    GroupMemberResourceType (..),
    memberResourceTypeToText,
    memberResourceTypeFromText,
    memberResourceTypeToAlias,
) where

import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Prelude

data GroupMemberResourceType
    = GroupPage
    | GroupDatabase
    | GroupDataSource
    deriving stock (Show, Eq)

memberResourceTypeToText :: GroupMemberResourceType -> Text
memberResourceTypeToText = \case
    GroupPage -> "page"
    GroupDatabase -> "database"
    GroupDataSource -> "data-source"

memberResourceTypeFromText :: Text -> Maybe GroupMemberResourceType
memberResourceTypeFromText = \case
    "page" -> Just GroupPage
    "database" -> Just GroupDatabase
    "data-source" -> Just GroupDataSource
    _ -> Nothing

{- | Lift a member resource type to the broader alias 'ResourceType', so it can
be compared against an alias's declared type during validation.
-}
memberResourceTypeToAlias :: GroupMemberResourceType -> ResourceType
memberResourceTypeToAlias = \case
    GroupPage -> PageResource
    GroupDatabase -> DatabaseResource
    GroupDataSource -> DataSourceResource

data MemberKind
    = DirectId !Text
    | AliasRef !Text
    deriving stock (Show, Eq)

data GroupMember = GroupMember
    { groupName :: !Text
    , position :: !Int
    , resourceType :: !GroupMemberResourceType
    , kind :: !MemberKind
    , addedAt :: !Text
    }
    deriving stock (Show, Eq)

data Group = Group
    { name :: !Text
    , workspace :: !Text
    , description :: !(Maybe Text)
    , createdAt :: !Text
    }
    deriving stock (Show, Eq)
