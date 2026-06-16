module Main (main) where

import NotionCli.Commands.Agent.CompletionTest qualified
import NotionCli.Commands.Agent.ConfigTest qualified
import NotionCli.Commands.Browse.UrlTest qualified
import NotionCli.Commands.DataSource.FilterTest qualified
import NotionCli.Commands.DataSource.ParserTest qualified
import NotionCli.Commands.DataSource.SchemaParseTest qualified
import NotionCli.Commands.Group.RenderTest qualified
import NotionCli.Commands.Page.PropertyParseTest qualified
import NotionCli.Markdown.ChunkTest qualified
import NotionCli.Markdown.ToBlocksTest qualified
import NotionCli.UrlTest qualified
import Test.Tasty

main :: IO ()
main = defaultMain tests

tests :: TestTree
tests =
    testGroup
        "ntn"
        [ NotionCli.UrlTest.tests
        , NotionCli.Commands.DataSource.FilterTest.tests
        , NotionCli.Commands.DataSource.ParserTest.tests
        , NotionCli.Commands.DataSource.SchemaParseTest.tests
        , NotionCli.Commands.Page.PropertyParseTest.tests
        , NotionCli.Commands.Browse.UrlTest.tests
        , NotionCli.Commands.Group.RenderTest.tests
        , NotionCli.Markdown.ToBlocksTest.tests
        , NotionCli.Markdown.ChunkTest.tests
        , NotionCli.Commands.Agent.CompletionTest.tests
        , NotionCli.Commands.Agent.ConfigTest.tests
        ]
