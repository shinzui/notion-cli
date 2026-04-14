module NotionCli.CommandAlias (
    expandAlias,
    builtinCommands,
) where

import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import NotionCli.Prelude

-- | Commands that cannot be shadowed by command aliases.
builtinCommands :: [Text]
builtinCommands = ["page", "comment", "config", "help", "alias", "agent"]

{- | Expand command aliases in the argument list before parsing.

Only the first argument is checked. If it matches a built-in command,
args pass through unchanged. If it matches an alias, the expansion
replaces the first argument and remaining args are appended.
No recursive expansion occurs.
-}
expandAlias :: Map Text Text -> [String] -> [String]
expandAlias aliases args = case args of
    [] -> []
    (first : rest) ->
        let firstText = Text.pack first
         in if firstText `elem` builtinCommands
                then args
                else case Map.lookup firstText aliases of
                    Nothing -> args
                    Just expansion ->
                        map Text.unpack (Text.words expansion) <> rest
