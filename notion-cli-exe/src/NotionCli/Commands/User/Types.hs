module NotionCli.Commands.User.Types (
    UserCommand (..),
    UserListOpts (..),
    UserGetOpts (..),
    UserMeOpts (..),
    UserCacheCommand (..),
) where

import NotionCli.Prelude

data UserCommand
    = UserList !UserListOpts
    | UserGet !UserGetOpts
    | UserMe !UserMeOpts
    | UserCache !UserCacheCommand
    deriving stock (Show)

data UserListOpts = UserListOpts
    { jsonOutput :: !Bool
    }
    deriving stock (Show)

data UserGetOpts = UserGetOpts
    { userId :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show)

data UserMeOpts = UserMeOpts
    { jsonOutput :: !Bool
    }
    deriving stock (Show)

data UserCacheCommand
    = CacheRefresh !Bool
    | CacheClear !Bool
    deriving stock (Show)
