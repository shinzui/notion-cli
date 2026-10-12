module NotionCli.Commands.Block.Parser
  ( blockCommandParser,
  )
where

import Data.Text qualified as Text
import NotionCli.Commands.Block.Types (BlockAddOpts (..), BlockChildrenOpts (..), BlockCommand (..), BlockDeleteOpts (..), BlockGetOpts (..), BlockMoveOpts (..), BlockUpdateOpts (..))
import Options.Applicative

blockCommandParser :: Parser BlockCommand
blockCommandParser =
  subparser
    ( command "get" (info (BlockGet <$> blockGetParser <**> helper) (progDesc "Retrieve a block"))
        <> command "children" (info (BlockChildren <$> blockChildrenParser <**> helper) (progDesc "List child blocks"))
        <> command "add" (info (BlockAdd <$> blockAddParser <**> helper) (progDesc "Add a block to a page or block"))
        <> command "update" (info (BlockUpdate <$> blockUpdateParser <**> helper) (progDesc "Update a block's content"))
        <> command "delete" (info (BlockDelete <$> blockDeleteParser <**> helper) (progDesc "Delete a block"))
        <> command "move" (info (BlockMove <$> blockMoveParser <**> helper) (progDesc "Move a block to a different parent"))
    )

blockGetParser :: Parser BlockGetOpts
blockGetParser =
  BlockGetOpts
    <$> (Text.pack <$> strArgument (metavar "BLOCK_ID" <> help "The block ID to retrieve"))
    <*> switch (long "json" <> help "Output raw JSON instead of formatted text")

blockChildrenParser :: Parser BlockChildrenOpts
blockChildrenParser =
  BlockChildrenOpts
    <$> (Text.pack <$> strArgument (metavar "PARENT_ID" <> help "Page or block ID whose children to list"))
    <*> switch (long "json" <> help "Output raw JSON instead of formatted text")

blockAddParser :: Parser BlockAddOpts
blockAddParser =
  BlockAddOpts
    <$> (Text.pack <$> strArgument (metavar "PARENT_ID" <> help "Page or block ID to add the block to"))
    <*> (Text.pack <$> strOption (long "type" <> metavar "TYPE" <> value "paragraph" <> help "Block type (default: paragraph)"))
    <*> optional (Text.pack <$> strArgument (metavar "TEXT" <> help "Block content text"))
    <*> switch (long "stdin" <> help "Read content text from standard input")
    <*> switch (long "markdown" <> help "Parse content as inline Markdown (text blocks only)")
    <*> optional (Text.pack <$> strOption (long "after" <> metavar "BLOCK_ID" <> help "Insert after this block"))
    <*> switch (long "start" <> help "Insert at the beginning of the parent")
    <*> switch (long "checked" <> help "Mark to-do as checked")
    <*> optional (Text.pack <$> strOption (long "language" <> metavar "LANG" <> help "Programming language for code blocks"))
    <*> optional (Text.pack <$> strOption (long "url" <> metavar "URL" <> help "External URL for media blocks (image, video, audio, file, pdf)"))
    <*> optional (Text.pack <$> strOption (long "caption" <> metavar "TEXT" <> help "Caption for media blocks"))
    <*> optional (Text.pack <$> strOption (long "file-name" <> metavar "NAME" <> help "Display name for file blocks"))
    <*> optional (strOption (long "file" <> metavar "PATH" <> help "Upload a local file for media blocks"))
    <*> switch (long "json" <> help "Output raw JSON instead of formatted text")

blockUpdateParser :: Parser BlockUpdateOpts
blockUpdateParser =
  BlockUpdateOpts
    <$> (Text.pack <$> strArgument (metavar "BLOCK_ID" <> help "The block ID to update"))
    <*> optional (Text.pack <$> strArgument (metavar "TEXT" <> help "New content text"))
    <*> switch (long "stdin" <> help "Read content text from standard input")
    <*> switch (long "markdown" <> help "Parse content as inline Markdown (text blocks only)")
    <*> optional
      ( flag' True (long "checked" <> help "Mark to-do as checked")
          <|> flag' False (long "no-checked" <> help "Mark to-do as unchecked")
      )
    <*> switch (long "json" <> help "Output raw JSON instead of formatted text")

blockDeleteParser :: Parser BlockDeleteOpts
blockDeleteParser =
  BlockDeleteOpts
    <$> (Text.pack <$> strArgument (metavar "BLOCK_ID" <> help "The block ID to delete"))
    <*> switch (long "json" <> help "Output raw JSON instead of formatted text")

blockMoveParser :: Parser BlockMoveOpts
blockMoveParser =
  BlockMoveOpts
    <$> (Text.pack <$> strArgument (metavar "BLOCK_ID" <> help "The block ID to move"))
    <*> (Text.pack <$> strOption (long "to" <> metavar "PARENT_ID" <> help "Destination page or block ID"))
    <*> optional (Text.pack <$> strOption (long "after" <> metavar "BLOCK_ID" <> help "Insert after this block in the destination"))
    <*> switch (long "json" <> help "Output raw JSON instead of formatted text")
