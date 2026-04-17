module NotionCli.Commands.Group.Types (
    GroupCommand (..),
    GroupCreateOpts (..),
    GroupDeleteOpts (..),
    GroupShowOpts (..),
    GroupRenameOpts (..),
    GroupAddOpts (..),
    GroupResourceRef (..),
    GroupRemoveOpts (..),
    RemoveTarget (..),
    GroupRefreshOpts (..),
) where

import NotionCli.Prelude

data GroupCommand
    = GroupCreate !GroupCreateOpts
    | GroupDelete !GroupDeleteOpts
    | GroupList
    | GroupShow !GroupShowOpts
    | GroupRename !GroupRenameOpts
    | GroupAdd !GroupAddOpts
    | GroupRemove !GroupRemoveOpts
    | GroupRefresh !GroupRefreshOpts
    deriving stock (Show)

data GroupCreateOpts = GroupCreateOpts
    { name :: !Text
    , description :: !(Maybe Text)
    }
    deriving stock (Show, Generic)

data GroupDeleteOpts = GroupDeleteOpts
    { name :: !Text
    }
    deriving stock (Show, Generic)

data GroupShowOpts = GroupShowOpts
    { name :: !Text
    }
    deriving stock (Show, Generic)

data GroupRenameOpts = GroupRenameOpts
    { oldName :: !Text
    , newName :: !Text
    }
    deriving stock (Show, Generic)

data GroupAddOpts = GroupAddOpts
    { name :: !Text
    , resourceRef :: !GroupResourceRef
    , skipValidation :: !Bool
    }
    deriving stock (Show, Generic)

data GroupResourceRef
    = GroupPageRef !Text
    | GroupDatabaseRef !Text
    | GroupDataSourceRef !Text
    deriving stock (Show)

data GroupRemoveOpts = GroupRemoveOpts
    { name :: !Text
    , target :: !RemoveTarget
    }
    deriving stock (Show, Generic)

data RemoveTarget
    = RemoveByPosition !Int
    | RemoveByAliasKey !Text
    deriving stock (Show)

data GroupRefreshOpts = GroupRefreshOpts
    { name :: !Text
    }
    deriving stock (Show, Generic)
