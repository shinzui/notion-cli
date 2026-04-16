module NotionCli.Alias.Resolve (
    resolveIdOrAlias,
    resolveIdOrAliasAmong,
    looksLikeUUID,
) where

import Data.List (intercalate)
import Data.Text qualified as Text
import NotionCli.Alias.Db (getAlias, withAliasDb)
import NotionCli.Alias.Types
import NotionCli.Prelude
import NotionCli.Url (extractIdFromUrl, looksLikeNotionUrl)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

{- | Resolve a string that is either a raw UUID, a Notion share URL, or an alias key.

When @expectedType@ is provided, the alias must point to the matching
resource type or an error is reported.
-}
resolveIdOrAlias :: FilePath -> Text -> Maybe ResourceType -> Text -> IO Text
resolveIdOrAlias dir workspace expectedType =
    resolveIdOrAliasAmong dir workspace (maybe [] pure expectedType)

{- | Like 'resolveIdOrAlias' but accepts a list of allowed resource types.

An empty list means no type restriction (any alias kind is accepted). A
non-empty list accepts any alias whose type is in the list; aliases of
any other type are rejected with an explanatory error.
-}
resolveIdOrAliasAmong :: FilePath -> Text -> [ResourceType] -> Text -> IO Text
resolveIdOrAliasAmong dir workspace allowedTypes keyOrId
    | looksLikeUUID keyOrId = pure keyOrId
    | looksLikeNotionUrl keyOrId =
        case extractIdFromUrl keyOrId of
            Just extractedId -> pure extractedId
            Nothing -> do
                hPutStrLn stderr $
                    "Error: Could not extract an ID from URL: "
                        <> Text.unpack keyOrId
                exitFailure
    | otherwise = do
        mAlias <- withAliasDb dir $ \conn -> getAlias conn workspace keyOrId
        case mAlias of
            Nothing -> do
                hPutStrLn stderr $
                    "Error: Alias '"
                        <> Text.unpack keyOrId
                        <> "' not found in workspace '"
                        <> Text.unpack workspace
                        <> "'."
                exitFailure
            Just alias -> do
                case allowedTypes of
                    [] -> pure ()
                    _ | resourceType alias `elem` allowedTypes -> pure ()
                    expected -> do
                        hPutStrLn stderr $
                            "Error: Alias '"
                                <> Text.unpack keyOrId
                                <> "' points to a "
                                <> Text.unpack (resourceTypeToText (resourceType alias))
                                <> ", but a "
                                <> intercalate " or " (map (Text.unpack . resourceTypeToText) expected)
                                <> " was expected."
                        exitFailure
                pure $ resourceId alias

{- | Heuristic: does this string look like a UUID?

Accepts both hyphenated (36 chars: 8-4-4-4-12) and plain (32 hex chars) forms.
-}
looksLikeUUID :: Text -> Bool
looksLikeUUID t =
    let len = Text.length t
        stripped = Text.filter (/= '-') t
     in (len == 36 || len == 32) && Text.all isHexChar stripped

isHexChar :: Char -> Bool
isHexChar c = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')
