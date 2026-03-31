module Main (main) where

import NotionCli.Commands.DataSource.FilterTest qualified
import NotionCli.UrlTest qualified
import Test.Tasty

main :: IO ()
main = defaultMain tests

tests :: TestTree
tests =
    testGroup
        "notion-cli"
        [ NotionCli.UrlTest.tests
        , NotionCli.Commands.DataSource.FilterTest.tests
        ]
