module NotionCli.Commands.Alias.Types (
    AliasCommand (..),
    AliasSetOpts (..),
    AliasGetOpts (..),
    AliasRemoveOpts (..),
    AliasRenameOpts (..),
    AliasExportOpts (..),
    AliasImportOpts (..),
    AliasEntry (..),
    ExportFormat (..),
    ResourceRef (..),
    ResourceSource (..),
) where

import Data.Aeson ((.!=), (.:), (.:?), (.=))
import Data.Aeson qualified as Aeson
import NotionCli.Prelude

data AliasCommand
    = AliasSet !AliasSetOpts
    | AliasGet !AliasGetOpts
    | AliasList
    | AliasRemove !AliasRemoveOpts
    | AliasRename !AliasRenameOpts
    | AliasExport !AliasExportOpts
    | AliasImport !AliasImportOpts
    | AliasStatus
    deriving stock (Show)

data AliasSetOpts = AliasSetOpts
    { key :: !(Maybe Text)
    , resourceSource :: !ResourceSource
    , description :: !(Maybe Text)
    , skipValidation :: !Bool
    }
    deriving stock (Show, Generic)

data ResourceSource
    = DirectSource !ResourceRef
    | SearchSource !Text !(Maybe Int)
    deriving stock (Show)

data ResourceRef
    = PageRef !Text
    | DbRef !Text
    | DsRef !Text
    deriving stock (Show)

data AliasGetOpts = AliasGetOpts
    { key :: !(Maybe Text)
    }
    deriving stock (Show, Generic)

data AliasRemoveOpts = AliasRemoveOpts
    { key :: !(Maybe Text)
    }
    deriving stock (Show, Generic)

data AliasRenameOpts = AliasRenameOpts
    { oldKey :: !Text
    , newKey :: !Text
    }
    deriving stock (Show, Generic)

data ExportFormat = JsonFormat | TsvFormat
    deriving stock (Show)

data AliasExportOpts = AliasExportOpts
    { exportFormat :: !ExportFormat
    }
    deriving stock (Show)

data AliasImportOpts = AliasImportOpts
    { importFile :: !FilePath
    , dryRun :: !Bool
    , overwrite :: !Bool
    }
    deriving stock (Show, Generic)

data AliasEntry = AliasEntry
    { entryKey :: !Text
    , entryType :: !Text
    , entryId :: !Text
    , entryDescription :: !(Maybe Text)
    }
    deriving stock (Show, Generic)

instance ToJSON AliasEntry where
    toJSON AliasEntry{entryKey, entryType, entryId, entryDescription} =
        Aeson.object
            [ "key" .= entryKey
            , "type" .= entryType
            , "id" .= entryId
            , "description" .= entryDescription
            ]

instance FromJSON AliasEntry where
    parseJSON = Aeson.withObject "AliasEntry" $ \o ->
        AliasEntry
            <$> o .: "key"
            <*> o .: "type"
            <*> o .: "id"
            <*> o .:? "description" .!= Nothing
