module NotionCli.FileUpload (uploadFile, uploadFileWithProgress) where

import Data.Text (Text)
import Data.Text.IO qualified as TextIO
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID)
import Notion.V1.FileUploads (FileUploadObject (..), mkSendFileUpload, mkSinglePartUpload)

-- | Upload a local file to Notion using the three-step flow:
-- create → send → complete. Returns the upload ID.
uploadFile :: Methods -> FilePath -> Text -> Text -> IO UUID
uploadFile = uploadFileWithProgress TextIO.putStrLn

-- | Let machine-output callers control where progress is written.
uploadFileWithProgress :: (Text -> IO ()) -> Methods -> FilePath -> Text -> Text -> IO UUID
uploadFileWithProgress progress methods path fileName contentType = do
  progress $ "Uploading " <> fileName <> "..."
  FileUploadObject {id = uploadId} <- createFileUpload methods (mkSinglePartUpload (Just fileName))
  _ <- sendFileUploadContent methods uploadId (mkSendFileUpload path fileName contentType)
  FileUploadObject {id = completedId} <- completeFileUpload methods uploadId
  pure completedId
