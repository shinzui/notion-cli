module NotionCli.Commands.Page.PropertyParse (
    parsePropertyValue,
    plainTextRichText,
) where

import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.Properties (PropertySchema (..), SelectOption (..))
import Notion.V1.PropertyValue (
    PropertyValue,
    checkboxValue,
    dateValue,
    emailValue,
    filesValue,
    multiSelectValue,
    numberValue,
    peopleValue,
    phoneNumberValue,
    relationValue,
    richTextValue,
    selectValue,
    statusValue,
    titleValue,
    urlValue,
 )
import Notion.V1.RichText (RichText (..), RichTextContent (..), TextContent (..), defaultAnnotations)
import Text.Read (readMaybe)

{- | Parse a raw text value into a PropertyValue based on the property's schema.

When @createMissing@ is 'True', unknown @select@/@multi_select@/@status@
values are accepted as-is rather than rejected: Notion auto-creates the
matching option when the page is written. With 'False' (the default), an
unknown value is rejected with the valid-options list.
-}
parsePropertyValue :: Bool -> PropertySchema -> Text -> Either Text PropertyValue
parsePropertyValue createMissing schema rawValue = case schema of
    TitleSchema{} ->
        Right $ titleValue (Vector.singleton (plainTextRichText rawValue))
    RichTextSchema{} ->
        Right $ richTextValue (Vector.singleton (plainTextRichText rawValue))
    NumberSchema{} ->
        case readMaybe (Text.unpack rawValue) of
            Just n -> Right $ numberValue n
            Nothing -> Left $ "Invalid number: " <> rawValue
    SelectSchema{selectOptions} ->
        let validNames = Vector.toList (fmap (\SelectOption{name = n} -> n) selectOptions)
         in if createMissing || rawValue `elem` validNames
                then Right $ selectValue rawValue
                else Left $ "Invalid select value: " <> rawValue <> ". Valid options: " <> Text.intercalate ", " validNames
    MultiSelectSchema{multiSelectOptions} ->
        let names = map Text.strip (Text.splitOn "," rawValue)
            validNames = Vector.toList (fmap (\SelectOption{name = n} -> n) multiSelectOptions)
            invalid = filter (`notElem` validNames) names
         in if createMissing || null invalid
                then Right $ multiSelectValue names
                else Left $ "Invalid multi-select values: " <> Text.intercalate ", " invalid <> ". Valid options: " <> Text.intercalate ", " validNames
    StatusSchema{statusOptions} ->
        let validNames = Vector.toList (fmap (\SelectOption{name = n} -> n) statusOptions)
         in if createMissing || rawValue `elem` validNames
                then Right $ statusValue rawValue
                else Left $ "Invalid status value: " <> rawValue <> ". Valid options: " <> Text.intercalate ", " validNames
    CheckboxSchema{} ->
        case Text.toLower rawValue of
            "true" -> Right $ checkboxValue True
            "yes" -> Right $ checkboxValue True
            "1" -> Right $ checkboxValue True
            "false" -> Right $ checkboxValue False
            "no" -> Right $ checkboxValue False
            "0" -> Right $ checkboxValue False
            _ -> Left $ "Invalid checkbox value: " <> rawValue <> ". Use true/false, yes/no, or 1/0"
    UrlSchema{} ->
        Right $ urlValue rawValue
    EmailSchema{} ->
        Right $ emailValue rawValue
    PhoneNumberSchema{} ->
        Right $ phoneNumberValue rawValue
    DateSchema{} ->
        Right $ dateValue rawValue Nothing
    RelationSchema{} ->
        let ids = map (UUID . Text.strip) (Text.splitOn "," rawValue)
         in Right $ relationValue ids
    PeopleSchema{} ->
        let ids = map (UUID . Text.strip) (Text.splitOn "," rawValue)
         in Right $ peopleValue ids
    FilesSchema{} ->
        if Text.null rawValue
            then Right $ filesValue []
            else
                let urls = map Text.strip (Text.splitOn "," rawValue)
                    invalid = filter (\u -> not (Text.isPrefixOf "http://" u || Text.isPrefixOf "https://" u)) urls
                 in if null invalid
                        then Right $ filesValue urls
                        else Left $ "Invalid URL(s): " <> Text.intercalate ", " invalid <> ". File URLs must start with http:// or https://"
    FormulaSchema{} ->
        Left "Property type 'formula' is read-only"
    RollupSchema{} ->
        Left "Property type 'rollup' is read-only"
    CreatedTimeSchema{} ->
        Left "Property type 'created_time' is read-only"
    CreatedBySchema{} ->
        Left "Property type 'created_by' is read-only"
    LastEditedTimeSchema{} ->
        Left "Property type 'last_edited_time' is read-only"
    LastEditedBySchema{} ->
        Left "Property type 'last_edited_by' is read-only"
    UniqueIdSchema{} ->
        Left "Property type 'unique_id' is read-only"
    PlaceSchema{} ->
        Left "Property type 'place' cannot be set from the CLI"
    ButtonSchema{} ->
        Left "Property type 'button' cannot be set from the CLI"
    VerificationSchema{} ->
        Left "Property type 'verification' is read-only"

-- | Build a RichText value from plain text.
plainTextRichText :: Text -> RichText
plainTextRichText t =
    RichText
        { plainText = t
        , href = Nothing
        , annotations = defaultAnnotations
        , type_ = "text"
        , content = TextContentWrapper TextContent{content = t, link = Nothing}
        }
