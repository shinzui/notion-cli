{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE TypeApplications #-}

{- | SPIKE. Throwaway entry point for @ntn-spike@. See
@docs\/plans\/42-notion-client-effectful-wrapper.md@ milestone 1.
-}
module Main (main) where

import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text.IO
import Data.Vector qualified as Vector
import Effectful (runEff)
import Effectful.Error.Static (runErrorNoCallStack)
import Notion.V1.Error (NotionError)
import Notion.V1.ListOf (ListOf (..))
import Notion.V1.Search (_SearchRequest)
import Notion.V1.Search qualified as SearchReq
import Notion.V1.Users (UserObject)
import NotionCli.Client (withNotionClient)
import NotionCli.Config.Resolve (resolveConfig)
import NotionCli.Effectful.Spike (retrieveMyUser, runNotion, search)
import System.Environment qualified as Env
import System.Exit (exitFailure)

main :: IO ()
main = do
    args <- Env.getArgs
    let mWorkspace = workspaceFromArgs args
    config <- resolveConfig mWorkspace
    withNotionClient config $ \methods -> do
        result <- runEff . runErrorNoCallStack @NotionError $ runNotion methods $ do
            user <- retrieveMyUser
            firstFive <- take 5 . Vector.toList . results <$> search _SearchRequest{SearchReq.pageSize = Just 5}
            pure (user, firstFive)
        case result of
            Left err -> do
                Text.IO.putStrLn ("Spike failed with NotionError: " <> Text.pack (show err))
                exitFailure
            Right (user, firstFive) -> do
                Text.IO.putStrLn ("Authenticated as: " <> Text.pack (show (user :: UserObject)))
                Text.IO.putStrLn "First search results:"
                mapM_ (Text.IO.putStrLn . ("  " <>) . Text.pack . show) firstFive

workspaceFromArgs :: [String] -> Maybe Text
workspaceFromArgs = go
  where
    go ("--workspace" : ws : _) = Just (Text.pack ws)
    go ("-w" : ws : _) = Just (Text.pack ws)
    go (_ : rest) = go rest
    go [] = Nothing
