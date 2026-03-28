module NotionCli.Commands.Page.Types (
    PageCommand (..),
    PageGetOpts (..),
    OutputFormat (..),
) where

import NotionCli.Prelude

data PageCommand
    = PageGet !PageGetOpts
    deriving stock (Show)

data PageGetOpts = PageGetOpts
    { pageId :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data OutputFormat = Human | Json
    deriving stock (Show)
