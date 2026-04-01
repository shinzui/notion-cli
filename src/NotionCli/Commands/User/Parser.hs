module NotionCli.Commands.User.Parser (
    userCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.User.Types (UserCommand (..), UserGetOpts (..), UserListOpts (..), UserMeOpts (..))
import Options.Applicative

userCommandParser :: Parser UserCommand
userCommandParser =
    subparser
        ( command "list" (info (UserList <$> userListParser <**> helper) (progDesc "List all users in the workspace"))
            <> command "get" (info (UserGet <$> userGetParser <**> helper) (progDesc "Get a user by ID"))
            <> command "me" (info (UserMe <$> userMeParser <**> helper) (progDesc "Show the current bot user"))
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
