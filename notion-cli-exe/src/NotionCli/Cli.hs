module NotionCli.Cli (
    runCli,
) where

import Data.IORef (newIORef, readIORef, writeIORef)
import Data.Text qualified as Text
import Notion.V1 (Methods (..))
import NotionCli.Client (withNotionClient)
import NotionCli.CommandAlias (expandAlias)
import NotionCli.Commands.Agent (AgentCommand, agentCommandParser, handleAgentCommand)
import NotionCli.Commands.Alias (AliasCommand, aliasCommandParser, handleAliasCommand)
import NotionCli.Commands.Block (BlockCommand, blockCommandParser, handleBlockCommand)
import NotionCli.Commands.Browse (BrowseCommand, browseCommandParser, handleBrowseCommand)
import NotionCli.Commands.Comment (CommentCommand, commentCommandParser, handleCommentCommand)
import NotionCli.Commands.Completions (CompletionsCommand, completionsCommandParser, handleCompletionsCommand)
import NotionCli.Commands.Config (ConfigCommand, configCommandParser, handleConfigCommand)
import NotionCli.Commands.DataSource (DataSourceCommand, dataSourceCommandParser, handleDataSourceCommand)
import NotionCli.Commands.Database (DatabaseCommand, databaseCommandParser, handleDatabaseCommand)
import NotionCli.Commands.Group (GroupCommand, groupCommandParser, handleGroupCommand)
import NotionCli.Commands.Help (HelpCommand, handleHelpCommand, helpCommandParser)
import NotionCli.Commands.Kit (KitCommand, handleKitCommand, kitCommandParser)
import NotionCli.Commands.Page (PageCommand, handlePageCommand, pageCommandParser)
import NotionCli.Commands.Search (SearchCommand, handleSearchCommand, searchCommandParser)
import NotionCli.Commands.User (UserCommand, handleUserCommand, userCommandParser)
import NotionCli.Commands.View (ViewCommand, handleViewCommand, viewCommandParser)
import NotionCli.Config (resolveConfig)
import NotionCli.Config.Types (ResolvedConfig (..), UserConfig (..), defaultUserConfig)
import NotionCli.Config.UserConfig (loadUserConfig)
import NotionCli.Fzf (FzfConfig, detectFzfConfig)
import NotionCli.Pagination (fetchAll)
import NotionCli.Prelude
import NotionCli.UserCache (cacheIsPopulated, lookupUserName, populateCache, withUserCache)
import NotionCli.Version (appVersionWithGit)
import Options.Applicative
import System.Environment (getArgs)

data GlobalOpts = GlobalOpts
    { workspace :: !(Maybe Text)
    }
    deriving stock (Show)

data Command
    = Page !PageCommand
    | Block !BlockCommand
    | Browse !BrowseCommand
    | Comment !CommentCommand
    | Database !DatabaseCommand
    | DataSource !DataSourceCommand
    | Completions !CompletionsCommand
    | Config !ConfigCommand
    | Help !HelpCommand
    | Search !SearchCommand
    | User !UserCommand
    | View !ViewCommand
    | Alias !AliasCommand
    | Agent !AgentCommand
    | Group !GroupCommand
    | Kit !KitCommand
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
            <> command "block" (info (Block <$> blockCommandParser <**> helper) (progDesc "Manage Notion blocks"))
            <> command "browse" (info (Browse <$> browseCommandParser <**> helper) (progDesc "Open a Notion page or database in the Notion app or browser"))
            <> command "comment" (info (Comment <$> commentCommandParser <**> helper) (progDesc "Manage Notion comments"))
            <> command "database" (info (Database <$> databaseCommandParser <**> helper) (progDesc "Manage Notion databases"))
            <> command "datasource" (info (DataSource <$> dataSourceCommandParser <**> helper) (progDesc "Manage Notion data sources"))
            <> command "view" (info (View <$> viewCommandParser <**> helper) (progDesc "Manage Notion views"))
            <> command "search" (info (Search <$> searchCommandParser <**> helper) (progDesc "Search across the workspace"))
            <> command "user" (info (User <$> userCommandParser <**> helper) (progDesc "Manage Notion users"))
            <> command "alias" (info (Alias <$> aliasCommandParser <**> helper) (progDesc "Manage aliases for Notion resource IDs"))
            <> command "group" (info (Group <$> groupCommandParser <**> helper) (progDesc "Organize pages and databases into named groups"))
            <> command "completions" (info (Completions <$> completionsCommandParser <**> helper) (progDesc "Generate shell completion scripts"))
            <> command "config" (info (Config <$> configCommandParser <**> helper) (progDesc "Manage configuration"))
            <> command "help" (info (Help <$> helpCommandParser <**> helper) (progDesc "Show help for commands and topics"))
            <> command "agent" (info (Agent <$> agentCommandParser <**> helper) (progDesc "AI-assisted Notion workspace operations"))
            <> command "kit" (info (Kit <$> kitCommandParser <**> helper) (progDesc "Manage Claude Code skills and subagents"))
        )

