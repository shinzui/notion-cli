module NotionCli.Commands.Block.Types (
    BlockCommand (..),
    BlockGetOpts (..),
    BlockChildrenOpts (..),
    BlockAddOpts (..),
    BlockUpdateOpts (..),
    BlockDeleteOpts (..),
    BlockMoveOpts (..),
) where

import NotionCli.Prelude

data BlockCommand
    = BlockGet !BlockGetOpts
    | BlockChildren !BlockChildrenOpts
    | BlockAdd !BlockAddOpts
    | BlockUpdate !BlockUpdateOpts
    | BlockDelete !BlockDeleteOpts
    | BlockMove !BlockMoveOpts
    deriving stock (Show)

data BlockGetOpts = BlockGetOpts
    { blockId :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data BlockChildrenOpts = BlockChildrenOpts
    { parentId :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data BlockAddOpts = BlockAddOpts
    { parentId :: !Text
    , blockType :: !Text
    , contentText :: !(Maybe Text)
    , useStdin :: !Bool
    , afterBlockId :: !(Maybe Text)
    , insertAtStart :: !Bool
    , checked :: !Bool
    , language :: !(Maybe Text)
    , urlSource :: !(Maybe Text)
    , captionText :: !(Maybe Text)
    , fileName :: !(Maybe Text)
    , filePath :: !(Maybe FilePath)
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data BlockUpdateOpts = BlockUpdateOpts
    { blockId :: !Text
    , contentText :: !(Maybe Text)
    , useStdin :: !Bool
    , setChecked :: !(Maybe Bool)
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data BlockDeleteOpts = BlockDeleteOpts
    { blockId :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)

data BlockMoveOpts = BlockMoveOpts
    { blockId :: !Text
    , toParentId :: !Text
    , afterBlockId :: !(Maybe Text)
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)
