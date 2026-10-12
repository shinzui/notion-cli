module NotionCli.Commands.DataSource.SchemaParse
  ( buildPropertySchema,
    applyRelationDual,
    renameSchema,
    parseSelectOption,
    parseSelectColor,
    parseSelectColorE,
    schemaOptions,
    setSchemaOptions,
    updateOptionByName,
    optionUpdateApplied,
    removeOptionByName,
  )
where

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
    "title" -> Right TitleSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "rich_text" -> Right RichTextSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "text" -> Right RichTextSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "number" -> do
      fmt <- case mNumberFmt of
        Nothing -> Right NumberPlain
        Just f -> parseNumberFormat f
      Right NumberSchema {schemaId = "", schemaName = "", schemaDescription = Nothing, numberFormat = fmt}
    "select" ->
      Right SelectSchema {schemaId = "", schemaName = "", schemaDescription = Nothing, selectOptions = parseSelectOptions mOptions}
    "multi_select" ->
      Right MultiSelectSchema {schemaId = "", schemaName = "", schemaDescription = Nothing, multiSelectOptions = parseSelectOptions mOptions}
    "date" -> Right DateSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "people" -> Right PeopleSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "files" -> Right FilesSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "checkbox" -> Right CheckboxSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "url" -> Right UrlSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "email" -> Right EmailSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "phone_number" -> Right PhoneNumberSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "phone" -> Right PhoneNumberSchema {schemaId = "", schemaName = "", schemaDescription = Nothing}
    "formula" -> case mFormula of
      Nothing -> Left "Property type 'formula' requires --formula EXPRESSION"
      Just expr -> Right FormulaSchema {schemaId = "", schemaName = "", schemaDescription = Nothing, formulaExpression = expr}
    "relation" -> case mRelatedDs of
      Nothing -> Left "Property type 'relation' requires --related-ds DATA_SOURCE_ID"
      Just dsId ->
        Right
          RelationSchema
            { schemaId = "",
              schemaName = "",
              schemaDescription = Nothing,
              relationDataSourceId = UUID dsId,
              relationDatabaseId = Nothing,
              relationType = SingleProperty
            }
    "status" ->
      Right StatusSchema {schemaId = "", schemaName = "", schemaDescription = Nothing, statusOptions = parseSelectOptions mOptions, statusGroups = Vector.empty}
    other -> Left $ "Unknown property type: " <> other <> ". Valid types: title, rich_text, number, select, multi_select, date, people, files, checkbox, url, email, phone_number, formula, relation, status"

-- | Request a named reverse relation; Notion allocates its property ID.
applyRelationDual :: Maybe Text -> PropertySchema -> Either Text PropertySchema
applyRelationDual Nothing schema = Right schema
applyRelationDual (Just name) schema
  | Text.null (Text.strip name) = Left "--dual requires a nonblank reverse property name"
  | otherwise = case schema of
      RelationSchema {} -> Right schema {relationType = DualProperty Nothing (Just name)}
      _ -> Left "--dual is only valid for --type relation"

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
    [ SelectOption {id = Nothing, name = Text.strip opt, color = Nothing, description = Nothing}
    | opt <- Text.splitOn "," raw,
      not (Text.null (Text.strip opt))
    ]

-- | Parse a single option spec, @NAME@ or @NAME:color@, into a 'SelectOption'.
--
-- Rejects names containing a comma, which Notion forbids in
-- select/multi_select/status option names (the REST API returns
-- @validation_error: Invalid select option, commas not allowed@). A trailing
-- @:token@ is treated as a color only when @token@ is a recognized color name;
-- otherwise the whole string (colons included) is the option name.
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
      | otherwise = Right SelectOption {id = Nothing, name = name, color = mCol, description = Nothing}

-- | Erroring variant of 'parseSelectColor' for the explicit @--color@/@:color@
-- flag, where an unrecognized token should be reported rather than silently
-- treated as part of an option name.
parseSelectColorE :: Text -> Either Text SelectColor
parseSelectColorE tok =
  case parseSelectColor tok of
    Just col -> Right col
    Nothing ->
      Left $
        "Unknown color: "
          <> tok
          <> ". Valid: default, gray, brown, orange, yellow, green, blue, purple, pink, red"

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
  SelectSchema {selectOptions} -> Just selectOptions
  MultiSelectSchema {multiSelectOptions} -> Just multiSelectOptions
  StatusSchema {statusOptions} -> Just statusOptions
  _ -> Nothing

