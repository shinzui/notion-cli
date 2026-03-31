module NotionCli.Commands.DataSource.Filter (
    buildFilters,
) where

import Data.Functor (($>))
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Scientific (Scientific)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.Read qualified as Text.Read
import Notion.V1.Filter (
    CheckboxCondition (..),
    DateCondition (..),
    FilesCondition (..),
    Filter (..),
    MultiSelectCondition (..),
    NumberCondition (..),
    PeopleCondition (..),
    PropertyCondition (..),
    RelationCondition (..),
    SelectCondition (..),
    StatusCondition (..),
    TextCondition (..),
    UniqueIdCondition (..),
 )
import Notion.V1.Properties (PropertySchema (..))
import NotionCli.Commands.DataSource.Types (FilterExpr (..), FilterOp (..))
import Numeric.Natural (Natural)

-- | Build a list of typed Filter values from parsed FilterExpr values and a property schema.
buildFilters :: Map Text PropertySchema -> [FilterExpr] -> Either Text [Filter]
buildFilters schema = traverse (buildOneFilter schema)

buildOneFilter :: Map Text PropertySchema -> FilterExpr -> Either Text Filter
buildOneFilter schema FilterExpr{property = propName, operator = op, value = mVal} =
    case Map.lookup propName schema of
        Nothing ->
            Left $
                "Unknown property '"
                    <> propName
                    <> "'. Available properties: "
                    <> Text.intercalate ", " (Map.keys schema)
        Just propSchema ->
            PropertyFilter propName <$> buildCondition propSchema op mVal

buildCondition :: PropertySchema -> FilterOp -> Maybe Text -> Either Text PropertyCondition
buildCondition schema op mVal = case schema of
    TitleSchema{} -> TitleCondition <$> textCondition op mVal
    RichTextSchema{} -> RichTextCondition <$> textCondition op mVal
    UrlSchema{} -> UrlCondition <$> textCondition op mVal
    EmailSchema{} -> EmailCondition <$> textCondition op mVal
    PhoneNumberSchema{} -> PhoneNumberCondition <$> textCondition op mVal
    NumberSchema{} -> NumberCondition <$> numberCondition op mVal
    CheckboxSchema{} -> CheckboxCondition <$> checkboxCondition op mVal
    SelectSchema{} -> SelectCondition <$> selectCondition op mVal
    MultiSelectSchema{} -> MultiSelectCondition <$> multiSelectCondition op mVal
    StatusSchema{} -> StatusCondition <$> statusCondition op mVal
    DateSchema{} -> DateCondition <$> dateCondition op mVal
    CreatedTimeSchema{} -> CreatedTimeCondition <$> dateCondition op mVal
    LastEditedTimeSchema{} -> LastEditedTimeCondition <$> dateCondition op mVal
    PeopleSchema{} -> PeopleCondition <$> peopleCondition op mVal
    CreatedBySchema{} -> CreatedByCondition <$> peopleCondition op mVal
    LastEditedBySchema{} -> LastEditedByCondition <$> peopleCondition op mVal
    FilesSchema{} -> FilesCondition <$> filesCondition op mVal
    RelationSchema{} -> RelationCondition <$> relationCondition op mVal
    UniqueIdSchema{} -> UniqueIdCondition <$> uniqueIdCondition op mVal
    FormulaSchema{} -> Left "Formula properties cannot be filtered directly via --where; use the Notion UI or raw JSON filters"
    RollupSchema{} -> Left "Rollup properties cannot be filtered directly via --where; use the Notion UI or raw JSON filters"
    PlaceSchema{} -> Left "Place properties do not support filtering"
    ButtonSchema{} -> Left "Button properties do not support filtering"
    VerificationSchema{} -> Left "Verification properties are not supported via --where"

-- Text-based properties: title, rich_text, url, email, phone_number
textCondition :: FilterOp -> Maybe Text -> Either Text TextCondition
textCondition op mVal = case op of
    OpEq -> TextEquals <$> requireValue op mVal
    OpNeq -> TextDoesNotEqual <$> requireValue op mVal
    OpContains -> TextContains <$> requireValue op mVal
    OpNotContains -> TextDoesNotContain <$> requireValue op mVal
    OpStartsWith -> TextStartsWith <$> requireValue op mVal
    OpEndsWith -> TextEndsWith <$> requireValue op mVal
    OpEmpty -> noValue op mVal $> TextIsEmpty
    OpNotEmpty -> noValue op mVal $> TextIsNotEmpty
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for text properties"

