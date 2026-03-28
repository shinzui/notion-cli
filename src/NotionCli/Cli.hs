module NotionCli.Cli (
    runCli,
) where

import Notion.V1 (Methods)
import NotionCli.Config (loadConfig, withNotionClient)
import Options.Applicative

data PageCommand = PageStub
    deriving stock (Show)

data CommentCommand = CommentStub
    deriving stock (Show)

data Command
    = Page !PageCommand
    | Comment !CommentCommand
    deriving stock (Show)

commandsParser :: Parser Command
commandsParser =
    subparser
        ( command "page" (info (Page <$> pageCommandParser) (progDesc "Manage Notion pages"))
            <> command "comment" (info (Comment <$> commentCommandParser) (progDesc "Manage Notion comments"))
        )

pageCommandParser :: Parser PageCommand
pageCommandParser = pure PageStub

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
handleCommand _methods = \case
    Page _pageCmd -> putStrLn "page command not implemented yet"
    Comment _commentCmd -> putStrLn "comment command not implemented yet"
