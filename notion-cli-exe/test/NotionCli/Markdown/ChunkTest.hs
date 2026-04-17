{-# LANGUAGE OverloadedStrings #-}

{- | Unit tests for 'NotionCli.Markdown.Chunk.chunkForCreate'.

Each test constructs 'BlockContent' values directly — no file I/O — so
the suite runs anywhere.
-}
module NotionCli.Markdown.ChunkTest (tests) where

import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as TextIO
import Data.Vector qualified as Vector
import Notion.V1.BlockContent (BlockContent, bulletedListItemBlock, dividerBlock, mkRichText, paragraphBlock, withChildren)
import NotionCli.Markdown.Chunk (ChunkError (..), chunkForCreate, recursiveBlockCount)
import NotionCli.Markdown.ToBlocks (markdownToBlocks)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
    testGroup
        "NotionCli.Markdown.Chunk"
        [ countTests
        , emptyInput
        , exactly100
        , over100
        , largeLeafList
        , noCoPack
        , rejectOversizedSingle
        , mixedLeafNested
        , largeFixturePipeline
        ]

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

para :: Text -> BlockContent
para t = paragraphBlock (mkRichText t)

-- | A bulleted list item carrying @n@ paragraph children.
itemWithNChildren :: Int -> BlockContent
itemWithNChildren n =
    withChildren
        (bulletedListItemBlock (mkRichText "top"))
        (Vector.fromList [para (tShow i) | i <- [1 .. n]])

tShow :: (Show a) => a -> Text
tShow = Text.pack . show

-- ---------------------------------------------------------------------------
-- Individual test groups
-- ---------------------------------------------------------------------------

countTests :: TestTree
countTests =
    testGroup
        "recursiveBlockCount"
        [ testCase "leaf block counts 1" $
            recursiveBlockCount dividerBlock @?= 1
        , testCase "paragraph with no children counts 1" $
            recursiveBlockCount (para "hi") @?= 1
        , testCase "list item with 3 children counts 4" $
            recursiveBlockCount (itemWithNChildren 3) @?= 4
        ]

emptyInput :: TestTree
emptyInput =
    testCase "empty input → (empty, [])" $
        case chunkForCreate 100 Vector.empty of
            Right (first, rest) -> do
                Vector.length first @?= 0
                rest @?= []
            Left e -> assertFailure ("unexpected error: " <> show e)

exactly100 :: TestTree
exactly100 =
    testCase "exactly 100 leaf blocks → single chunk of 100, no tail" $
        let blocks = Vector.fromList [para (tShow i) | i <- [1 .. 100 :: Int]]
         in case chunkForCreate 100 blocks of
                Right (first, rest) -> do
                    Vector.length first @?= 100
                    rest @?= []
                Left e -> assertFailure ("unexpected error: " <> show e)

over100 :: TestTree
over100 =
    testCase "101 leaf blocks → chunk of 100, then tail of 1" $
        let blocks = Vector.fromList [para (tShow i) | i <- [1 .. 101 :: Int]]
         in case chunkForCreate 100 blocks of
                Right (first, [tail_]) -> do
                    Vector.length first @?= 100
                    Vector.length tail_ @?= 1
                Right r -> assertFailure ("expected 1 tail chunk, got " <> show r)
                Left e -> assertFailure ("unexpected error: " <> show e)

largeLeafList :: TestTree
largeLeafList =
    testCase "250 leaf blocks → 100 + 100 + 50" $
        let blocks = Vector.fromList [para (tShow i) | i <- [1 .. 250 :: Int]]
         in case chunkForCreate 100 blocks of
                Right (first, rest) -> do
                    Vector.length first @?= 100
                    length rest @?= 2
                    map Vector.length rest @?= [100, 50]
                Left e -> assertFailure ("unexpected error: " <> show e)

noCoPack :: TestTree
noCoPack =
    testCase "boundary-full item + trailing paragraph must not co-pack" $
        -- A list item with 99 children recursively counts 100 — exactly
        -- the budget. A trailing paragraph cannot share that chunk.
        let bigItem = itemWithNChildren 99 -- recursiveCount = 100
            blocks = Vector.fromList [bigItem, para "trailer"]
         in case chunkForCreate 100 blocks of
                Right (first, [tail_]) -> do
                    Vector.length first @?= 1
                    Vector.length tail_ @?= 1
                Right r -> assertFailure ("expected 1 tail chunk, got " <> show r)
                Left e -> assertFailure ("unexpected error: " <> show e)

rejectOversizedSingle :: TestTree
rejectOversizedSingle =
    testCase "list item with 150 children is rejected" $
        let tooBig = itemWithNChildren 150 -- recursiveCount = 151
            blocks = Vector.fromList [tooBig]
         in case chunkForCreate 100 blocks of
                Left (BlockTooLarge ix n) -> do
                    ix @?= 0
                    n @?= 151
                other -> assertFailure ("expected BlockTooLarge, got " <> show other)

largeFixturePipeline :: TestTree
largeFixturePipeline =
    testCase "markdown_large.md → translator + chunker produces 2 chunks, first is full" $ do
        src <- TextIO.readFile "test/fixtures/markdown_large.md"
        case markdownToBlocks src of
            Left err -> assertFailure ("markdownToBlocks failed: " <> show err)
            Right blocks -> case chunkForCreate 100 blocks of
                Left e -> assertFailure ("chunkForCreate failed: " <> show e)
                Right (first, rest) -> do
                    Vector.length first @?= 100
                    length rest @?= 1
                    -- The total should match the raw block count so
                    -- nothing was lost in the chunk boundary.
                    let total = Vector.length first + sum (fmap Vector.length rest)
                    total @?= Vector.length blocks

mixedLeafNested :: TestTree
mixedLeafNested =
    testCase "mixed leaf and nested blocks pack greedily in source order" $
        -- 50 paragraphs (50 blocks) + a list-item-with-49-children
        -- (50 blocks) + 1 trailing paragraph. First chunk sums to 100.
        -- Tail has the trailing paragraph.
        let blocks =
                Vector.fromList $
                    [para (tShow i) | i <- [1 .. 50 :: Int]]
                        <> [itemWithNChildren 49, para "trailer"]
         in case chunkForCreate 100 blocks of
                Right (first, [tail_]) -> do
                    Vector.length first @?= 51
                    sum (fmap recursiveBlockCount (Vector.toList first)) @?= 100
                    Vector.length tail_ @?= 1
                Right r -> assertFailure ("expected 1 tail chunk, got " <> show r)
                Left e -> assertFailure ("unexpected error: " <> show e)