numberCondition :: FilterOp -> Maybe Text -> Either Text NumberCondition
numberCondition op mVal = case op of
    OpEq -> NumEquals <$> requireNumber op mVal
    OpNeq -> NumDoesNotEqual <$> requireNumber op mVal
    OpGt -> NumGreaterThan <$> requireNumber op mVal
    OpGte -> NumGreaterThanOrEqualTo <$> requireNumber op mVal
    OpLt -> NumLessThan <$> requireNumber op mVal
    OpLte -> NumLessThanOrEqualTo <$> requireNumber op mVal
    OpEmpty -> noValue op mVal $> NumIsEmpty
    OpNotEmpty -> noValue op mVal $> NumIsNotEmpty
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for number properties"

checkboxCondition :: FilterOp -> Maybe Text -> Either Text CheckboxCondition
checkboxCondition op mVal = case op of
    OpEq -> CheckboxEquals <$> requireBool op mVal
    OpNeq -> CheckboxDoesNotEqual <$> requireBool op mVal
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for checkbox properties (use eq or neq with true/false)"

selectCondition :: FilterOp -> Maybe Text -> Either Text SelectCondition
selectCondition op mVal = case op of
    OpEq -> SelectEquals <$> requireValue op mVal
    OpNeq -> SelectDoesNotEqual <$> requireValue op mVal
    OpEmpty -> noValue op mVal $> SelectIsEmpty
    OpNotEmpty -> noValue op mVal $> SelectIsNotEmpty
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for select properties"

multiSelectCondition :: FilterOp -> Maybe Text -> Either Text MultiSelectCondition
multiSelectCondition op mVal = case op of
    OpContains -> MultiSelectContains <$> requireValue op mVal
    OpNotContains -> MultiSelectDoesNotContain <$> requireValue op mVal
    OpEmpty -> noValue op mVal $> MultiSelectIsEmpty
    OpNotEmpty -> noValue op mVal $> MultiSelectIsNotEmpty
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for multi_select properties (use contains, not_contains, empty, or not_empty)"

statusCondition :: FilterOp -> Maybe Text -> Either Text StatusCondition
statusCondition op mVal = case op of
    OpEq -> StatusEquals <$> requireValue op mVal
    OpNeq -> StatusDoesNotEqual <$> requireValue op mVal
    OpEmpty -> noValue op mVal $> StatusIsEmpty
    OpNotEmpty -> noValue op mVal $> StatusIsNotEmpty
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for status properties"

dateCondition :: FilterOp -> Maybe Text -> Either Text DateCondition
dateCondition op mVal = case op of
    OpEq -> DateEquals <$> requireValue op mVal
    OpBefore -> DateBefore <$> requireValue op mVal
    OpAfter -> DateAfter <$> requireValue op mVal
    OpOnOrBefore -> DateOnOrBefore <$> requireValue op mVal
    OpOnOrAfter -> DateOnOrAfter <$> requireValue op mVal
    OpEmpty -> noValue op mVal $> DateIsEmpty
    OpNotEmpty -> noValue op mVal $> DateIsNotEmpty
    OpPastWeek -> noValue op mVal $> DatePastWeek
    OpPastMonth -> noValue op mVal $> DatePastMonth
    OpPastYear -> noValue op mVal $> DatePastYear
    OpThisWeek -> noValue op mVal $> DateThisWeek
    OpNextWeek -> noValue op mVal $> DateNextWeek
    OpNextMonth -> noValue op mVal $> DateNextMonth
    OpNextYear -> noValue op mVal $> DateNextYear
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for date properties"

