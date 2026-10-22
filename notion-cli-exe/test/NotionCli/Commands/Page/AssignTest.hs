module NotionCli.Commands.Page.AssignTest (tests) where

import Data.Functor.Identity (Identity (..))
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.PropertyValue (PropertyValue (..), RelationRef (..), relationValue)
import NotionCli.Commands.Page.Assign (applyRelationOp, foldAssignments)
import NotionCli.Commands.Page.Types (AssignOp (..))
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
  testGroup
    "NotionCli.Commands.Page.Assign"
    [ applyRelationOpTests,
      foldAssignmentsTests
    ]

a, b, x :: UUID
a = UUID "a"
b = UUID "b"
x = UUID "x"

applyRelationOpTests :: TestTree
applyRelationOpTests =
  testGroup
    "applyRelationOp"
    [ testCase "+= appends the IDs not already present, in the order given" $
        applyRelationOp OpAppend [x] [a, x, b] @?= [x, a, b],
      testCase "-= removes every ID named" $
        applyRelationOp OpRemove [x, a, b] [a, x] @?= [b],
      testCase "= replaces the list" $
        applyRelationOp OpReplace [x] [a] @?= [a]
    ]

-- | Applies relation operators the way the handler does, without IO.
apply :: Map Text PropertyValue -> (Text, AssignOp, Text) -> Identity (Text, PropertyValue)
apply current (name, op, raw) =
  let existing = maybe [] relationIds (Map.lookup name current)
      given = map (UUID . Text.strip) (filter (not . Text.null) (Text.splitOn "," raw))
   in pure (name, relationValue (applyRelationOp op existing given))

relationIds :: PropertyValue -> [UUID]
relationIds = \case
  RelationValue _ refs _ -> Vector.toList (fmap (\RelationRef {id = rid} -> rid) refs)
  _ -> []

fold :: Map Text PropertyValue -> [(Text, AssignOp, Text)] -> [(Text, [UUID])]
fold current assignments = map (fmap relationIds) (runIdentity (foldAssignments apply current assignments))

pageWith :: [(Text, [UUID])] -> Map Text PropertyValue
pageWith = Map.fromList . map (fmap relationValue)

foldAssignmentsTests :: TestTree
foldAssignmentsTests =
  testGroup
    "foldAssignments"
    [ testCase "AC-1: two += on one relation keep the earlier IDs plus both" $
        fold (pageWith [("Rel", [x])]) [("Rel", OpAppend, "a"), ("Rel", OpAppend, "b")]
          @?= [("Rel", [x, a, b])],
      testCase "AC-2: += then -= apply in order" $
        fold (pageWith [("Rel", [x])]) [("Rel", OpAppend, "a"), ("Rel", OpRemove, "x")]
          @?= [("Rel", [a])],
      testCase "AC-2: = then += apply in order" $
        fold (pageWith [("Rel", [x])]) [("Rel", OpReplace, "a"), ("Rel", OpAppend, "b")]
          @?= [("Rel", [a, b])],
      testCase "AC-3: one value per property, in first-appearance order" $
        fold
          (pageWith [("Rel", [x])])
          [("Rel", OpAppend, "a"), ("Other", OpAppend, "b"), ("Rel", OpAppend, "b")]
          @?= [("Rel", [x, a, b]), ("Other", [b])],
      testCase "a property with no assignment is left out" $
        fold (pageWith [("Rel", [x]), ("Other", [a])]) [("Rel", OpRemove, "x")]
          @?= [("Rel", [])],
      testCase "no assignments give no values" $
        fold (pageWith [("Rel", [x])]) [] @?= []
    ]
