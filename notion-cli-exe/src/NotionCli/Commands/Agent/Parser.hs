module NotionCli.Commands.Agent.Parser (
    agentCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Agent.Types (AgentCommand (..), AssistOpts (..))
import Options.Applicative

agentCommandParser :: Parser AgentCommand
agentCommandParser =
    subparser
        ( command
            "assist"
            ( info
                (AgentAssist <$> assistOptsParser <**> helper)
                (progDesc "Launch Claude Code with ntn workspace context")
            )
        )

assistOptsParser :: Parser AssistOpts
assistOptsParser =
    AssistOpts
        <$> switch
            ( long "debug"
                <> help "Print the system prompt instead of launching the agent"
            )
        <*> optional
            ( option
                (Text.pack <$> str)
                ( long "provider"
                    <> metavar "PROVIDER"
                    <> help "Agent provider: claude-cli (default), codex-cli, anthropic, or openai"
                )
            )
        <*> optional
            ( option
                (Text.pack <$> str)
                ( long "model"
                    <> metavar "MODEL"
                    <> help "Model name (e.g., sonnet, gpt-5). Defaults to the provider's choice."
                )
            )
