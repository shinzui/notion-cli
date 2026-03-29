module NotionCli.Cli (
    runCli,
) where

import Data.Text qualified as Text
import Notion.V1 (Methods)
import NotionCli.Commands.Comment (CommentCommand, commentCommandParser, handleCommentCommand)
import NotionCli.Commands.Config (ConfigCommand, configCommandParser, handleConfigCommand)
import NotionCli.Commands.Help (HelpCommand, handleHelpCommand, helpCommandParser)
import NotionCli.Commands.Page (PageCommand, handlePageCommand, pageCommandParser)
import NotionCli.Config (resolveConfig, withNotionClient)
import NotionCli.Prelude
import Options.Applicative

data GlobalOpts = GlobalOpts
    { workspace :: !(Maybe Text)
    }
    deriving stock (Show)

data Command
    = Page !PageCommand
    | Comment !CommentCommand
    | Config !ConfigCommand
    | Help !HelpCommand
    deriving stock (Show)

data FullCommand = FullCommand
    { globalOpts :: !GlobalOpts
    , cmd :: !Command
    }
    deriving stock (Show)

globalOptsParser :: Parser GlobalOpts
globalOptsParser =
    GlobalOpts
        <$> optional
            ( Text.pack
                <$> strOption
                    ( long "workspace"
                        <> short 'w'
                        <> metavar "NAME"
                        <> help "Name of the workspace to use"
                    )
            )

commandsParser :: Parser Command
commandsParser =
    subparser
        ( command "page" (info (Page <$> pageCommandParser <**> helper) (progDesc "Manage Notion pages"))
            <> command "comment" (info (Comment <$> commentCommandParser <**> helper) (progDesc "Manage Notion comments"))
            <> command "config" (info (Config <$> configCommandParser <**> helper) (progDesc "Manage configuration"))
            <> command "help" (info (Help <$> helpCommandParser <**> helper) (progDesc "Show help for commands and topics"))
        )

fullCommandParser :: Parser FullCommand
fullCommandParser =
    FullCommand
        <$> globalOptsParser
        <*> commandsParser

opts :: ParserInfo FullCommand
opts =
    info
        (fullCommandParser <**> helper)
        (fullDesc <> header "notion-cli - CLI for interacting with a Notion workspace")

runCli :: IO ()
runCli = do
    FullCommand{globalOpts, cmd} <- execParser opts
    let mWorkspace = workspace globalOpts
    case cmd of
        Config configCmd -> handleConfigCommand mWorkspace configCmd
        Help helpCmd -> handleHelpCommand helpCmd
        _ -> do
            config <- resolveConfig mWorkspace
            withNotionClient config $ \methods ->
                handleCommand methods cmd

handleCommand :: Methods -> Command -> IO ()
handleCommand methods = \case
    Page pageCmd -> handlePageCommand methods pageCmd
    Comment commentCmd -> handleCommentCommand methods commentCmd
    Config _ -> error "unreachable: config commands handled before client creation"
    Help _ -> error "unreachable: help commands handled before client creation"
