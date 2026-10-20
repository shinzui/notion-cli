module NotionCli.UserNameResolver (newUserNameResolver) where

import Control.Exception (catch, throwIO)
import Control.Monad (unless)
import Data.IORef (newIORef, readIORef, writeIORef)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Notion.V1.Error (APIErrorCode (..), NotionError (..))

-- | Lazily load an empty workspace cache once per invocation. Only directory
-- capability denial is recoverable; authentication and transport errors propagate.
newUserNameResolver ::
  (Text -> IO (Maybe Text)) ->
  IO Bool ->
  IO directory ->
  (directory -> IO ()) ->
  IO (Text -> IO Text)
newUserNameResolver lookupName isPopulated load save = do
  checkedRef <- newIORef False
  pure $ \userId -> do
    checked <- readIORef checkedRef
    unless checked $ do
      populated <- isPopulated
      unless populated $ do
        directory <-
          (Just <$> load) `catch` \err@NotionError {code} ->
            if code == RestrictedResource then pure Nothing else throwIO err
        -- Never replace persisted names with an empty directory on denial.
        mapM_ save directory
      writeIORef checkedRef True
    fromMaybe userId <$> lookupName userId
