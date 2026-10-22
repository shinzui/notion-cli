-- | Folding the @--prop@ assignments of @page set@.
module NotionCli.Commands.Page.Assign
  ( applyRelationOp,
    foldAssignments,
  )
where

import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Notion.V1.Common (UUID)
import Notion.V1.PropertyValue (PropertyValue)
import NotionCli.Commands.Page.Types (AssignOp (..))

-- | Apply one operator to the IDs a relation property currently holds.
-- @=@ replaces the list, @+=@ appends the IDs that are not already present in
-- the order given, and @-=@ removes every ID named.
applyRelationOp :: AssignOp -> [UUID] -> [UUID] -> [UUID]
applyRelationOp OpReplace _ new = new
applyRelationOp OpAppend current new = current <> filter (`notElem` current) new
applyRelationOp OpRemove current removed = filter (`notElem` removed) current

-- | Fold assignments in command-line order. Each assignment sees the value the
-- previous assignment to the same property produced, so repeated @+=@ and @-=@
-- accumulate instead of each starting from the page as it was read. The result
-- holds one value per property, in the order the properties first appeared.
foldAssignments ::
  (Monad m) =>
  (Map Text PropertyValue -> (Text, AssignOp, Text) -> m (Text, PropertyValue)) ->
  Map Text PropertyValue ->
  [(Text, AssignOp, Text)] ->
  m [(Text, PropertyValue)]
foldAssignments apply current = go [] Map.empty
  where
    go order acc [] = pure [(name, value) | name <- reverse order, Just value <- [Map.lookup name acc]]
    go order acc (assignment@(name, _, _) : rest) = do
      let effective = maybe current (\value -> Map.insert name value current) (Map.lookup name acc)
      (resultName, value) <- apply effective assignment
      let order' = if resultName `elem` order then order else resultName : order
      go order' (Map.insert resultName value acc) rest
