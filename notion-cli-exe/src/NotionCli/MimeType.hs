module NotionCli.MimeType (inferMimeType) where

import Data.Text (Text)
import System.FilePath (takeExtension)

-- | Infer MIME content type from a file extension.
inferMimeType :: FilePath -> Text
inferMimeType path = case takeExtension path of
    ".pdf" -> "application/pdf"
    ".jpg" -> "image/jpeg"
    ".jpeg" -> "image/jpeg"
    ".png" -> "image/png"
    ".gif" -> "image/gif"
    ".webp" -> "image/webp"
    ".svg" -> "image/svg+xml"
    ".mp4" -> "video/mp4"
    ".webm" -> "video/webm"
    ".mp3" -> "audio/mpeg"
    ".wav" -> "audio/wav"
    ".ogg" -> "audio/ogg"
    ".csv" -> "text/csv"
    ".txt" -> "text/plain"
    ".html" -> "text/html"
    ".json" -> "application/json"
    ".zip" -> "application/zip"
    ".doc" -> "application/msword"
    ".docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
    ".xls" -> "application/vnd.ms-excel"
    ".xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    _ -> "application/octet-stream"
