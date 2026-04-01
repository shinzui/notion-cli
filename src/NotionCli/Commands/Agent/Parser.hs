module NotionCli.Commands.Agent.Parser (
    agentCommandParser,
) where

import NotionCli.Commands.Agent.Types (AgentCommand (..), AssistOpts (..))
import Options.Applicative

agentCommandParser :: Parser AgentCommand
agentCommandParser =
    subparser
        ( command
            "assist"
            ( info
                (AgentAssist <$> assistOptsParser <**> helper)
                (progDesc "Launch Claude Code with notion-cli workspace context")
            )
        )

assistOptsParser :: Parser AssistOpts
assistOptsParser =
    AssistOpts
        <$> switch
            ( long "debug"
                <> help "Print the system prompt instead of launching Claude Code"
            )
