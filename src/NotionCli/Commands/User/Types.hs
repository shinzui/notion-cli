module NotionCli.Commands.User.Types (
    UserCommand (..),
    UserListOpts (..),
    UserGetOpts (..),
    UserMeOpts (..),
) where

import NotionCli.Prelude

data UserCommand
    = UserList !UserListOpts
    | UserGet !UserGetOpts
    | UserMe !UserMeOpts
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
