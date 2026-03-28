module NotionCli.Cli (
    runCli,
) where

import Notion.V1 (Methods)
import NotionCli.Commands.Page (PageCommand, handlePageCommand, pageCommandParser)
import NotionCli.Config (loadConfig, withNotionClient)
import Options.Applicative

data CommentCommand = CommentStub
    deriving stock (Show)

data Command
    = Page !PageCommand
    | Comment !CommentCommand
    deriving stock (Show)

commandsParser :: Parser Command
commandsParser =
    subparser
        ( command "page" (info (Page <$> pageCommandParser <**> helper) (progDesc "Manage Notion pages"))
            <> command "comment" (info (Comment <$> commentCommandParser <**> helper) (progDesc "Manage Notion comments"))
        )

commentCommandParser :: Parser CommentCommand
commentCommandParser = pure CommentStub

opts :: ParserInfo Command
opts =
    info
        (commandsParser <**> helper)
        (fullDesc <> header "notion-cli - CLI for interacting with a Notion workspace")

runCli :: IO ()
runCli = do
    cmd <- execParser opts
    config <- loadConfig
    withNotionClient config $ \methods ->
        handleCommand methods cmd

handleCommand :: Methods -> Command -> IO ()
handleCommand methods = \case
    Page pageCmd -> handlePageCommand methods pageCmd
    Comment _commentCmd -> putStrLn "comment command not implemented yet"