fullCommandParser :: Parser FullCommand
fullCommandParser =
    FullCommand
        <$> globalOptsParser
        <*> commandsParser

versionOpt :: Parser (a -> a)
versionOpt =
    infoOption
        (Text.unpack appVersionWithGit)
        (long "version" <> help "Show version information")

opts :: ParserInfo FullCommand
opts =
    info
        (fullCommandParser <**> helper <**> versionOpt)
        (fullDesc <> header "ntn - CLI for interacting with a Notion workspace")

runCli :: IO ()
runCli = do
    userConf <- loadUserConfigForAliases
    fzfConfig <- detectFzfConfig
    rawArgs <- getArgs
    let expandedArgs = expandAlias (commandAliases userConf) rawArgs
    FullCommand{globalOpts, cmd} <-
        handleParseResult $
            execParserPure (prefs showHelpOnEmpty) opts expandedArgs
    let mWorkspace = workspace globalOpts
    case cmd of
        Completions completionsCmd -> handleCompletionsCommand completionsCmd
        Config configCmd -> handleConfigCommand mWorkspace configCmd
        Help helpCmd -> handleHelpCommand helpCmd
        Alias aliasCmd -> do
            config <- resolveConfig mWorkspace
            handleAliasCommand fzfConfig config aliasCmd
        Kit kitCmd -> handleKitCommand kitCmd
        Agent agentCmd -> do
            config <- resolveConfig mWorkspace
            handleAgentCommand config agentCmd
        Browse browseCmd -> do
            config <- resolveConfig mWorkspace
            handleBrowseCommand fzfConfig config browseCmd
        _ -> do
            config <- resolveConfig mWorkspace
            withNotionClient config $ \methods ->
                handleCommand fzfConfig config methods cmd

loadUserConfigForAliases :: IO UserConfig
loadUserConfigForAliases = do
    result <- loadUserConfig
    case result of
        Right cfg -> pure cfg
        Left _ -> pure defaultUserConfig

handleCommand :: FzfConfig -> ResolvedConfig -> Methods -> Command -> IO ()
handleCommand fzfConfig config methods = \case
    Page pageCmd -> do
        resolveUser <- mkUserNameResolver config methods
        handlePageCommand resolveUser fzfConfig config methods pageCmd
    Block blockCmd -> handleBlockCommand fzfConfig config methods blockCmd
    Comment commentCmd -> do
        resolveUser <- mkUserNameResolver config methods
        handleCommentCommand resolveUser fzfConfig config methods commentCmd
    Database dbCmd -> handleDatabaseCommand fzfConfig config methods dbCmd
    DataSource dsCmd -> handleDataSourceCommand fzfConfig config methods dsCmd
    View viewCmd -> handleViewCommand fzfConfig config methods viewCmd
    Search searchCmd -> handleSearchCommand methods searchCmd
    User userCmd -> handleUserCommand config methods userCmd
    Group groupCmd -> handleGroupCommand fzfConfig config methods groupCmd
    Completions _ -> error "unreachable: completions commands handled before client creation"
    Config _ -> error "unreachable: config commands handled before client creation"
    Help _ -> error "unreachable: help commands handled before client creation"
    Alias _ -> error "unreachable: alias commands handled before client creation"
    Agent _ -> error "unreachable: agent commands handled before client creation"
    Kit _ -> error "unreachable: kit commands handled before client creation"
    Browse _ -> error "unreachable: browse commands handled before client creation"

-- | Build a user-name resolver that lazily populates the cache on first use.
mkUserNameResolver :: ResolvedConfig -> Methods -> IO (Text -> IO Text)
mkUserNameResolver ResolvedConfig{dataDir, workspaceName = ws} methods = do
    checkedRef <- newIORef False
    pure $ \userId -> withUserCache dataDir $ \conn -> do
        checked <- readIORef checkedRef
        unless checked $ do
            populated <- cacheIsPopulated conn ws
            unless populated $ do
                users <- fetchAll (\cursor -> listUsers methods (Just 100) cursor)
                void $ populateCache conn ws users
            writeIORef checkedRef True
        mName <- lookupUserName conn ws userId
        pure (fromMaybe userId mName)
