module NotionCli.Commands.Page.PeopleResolve
  ( resolvePeopleEntries,
    newPeopleResolver,
    newMethodsPeopleResolver,
  )
where

import Control.Exception (catch, throwIO)
import Data.Char (isSpace)
import Data.IORef (newIORef, readIORef, writeIORef)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.Error (APIErrorCode (..), NotionError (..))
import Notion.V1.Users (PersonUser (..), UserObject (..), UserType (..))
import NotionCli.Pagination (fetchAll)
import NotionCli.Url (normalizeUUID)

data Entry = ById UUID | ByEmail Text

classifyEntries :: Text -> Either Text [Entry]
classifyEntries raw
  | Text.null (Text.strip raw) = Right []
  | otherwise = traverse classify (map Text.strip (Text.splitOn "," raw))
  where
    classify entry
      | Text.null entry = Left ("Empty people entry in nonempty list '" <> raw <> "'.")
      | Right normalized <- normalizeUUID entry = Right (ById (UUID normalized))
      | [local, domain] <- Text.splitOn "@" entry,
        not (Text.null local),
        not (Text.null domain),
        not (Text.any isSpace entry) =
          Right (ByEmail entry)
      | otherwise = Left ("Invalid people entry '" <> entry <> "'. Expected a user UUID or email.")

resolveEntries :: Vector UserObject -> [Entry] -> Either Text [UUID]
resolveEntries users = traverse resolve
  where
    resolve (ById uuid) = Right uuid
    resolve (ByEmail entry) =
      case [ userId
           | UserObject {id = userId, type_ = Person, person = Just (PersonUser (Just email))} <- Vector.toList users,
             Text.toCaseFold email == Text.toCaseFold entry
           ] of
        [uuid] -> Right uuid
        [] -> Left ("No visible workspace person matches email '" <> entry <> "'. Use a user UUID from 'ntn user list'.")
        _ -> Left ("Ambiguous workspace email '" <> entry <> "': more than one person matches. Use a user UUID.")

resolvePeopleEntries :: Vector UserObject -> Text -> Either Text [UUID]
resolvePeopleEntries users raw = classifyEntries raw >>= resolveEntries users

newPeopleResolver :: IO (Vector UserObject) -> IO (Text -> IO (Either Text [UUID]))
newPeopleResolver load = do
  directory <- newIORef Nothing
  pure $ \raw -> case classifyEntries raw of
    Left err -> pure (Left err)
    Right entries -> do
      users <-
        if any needsDirectory entries
          then do
            cached <- readIORef directory
            case cached of
              Just users -> pure users
              Nothing -> do
                users <-
                  (Right <$> load) `catch` \err@NotionError {code} ->
                    if code == RestrictedResource then pure (Left ()) else throwIO err
                writeIORef directory (Just users)
                pure users
          else pure (Right Vector.empty)
      pure $ case users of
        Right visible -> resolveEntries visible entries
        Left () -> Left ("Cannot resolve people input '" <> raw <> "': this credential cannot access the users directory. Use a known user UUID instead.")
  where
    needsDirectory (ByEmail _) = True
    needsDirectory (ById _) = False

newMethodsPeopleResolver :: Methods -> IO (Text -> IO (Either Text [UUID]))
newMethodsPeopleResolver methods = newPeopleResolver (fetchAll (listUsers methods (Just 100)))
