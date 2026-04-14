module NotionCli.Pretty (
    bold,
    dim,
    sectionHeader,
    putDim,
) where

import Data.Text (Text)
import Data.Text.IO qualified as Text

bold :: Text -> Text
bold t = "\ESC[1m" <> t <> "\ESC[0m"

dim :: Text -> Text
dim t = "\ESC[2m" <> t <> "\ESC[0m"

sectionHeader :: Text -> IO ()
sectionHeader t = Text.putStrLn $ "\ESC[1;4m" <> t <> "\ESC[0m"

putDim :: Text -> IO ()
putDim t = Text.putStrLn $ dim t
