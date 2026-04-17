{- | Split a vector of top-level 'BlockContent' values into
request-sized batches so that each batch satisfies Notion's
100-block-per-request limit.

Notion's @POST \/v1\/pages@ and @PATCH \/v1\/blocks\/\{id\}\/children@
endpoints both reject requests whose @children@ array — counted
recursively through nested blocks — exceeds 100 entries. The page
create handler uses this helper to send the first ≤100 blocks via
@CreatePage.children@ and the remainder via one or more subsequent
@appendBlockChildren@ calls.

The algorithm is greedy: walk the input in source order, adding each
top-level block to the current chunk if its recursive count fits
within the remaining budget; otherwise finalise the chunk and start a
new one. A single top-level block whose own recursive count exceeds
the budget is rejected with 'BlockTooLarge' — it cannot be split
across requests without changing the document structure.
-}
module NotionCli.Markdown.Chunk (
    ChunkError (..),
    chunkForCreate,
    recursiveBlockCount,
) where

import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.BlockContent (BlockContent (..))

{- | Error returned when chunking cannot produce valid requests. The
first field is the index of the offending top-level block in the
input vector; the second is its recursive block count.
-}
data ChunkError
    = BlockTooLarge !Int !Int
    deriving stock (Eq, Show)

{- | Split the input into a first chunk (for @CreatePage.children@) and
zero or more subsequent chunks (for @appendBlockChildren@). Each
chunk's recursive block count is guaranteed to be @<= budget@.

The result is either 'BlockTooLarge' naming a specific offending
block, or a pair @(firstChunk, restChunks)@.

Empty input produces @(empty, [])@.
-}
chunkForCreate ::
    -- | Per-request budget (100 in production)
    Int ->
    Vector BlockContent ->
    Either ChunkError (Vector BlockContent, [Vector BlockContent])
chunkForCreate budget blocks
    | Vector.null blocks = Right (Vector.empty, [])
    | otherwise = go 0 0 [] [] (Vector.toList blocks)
  where
    -- Indexed fold over the input. 'currentCount' is the recursive
    -- block count accumulated into 'currentAcc'; 'chunks' is a
    -- reverse-order list of finalised chunks (most recent first).
    --
    -- Invariants:
    --   * @currentCount <= budget@
    --   * if 'currentAcc' is empty then 'currentCount' is 0
    go ::
        Int ->
        Int ->
        [BlockContent] ->
        [[BlockContent]] ->
        [BlockContent] ->
        Either ChunkError (Vector BlockContent, [Vector BlockContent])
    go _ _ currentAcc chunks [] =
        let allChunks = reverse (reverse currentAcc : chunks)
         in case allChunks of
                [] -> Right (Vector.empty, [])
                (first : rest) ->
                    Right (Vector.fromList first, map Vector.fromList (dropTrailingEmpty rest))
    go idx currentCount currentAcc chunks (b : bs) =
        let n = recursiveBlockCount b
         in if n > budget
                then Left (BlockTooLarge idx n)
                else
                    if currentCount + n <= budget
                        then go (idx + 1) (currentCount + n) (b : currentAcc) chunks bs
                        else
                            -- Start a new chunk. Only push the previous
                            -- accumulator if it had any content.
                            let chunks' =
                                    if null currentAcc
                                        then chunks
                                        else reverse currentAcc : chunks
                             in go (idx + 1) n [b] chunks' bs

    dropTrailingEmpty = filter (not . null)

{- | Count a block and all of its recursive children. Every 'BlockContent'
constructor counts as one block; nested children accumulate.

This mirrors Notion's own counting rule: a list with 50 items, each
containing one paragraph child, sums to 100 blocks for limit purposes
rather than 50.
-}
recursiveBlockCount :: BlockContent -> Int
recursiveBlockCount b = 1 + sum (fmap recursiveBlockCount (blockChildren b))
  where
    blockChildren :: BlockContent -> Vector BlockContent
    blockChildren = \case
        ParagraphBlock{children = cs} -> cs
        Heading1Block{children = cs} -> cs
        Heading2Block{children = cs} -> cs
        Heading3Block{children = cs} -> cs
        Heading4Block{children = cs} -> cs
        BulletedListItemBlock{children = cs} -> cs
        NumberedListItemBlock{children = cs} -> cs
        ToDoBlock{children = cs} -> cs
        ToggleBlock{children = cs} -> cs
        QuoteBlock{children = cs} -> cs
        CalloutBlock{children = cs} -> cs
        ColumnListBlock{children = cs} -> cs
        ColumnBlock{children = cs} -> cs
        TableBlock{children = cs} -> cs
        SyncedBlockContent{children = cs} -> cs
        TabBlock{children = cs} -> cs
        MeetingNotesBlock{children = cs} -> cs
        TemplateBlock{children = cs} -> cs
        -- Everything else has no recursive children.
        _ -> Vector.empty
