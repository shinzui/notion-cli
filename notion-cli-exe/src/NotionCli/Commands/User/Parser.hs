module NotionCli.Commands.User.Parser (
    userCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.User.Types (UserCacheCommand (..), UserCommand (..), UserGetOpts (..), UserListOpts (..), UserMeOpts (..))
import Options.Applicative

userCommandParser :: Parser UserCommand
userCommandParser =
    subparser
        ( command "list" (info (UserList <$> userListParser <**> helper) (progDesc "List all users in the workspace"))
            <> command "get" (info (UserGet <$> userGetParser <**> helper) (progDesc "Get a user by ID"))
            <> command "me" (info (UserMe <$> userMeParser <**> helper) (progDesc "Show the current bot user"))
            <> command "cache" (info (UserCache <$> userCacheParser <**> helper) (progDesc "Manage the user name cache"))
        )

userListParser :: Parser UserListOpts
userListParser =
    UserListOpts
        <$> switch (long "json" <> help "Output raw JSON")

userGetParser :: Parser UserGetOpts
userGetParser =
    UserGetOpts
        <$> (Text.pack <$> strArgument (metavar "USER_ID" <> help "The user UUID to retrieve"))
        <*> switch (long "json" <> help "Output raw JSON")

userMeParser :: Parser UserMeOpts
userMeParser =
    UserMeOpts
        <$> switch (long "json" <> help "Output raw JSON")

userCacheParser :: Parser UserCacheCommand
userCacheParser =
    subparser
        ( command "refresh" (info (CacheRefresh <$> switch (long "json" <> help "Output raw JSON") <**> helper) (progDesc "Refresh the user name cache"))
            <> command "clear" (info (CacheClear <$> switch (long "json" <> help "Output raw JSON") <**> helper) (progDesc "Clear the user name cache"))
        )
