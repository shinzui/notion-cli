module NotionCli.Commands.DataSource.SchemaParse (
    buildPropertySchema,
    renameSchema,
    parseSelectOption,
    parseSelectColor,
    schemaOptions,
    setSchemaOptions,
) where

import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.Properties (NumberFormat (..), PropertySchema (..), RelationType (..), SelectColor (..), SelectOption (..))

-- | Build a PropertySchema from CLI arguments.
buildPropertySchema ::
    Text ->
    Maybe Text ->
    Maybe Text ->
    Maybe Text ->
    Maybe Text ->
    Either Text PropertySchema
buildPropertySchema typeName mOptions mNumberFmt mFormula mRelatedDs =
    case Text.toLower typeName of
        "title" -> Right TitleSchema{schemaId = "", schemaName = ""}
        "rich_text" -> Right RichTextSchema{schemaId = "", schemaName = ""}
        "text" -> Right RichTextSchema{schemaId = "", schemaName = ""}
        "number" -> do
            fmt <- case mNumberFmt of
                Nothing -> Right NumberPlain
                Just f -> parseNumberFormat f
            Right NumberSchema{schemaId = "", schemaName = "", numberFormat = fmt}
        "select" ->
            Right SelectSchema{schemaId = "", schemaName = "", selectOptions = parseSelectOptions mOptions}
        "multi_select" ->
            Right MultiSelectSchema{schemaId = "", schemaName = "", multiSelectOptions = parseSelectOptions mOptions}
        "date" -> Right DateSchema{schemaId = "", schemaName = ""}
        "people" -> Right PeopleSchema{schemaId = "", schemaName = ""}
        "files" -> Right FilesSchema{schemaId = "", schemaName = ""}
        "checkbox" -> Right CheckboxSchema{schemaId = "", schemaName = ""}
        "url" -> Right UrlSchema{schemaId = "", schemaName = ""}
        "email" -> Right EmailSchema{schemaId = "", schemaName = ""}
        "phone_number" -> Right PhoneNumberSchema{schemaId = "", schemaName = ""}
        "phone" -> Right PhoneNumberSchema{schemaId = "", schemaName = ""}
        "formula" -> case mFormula of
            Nothing -> Left "Property type 'formula' requires --formula EXPRESSION"
            Just expr -> Right FormulaSchema{schemaId = "", schemaName = "", formulaExpression = expr}
        "relation" -> case mRelatedDs of
            Nothing -> Left "Property type 'relation' requires --related-ds DATA_SOURCE_ID"
            Just dsId ->
                Right
                    RelationSchema
                        { schemaId = ""
                        , schemaName = ""
                        , relationDataSourceId = UUID dsId
                        , relationType = SingleProperty
                        }
        "status" ->
            Right StatusSchema{schemaId = "", schemaName = "", statusOptions = parseSelectOptions mOptions, statusGroups = Vector.empty}
        other -> Left $ "Unknown property type: " <> other <> ". Valid types: title, rich_text, number, select, multi_select, date, people, files, checkbox, url, email, phone_number, formula, relation, status"

parseNumberFormat :: Text -> Either Text NumberFormat
parseNumberFormat = \case
    "number" -> Right NumberPlain
    "number_with_commas" -> Right NumberWithCommas
    "percent" -> Right Percent
    "dollar" -> Right Dollar
    "canadian_dollar" -> Right CanadianDollar
    "euro" -> Right Euro
    "pound" -> Right Pound
    "yen" -> Right Yen
    "ruble" -> Right Ruble
    "rupee" -> Right Rupee
    "won" -> Right Won
    "yuan" -> Right Yuan
    "real" -> Right Real
    "lira" -> Right Lira
    "rupiah" -> Right Rupiah
    "franc" -> Right Franc
    "hong_kong_dollar" -> Right HongKongDollar
    "new_zealand_dollar" -> Right NewZealandDollar
    "krona" -> Right Krona
    "norwegian_krone" -> Right NorwegianKrone
    "mexican_peso" -> Right MexicanPeso
    "rand" -> Right Rand
    "new_taiwan_dollar" -> Right NewTaiwanDollar
    "danish_krone" -> Right DanishKrone
    "zloty" -> Right Zloty
    "baht" -> Right Baht
    "forint" -> Right Forint
    "koruna" -> Right Koruna
    "shekel" -> Right Shekel
    "chilean_peso" -> Right ChileanPeso
    "philippine_peso" -> Right PhilippinePeso
    "dirham" -> Right Dirham
    "colombian_peso" -> Right ColombianPeso
    "riyal" -> Right Riyal
    "ringgit" -> Right Ringgit
    "leu" -> Right Leu
    "argentine_peso" -> Right ArgentinePeso
    "uruguayan_peso" -> Right UruguayanPeso
    "singapore_dollar" -> Right SingaporeDollar
    other -> Left $ "Unknown number format: " <> other <> ". Common formats: number, percent, dollar, euro, pound, yen"

