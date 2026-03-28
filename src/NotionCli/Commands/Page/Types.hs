module NotionCli.Commands.Page.Types (
    PageCommand (..),
    PageGetOpts (..),
    PageCreateOpts (..),
    OutputFormat (..),
) where

import NotionCli.Prelude

data PageCommand
    = PageGet !PageGetOpts
    | PageCreate !PageCreateOpts
    deriving stock (Show)

data PageGetOpts = PageGetOpts
    { pageId :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data PageCreateOpts = PageCreateOpts
    { databaseId :: !Text
    , title :: !Text
    }
    deriving stock (Show, Generic)

data OutputFormat = Human | Json
    deriving stock (Show)
