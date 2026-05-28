module NotionCli.Commands.Agent.ConfigTest (tests) where

import Data.Text qualified as Text
import NotionCli.Commands.Agent.Completion
import NotionCli.Commands.Agent.Config
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, testCase, (@?=))

blank :: AgentConfigInputs
blank =
    AgentConfigInputs
        { cliProvider = Nothing
        , cliModel = Nothing
        , envProvider = Nothing
        , envModel = Nothing
        , projectProvider = Nothing
        , projectModel = Nothing
        , userProvider = Nothing
        , userModel = Nothing
        }

tests :: TestTree
tests =
    testGroup
        "Agent.Config"
        [ testGroup
            "resolveAgentModelConfig"
            [ testCase "all-blank inputs yield the built-in default" $
                resolveAgentModelConfig blank
                    @?= Right defaultAgentModelConfig
            , testCase "CLI flag beats env, project, user" $
                resolveAgentModelConfig
                    blank
                        { cliProvider = Just "codex-cli"
                        , envProvider = Just "anthropic"
                        , projectProvider = Just "openai"
                        , userProvider = Just "claude-cli"
                        }
                    @?= Right
                        ( AgentModelConfig
                            { agentProvider = AgentProviderCodexCli
                            , agentModel = Nothing
                            }
                        )
            , testCase "env beats project and user" $
                resolveAgentModelConfig
                    blank
                        { envProvider = Just "openai"
                        , projectProvider = Just "claude-cli"
                        , userProvider = Just "anthropic"
                        }
                    @?= Right
                        ( AgentModelConfig
                            { agentProvider = AgentProviderOpenAI
                            , agentModel = Nothing
                            }
                        )
            , testCase "project beats user" $
                resolveAgentModelConfig
                    blank
                        { projectProvider = Just "anthropic"
                        , userProvider = Just "openai"
                        }
                    @?= Right
                        ( AgentModelConfig
                            { agentProvider = AgentProviderAnthropic
                            , agentModel = Nothing
                            }
                        )
            , testCase "blank strings are treated as absent" $
                resolveAgentModelConfig
                    blank
                        { cliProvider = Just "   "
                        , envProvider = Just ""
                        , projectProvider = Just "codex-cli"
                        }
                    @?= Right
                        ( AgentModelConfig
                            { agentProvider = AgentProviderCodexCli
                            , agentModel = Nothing
                            }
                        )
            , testCase "model resolves independently of provider" $
                resolveAgentModelConfig
                    blank
                        { cliProvider = Just "claude-cli"
                        , envModel = Just "sonnet"
                        }
                    @?= Right
                        ( AgentModelConfig
                            { agentProvider = AgentProviderClaudeCli
                            , agentModel = Just "sonnet"
                            }
                        )
            , testCase "invalid provider returns a useful error" $
                case resolveAgentModelConfig blank{cliProvider = Just "llama"} of
                    Left err ->
                        assertBool "error names accepted values" $
                            Text.isInfixOf "claude-cli" err
                                && Text.isInfixOf "codex-cli" err
                    Right _ -> assertBool "expected Left" False
            , testCase "an invalid lower-priority provider is preempted by a valid higher-priority one" $
                resolveAgentModelConfig
                    blank
                        { cliProvider = Just "claude-cli"
                        , userProvider = Just "junk"
                        }
                    @?= Right
                        ( AgentModelConfig
                            { agentProvider = AgentProviderClaudeCli
                            , agentModel = Nothing
                            }
                        )
            ]
        ]