parseSelectOptions :: Maybe Text -> Vector SelectOption
parseSelectOptions Nothing = Vector.empty
parseSelectOptions (Just raw) =
    Vector.fromList
        [ SelectOption{id = Nothing, name = Text.strip opt, color = Nothing}
        | opt <- Text.splitOn "," raw
        , not (Text.null (Text.strip opt))
        ]

{- | Parse a single option spec, @NAME@ or @NAME:color@, into a 'SelectOption'.

Rejects names containing a comma, which Notion forbids in
select/multi_select/status option names (the REST API returns
@validation_error: Invalid select option, commas not allowed@). A trailing
@:token@ is treated as a color only when @token@ is a recognized color name;
otherwise the whole string (colons included) is the option name.
-}
parseSelectOption :: Text -> Either Text SelectOption
parseSelectOption raw =
    case breakOnLastColon raw of
        Just (namePart, colorTok)
            | Just col <- parseSelectColor colorTok -> mkOption (Text.strip namePart) (Just col)
        _ -> mkOption (Text.strip raw) Nothing
  where
    mkOption name mCol
        | Text.null name = Left "select option name cannot be empty"
        | Text.isInfixOf "," name =
            Left $ "select option names cannot contain commas (Notion restriction): " <> name
        | otherwise = Right SelectOption{id = Nothing, name = name, color = mCol}

-- | Parse a select-option color token. Returns 'Nothing' for unknown tokens.
parseSelectColor :: Text -> Maybe SelectColor
parseSelectColor = \case
    "default" -> Just DefaultColor
    "gray" -> Just Gray
    "grey" -> Just Gray
    "brown" -> Just Brown
    "orange" -> Just Orange
    "yellow" -> Just Yellow
    "green" -> Just Green
    "blue" -> Just Blue
    "purple" -> Just Purple
    "pink" -> Just Pink
    "red" -> Just Red
    _ -> Nothing

-- | Split on the last colon, if any.
breakOnLastColon :: Text -> Maybe (Text, Text)
breakOnLastColon t =
    case Text.breakOnEnd ":" t of
        ("", _) -> Nothing
        (before, after) -> Just (Text.dropEnd 1 before, after)

-- | The option vector of a select/multi_select/status schema, if applicable.
schemaOptions :: PropertySchema -> Maybe (Vector SelectOption)
schemaOptions = \case
    SelectSchema{selectOptions} -> Just selectOptions
    MultiSelectSchema{multiSelectOptions} -> Just multiSelectOptions
    StatusSchema{statusOptions} -> Just statusOptions
    _ -> Nothing

-- | Replace the option vector on a select/multi_select/status schema (no-op otherwise).
setSchemaOptions :: Vector SelectOption -> PropertySchema -> PropertySchema
setSchemaOptions opts = \case
    s@SelectSchema{} -> s{selectOptions = opts}
    s@MultiSelectSchema{} -> s{multiSelectOptions = opts}
    s@StatusSchema{} -> s{statusOptions = opts}
    other -> other

-- | Update the schemaName field of a PropertySchema (used for renaming).
renameSchema :: Text -> PropertySchema -> PropertySchema
renameSchema newName = \case
    s@TitleSchema{} -> s{schemaName = newName}
    s@RichTextSchema{} -> s{schemaName = newName}
    s@NumberSchema{} -> s{schemaName = newName}
    s@SelectSchema{} -> s{schemaName = newName}
    s@MultiSelectSchema{} -> s{schemaName = newName}
    s@DateSchema{} -> s{schemaName = newName}
    s@PeopleSchema{} -> s{schemaName = newName}
    s@FilesSchema{} -> s{schemaName = newName}
    s@CheckboxSchema{} -> s{schemaName = newName}
    s@UrlSchema{} -> s{schemaName = newName}
    s@EmailSchema{} -> s{schemaName = newName}
    s@PhoneNumberSchema{} -> s{schemaName = newName}
    s@FormulaSchema{} -> s{schemaName = newName}
    s@RelationSchema{} -> s{schemaName = newName}
    s@RollupSchema{} -> s{schemaName = newName}
    s@CreatedTimeSchema{} -> s{schemaName = newName}
    s@CreatedBySchema{} -> s{schemaName = newName}
    s@LastEditedTimeSchema{} -> s{schemaName = newName}
    s@LastEditedBySchema{} -> s{schemaName = newName}
    s@StatusSchema{} -> s{schemaName = newName}
    s@UniqueIdSchema{} -> s{schemaName = newName}
    s@PlaceSchema{} -> s{schemaName = newName}
    s@ButtonSchema{} -> s{schemaName = newName}
    s@VerificationSchema{} -> s{schemaName = newName}