-- | Replace the option vector on a select/multi_select/status schema (no-op otherwise).
setSchemaOptions :: Vector SelectOption -> PropertySchema -> PropertySchema
setSchemaOptions opts = \case
  s@SelectSchema {} -> s {selectOptions = opts}
  s@MultiSelectSchema {} -> s {multiSelectOptions = opts}
  s@StatusSchema {} -> s {statusOptions = opts}
  other -> other

-- | Apply @f@ to the option whose current name equals @target@, preserving its
-- position in the vector. The caller's @f@ is responsible for keeping the option's
-- existing @id@ so the request addresses the same option. Returns
-- 'Left' — naming the missing option and listing the available names — if no
-- option matches.
updateOptionByName ::
  Text ->
  (SelectOption -> SelectOption) ->
  Vector SelectOption ->
  Either Text (Vector SelectOption)
updateOptionByName target f opts =
  case Vector.findIndex (\SelectOption {name} -> name == target) opts of
    Nothing -> Left (optionNotFound [target] opts)
    Just i -> Right (opts Vector.// [(i, f (opts Vector.! i))])

-- | Confirm that a data-source update response contains the requested option
-- name and, when supplied, color. Prefer the stable option id when the fetched
-- schema supplied one; name matching is only a fallback for id-less fixtures.
optionUpdateApplied :: Maybe Text -> Text -> Maybe SelectColor -> Vector SelectOption -> Bool
optionUpdateApplied targetId expectedName expectedColor =
  Vector.any $ \SelectOption {id = actualId, name, color} ->
    maybe (name == expectedName) (\expectedId -> actualId == Just expectedId) targetId
      && name == expectedName
      && maybe True (\expected -> color == Just expected) expectedColor

-- | Drop every option whose name appears in @targets@. Returns 'Left' — naming
-- all requested names that are absent, plus the available names — if any requested
-- name is not present; the vector is otherwise returned with the named options
-- removed.
removeOptionByName :: [Text] -> Vector SelectOption -> Either Text (Vector SelectOption)
removeOptionByName targets opts =
  case filter (`notElem` present) targets of
    [] -> Right (Vector.filter (\SelectOption {name} -> name `notElem` targets) opts)
    missing -> Left (optionNotFound missing opts)
  where
    present = [n | SelectOption {name = n} <- Vector.toList opts]

-- | Shared "option(s) not found" message listing the missing and available names.
optionNotFound :: [Text] -> Vector SelectOption -> Text
optionNotFound missing opts =
  "option(s) not found: "
    <> Text.intercalate ", " missing
    <> ". Available: "
    <> Text.intercalate ", " [n | SelectOption {name = n} <- Vector.toList opts]

-- | Update the schemaName field of a PropertySchema (used for renaming).
renameSchema :: Text -> PropertySchema -> PropertySchema
renameSchema newName = \case
  s@TitleSchema {} -> s {schemaName = newName}
  s@RichTextSchema {} -> s {schemaName = newName}
  s@NumberSchema {} -> s {schemaName = newName}
  s@SelectSchema {} -> s {schemaName = newName}
  s@MultiSelectSchema {} -> s {schemaName = newName}
  s@DateSchema {} -> s {schemaName = newName}
  s@PeopleSchema {} -> s {schemaName = newName}
  s@FilesSchema {} -> s {schemaName = newName}
  s@CheckboxSchema {} -> s {schemaName = newName}
  s@UrlSchema {} -> s {schemaName = newName}
  s@EmailSchema {} -> s {schemaName = newName}
  s@PhoneNumberSchema {} -> s {schemaName = newName}
  s@FormulaSchema {} -> s {schemaName = newName}
  s@RelationSchema {} -> s {schemaName = newName}
  s@RollupSchema {} -> s {schemaName = newName}
  s@CreatedTimeSchema {} -> s {schemaName = newName}
  s@CreatedBySchema {} -> s {schemaName = newName}
  s@LastEditedTimeSchema {} -> s {schemaName = newName}
  s@LastEditedBySchema {} -> s {schemaName = newName}
  s@StatusSchema {} -> s {schemaName = newName}
  s@UniqueIdSchema {} -> s {schemaName = newName}
  s@PlaceSchema {} -> s {schemaName = newName}
  s@ButtonSchema {} -> s {schemaName = newName}
  s@VerificationSchema {} -> s {schemaName = newName}
  s@LocationSchema {} -> s {schemaName = newName}
  s@LastVisitedTimeSchema {} -> s {schemaName = newName}
  s@UnknownSchema {} -> s {schemaName = newName}