peopleCondition :: FilterOp -> Maybe Text -> Either Text PeopleCondition
peopleCondition op mVal = case op of
    OpContains -> PeopleContains <$> requireValue op mVal
    OpNotContains -> PeopleDoesNotContain <$> requireValue op mVal
    OpEmpty -> noValue op mVal $> PeopleIsEmpty
    OpNotEmpty -> noValue op mVal $> PeopleIsNotEmpty
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for people properties (use contains, not_contains, empty, or not_empty)"

filesCondition :: FilterOp -> Maybe Text -> Either Text FilesCondition
filesCondition op mVal = case op of
    OpEmpty -> noValue op mVal $> FilesIsEmpty
    OpNotEmpty -> noValue op mVal $> FilesIsNotEmpty
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for files properties (use empty or not_empty)"

relationCondition :: FilterOp -> Maybe Text -> Either Text RelationCondition
relationCondition op mVal = case op of
    OpContains -> RelationContains <$> requireValue op mVal
    OpNotContains -> RelationDoesNotContain <$> requireValue op mVal
    OpEmpty -> noValue op mVal $> RelationIsEmpty
    OpNotEmpty -> noValue op mVal $> RelationIsNotEmpty
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for relation properties (use contains, not_contains, empty, or not_empty)"

uniqueIdCondition :: FilterOp -> Maybe Text -> Either Text UniqueIdCondition
uniqueIdCondition op mVal = case op of
    OpEq -> UniqueIdEquals <$> requireNatural op mVal
    OpNeq -> UniqueIdDoesNotEqual <$> requireNatural op mVal
    OpGt -> UniqueIdGreaterThan <$> requireNatural op mVal
    OpGte -> UniqueIdGreaterThanOrEqualTo <$> requireNatural op mVal
    OpLt -> UniqueIdLessThan <$> requireNatural op mVal
    OpLte -> UniqueIdLessThanOrEqualTo <$> requireNatural op mVal
    _ -> Left $ "Operator '" <> opName op <> "' is not valid for unique_id properties"

-- Helpers

requireValue :: FilterOp -> Maybe Text -> Either Text Text
requireValue op = \case
    Just v -> Right v
    Nothing -> Left $ "Operator '" <> opName op <> "' requires a value"

requireNumber :: FilterOp -> Maybe Text -> Either Text Scientific
requireNumber op mVal = do
    v <- requireValue op mVal
    case Text.Read.rational v of
        Right (n, rest) | Text.null rest -> Right n
        _ -> Left $ "Expected a number for operator '" <> opName op <> "', got '" <> v <> "'"

requireBool :: FilterOp -> Maybe Text -> Either Text Bool
requireBool op mVal = do
    v <- requireValue op mVal
    case Text.toLower v of
        "true" -> Right True
        "false" -> Right False
        _ -> Left $ "Expected 'true' or 'false' for operator '" <> opName op <> "', got '" <> v <> "'"

requireNatural :: FilterOp -> Maybe Text -> Either Text Natural
requireNatural op mVal = do
    v <- requireValue op mVal
    case Text.Read.decimal v of
        Right (n, rest) | Text.null rest -> Right n
        _ -> Left $ "Expected a non-negative integer for operator '" <> opName op <> "', got '" <> v <> "'"

noValue :: FilterOp -> Maybe Text -> Either Text ()
noValue op = \case
    Nothing -> Right ()
    Just _ -> Left $ "Operator '" <> opName op <> "' does not take a value"

opName :: FilterOp -> Text
opName = \case
    OpEq -> "eq"
    OpNeq -> "neq"
    OpContains -> "contains"
    OpNotContains -> "not_contains"
    OpGt -> "gt"
    OpGte -> "gte"
    OpLt -> "lt"
    OpLte -> "lte"
    OpStartsWith -> "starts_with"
    OpEndsWith -> "ends_with"
    OpEmpty -> "empty"
    OpNotEmpty -> "not_empty"
    OpBefore -> "before"
    OpAfter -> "after"
    OpOnOrBefore -> "on_or_before"
    OpOnOrAfter -> "on_or_after"
    OpPastWeek -> "past_week"
    OpPastMonth -> "past_month"
    OpPastYear -> "past_year"
    OpThisWeek -> "this_week"
    OpNextWeek -> "next_week"
    OpNextMonth -> "next_month"
    OpNextYear -> "next_year"
