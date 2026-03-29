module NotionCli.Commands.Alias.Types (
    AliasCommand (..),
    AliasSetOpts (..),
    AliasGetOpts (..),
    AliasRemoveOpts (..),
    ResourceRef (..),
) where

import NotionCli.Prelude

data AliasCommand
    = AliasSet !AliasSetOpts
    | AliasGet !AliasGetOpts
    | AliasList
    | AliasRemove !AliasRemoveOpts
    | AliasStatus
    deriving stock (Show)

data AliasSetOpts = AliasSetOpts
    { key :: !Text
    , resourceRef :: !ResourceRef
    , description :: !(Maybe Text)
    }
    deriving stock (Show, Generic)

data ResourceRef
    = PageRef !Text
    | DbRef !Text
    | DsRef !Text
    deriving stock (Show)

data AliasGetOpts = AliasGetOpts
    { key :: !Text
    }
    deriving stock (Show, Generic)

data AliasRemoveOpts = AliasRemoveOpts
    { key :: !Text
    }
    deriving stock (Show, Generic)
