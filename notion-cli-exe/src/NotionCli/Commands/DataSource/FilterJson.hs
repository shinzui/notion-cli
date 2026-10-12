module NotionCli.Commands.DataSource.FilterJson
  ( decodeFilterJson,
    loadFilterJson,
    validateFilterJsonOptions,
  )
where

import Control.Exception (IOException, try)
import Control.Monad (unless, when)
import Data.Aeson (Result (..), Value (..), eitherDecodeStrict', fromJSON, toJSON)
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString (ByteString)
import Data.ByteString qualified as ByteString
import Data.Foldable (for_)
import Data.Map.Strict qualified as Map
import Data.Maybe (isJust)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.Encoding (decodeUtf8')
import Data.Vector qualified as Vector
import Notion.V1.Filter (Filter (..), PropertyCondition (..), RollupCondition (..))
import NotionCli.Commands.DataSource.Types (DSQueryOpts (..))

-- | Decode the filter itself, refusing shapes the permissive client decoder
-- would preserve as unknown or silently simplify. Equality with its re-encoding
-- also checks every modeled condition without duplicating the client's grammar.
decodeFilterJson :: ByteString -> Either Text Filter
decodeFilterJson bytes = do
  _ <- either (const (Left "$: expected UTF-8 JSON")) Right (decodeUtf8' bytes)
  raw <- either (Left . ("$: invalid JSON: " <>) . Text.pack) Right (eitherDecodeStrict' bytes)
  f <- case fromJSON raw of
    Error err -> Left ("$: invalid filter: " <> Text.pack err)
    Success decoded -> Right decoded
  validateFilter "$" 0 f
  case changedPath "$" raw (toJSON f) of
    Just path -> Left (path <> ": unsupported or malformed filter field (would change when encoded)")
    Nothing -> Right f

validateFilter :: Text -> Int -> Filter -> Either Text ()
validateFilter path depth = \case
  And fs -> group "and" fs
  Or fs -> group "or" fs
  PropertyFilter name condition -> do
    when (Text.null (Text.strip name)) (Left (path <> ".property: expected a nonblank property name or ID"))
    validateCondition path condition
  TimestampFilter _ _ -> Right ()
  UnknownFilter _ -> Left (path <> ": unsupported or malformed filter; expected a property, timestamp, and, or or filter object")
  where
    group key fs = do
      let groupPath = path <> "." <> key
      when (depth >= 2) (Left (groupPath <> ": at most two compound levels are supported"))
      when (null fs) (Left (groupPath <> ": filter group must not be empty"))
      for_ (zip [0 :: Int ..] fs) $ \(i, f) ->
        validateFilter (groupPath <> "[" <> Text.pack (show i) <> "]") (depth + 1) f

validateCondition :: Text -> PropertyCondition -> Either Text ()
validateCondition path = \case
  UnknownCondition key _ -> Left (path <> "." <> key <> ": unsupported or malformed condition")
  RollupCondition (RollupAny c) -> validateCondition (path <> ".rollup.any") c
  RollupCondition (RollupEvery c) -> validateCondition (path <> ".rollup.every") c
  RollupCondition (RollupNone c) -> validateCondition (path <> ".rollup.none") c
  _ -> Right ()

changedPath :: Text -> Value -> Value -> Maybe Text
changedPath _ raw encoded
  | raw == encoded = Nothing
changedPath path (Object raw) (Object encoded) =
  case [path <> "." <> Key.toText k | k <- KeyMap.keys raw <> KeyMap.keys encoded, KeyMap.member k raw /= KeyMap.member k encoded] of
    p : _ -> Just p
    [] -> firstChange [changedPath (path <> "." <> Key.toText k) v e | (k, v) <- KeyMap.toList raw, Just e <- [KeyMap.lookup k encoded]]
changedPath path (Array raw) (Array encoded)
  | Vector.length raw == Vector.length encoded =
      firstChange [changedPath (path <> "[" <> Text.pack (show i) <> "]") r e | (i, (r, e)) <- zip [0 :: Int ..] (Vector.toList (Vector.zip raw encoded))]
changedPath path _ _ = Just path

firstChange :: [Maybe Text] -> Maybe Text
firstChange [] = Nothing
firstChange (Just p : _) = Just p
firstChange (Nothing : rest) = firstChange rest

-- | '-' reads the same strict bytes from stdin. File/read errors stay local.
loadFilterJson :: FilePath -> IO (Either Text Filter)
loadFilterJson path = do
  result <- try @IOException $ if path == "-" then ByteString.getContents else ByteString.readFile path
  pure $ case result of
    Left err -> Left ("Cannot read --filter-json " <> Text.pack path <> ": " <> Text.pack (show err))
    Right bytes -> decodeFilterJson bytes

validateFilterJsonOptions :: DSQueryOpts -> Either Text ()
validateFilterJsonOptions DSQueryOpts {filterJsonPath, filterStatus, filterSelect, whereExprs, filterLogic} =
  unless
    (not (isJust filterJsonPath) || (not (isJust filterStatus) && Map.null filterSelect && null whereExprs && not (isJust filterLogic)))
    (Left "--filter-json cannot be combined with --where, --filter, --filter-status, or an explicit --filter-logic")
