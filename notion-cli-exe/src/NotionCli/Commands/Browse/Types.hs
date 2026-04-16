module NotionCli.Commands.Browse.Types (
    BrowseCommand (..),
    BrowseOpts (..),
) where

import NotionCli.Prelude

newtype BrowseCommand = Browse BrowseOpts
    deriving stock (Show)

newtype BrowseOpts = BrowseOpts
    { pageRef :: Maybe Text
    }
    deriving stock (Show)
