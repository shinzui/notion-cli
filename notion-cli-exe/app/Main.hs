module Main (main) where

import NotionCli.Cli (runCli)
import NotionCli.Error (withNotionErrorBoundary)

main :: IO ()
main = withNotionErrorBoundary runCli
