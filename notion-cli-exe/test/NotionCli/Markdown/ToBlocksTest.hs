{-# LANGUAGE OverloadedStrings #-}

-- | Golden-style unit tests for the Markdown → BlockContent translator.
-- Each test covers one row of the limitation inventory in
-- @docs/plans/40-page-create-markdown-limitations.md@.
module NotionCli.Markdown.ToBlocksTest (tests) where

import Data.Aeson qualified as Aeson
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as TextIO
import Data.Vector qualified as Vector
import Notion.V1.BlockContent
  ( BlockContent (..),
    CodeLanguage (..),
    FileSource (..),
  )
import Notion.V1.Common (ExternalFile (..), Icon (..), UUID (..))
import Notion.V1.RichText
  ( Annotations (..),
    Link (..),
    MentionContent (..),
    RichText (..),
    RichTextContent (..),
    TextContent (..),
  )
import NotionCli.Markdown.ToBlocks (markdownToBlocks)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
  testGroup
    "NotionCli.Markdown.ToBlocks"
    [ blockConstructs,
      inlineConstructs,
      mentionsAndBreaks,
      taskLists,
      admonitions,
      codeLanguages,
      tables,
      pruning,
      fixtureRegression
    ]

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

parse :: Text -> [BlockContent]
parse src = case markdownToBlocks src of
  Left err -> error ("markdownToBlocks failed: " <> show err)
  Right v -> Vector.toList v

blockTypes :: [BlockContent] -> [Text]
blockTypes = fmap blockTypeName

blockTypeName :: BlockContent -> Text
blockTypeName = \case
  ParagraphBlock {} -> "paragraph"
  Heading1Block {} -> "heading_1"
  Heading2Block {} -> "heading_2"
  Heading3Block {} -> "heading_3"
  Heading4Block {} -> "heading_4"
  BulletedListItemBlock {} -> "bulleted_list_item"
  NumberedListItemBlock {} -> "numbered_list_item"
  ToDoBlock {} -> "to_do"
  ToggleBlock {} -> "toggle"
  QuoteBlock {} -> "quote"
  CalloutBlock {} -> "callout"
  CodeBlock {} -> "code"
  EquationBlock {} -> "equation"
  ImageBlock {} -> "image"
  DividerBlock -> "divider"
  TableBlock {} -> "table"
  TableRowBlock {} -> "table_row"
  _ -> "other"

richTexts :: BlockContent -> [RichText]
richTexts = \case
  ParagraphBlock {richText} -> Vector.toList richText
  Heading1Block {richText} -> Vector.toList richText
  Heading2Block {richText} -> Vector.toList richText
  Heading3Block {richText} -> Vector.toList richText
  Heading4Block {richText} -> Vector.toList richText
  BulletedListItemBlock {richText} -> Vector.toList richText
  NumberedListItemBlock {richText} -> Vector.toList richText
  ToDoBlock {richText} -> Vector.toList richText
  ToggleBlock {richText} -> Vector.toList richText
  QuoteBlock {richText} -> Vector.toList richText
  CalloutBlock {richText} -> Vector.toList richText
  CodeBlock {richText} -> Vector.toList richText
  _ -> []

blockPlainText :: BlockContent -> Text
blockPlainText b = mconcat (fmap plainText (richTexts b))

blockChildren :: BlockContent -> [BlockContent]
blockChildren = \case
  ParagraphBlock {children} -> Vector.toList children
  Heading1Block {children} -> Vector.toList children
  Heading2Block {children} -> Vector.toList children
  Heading3Block {children} -> Vector.toList children
  Heading4Block {children} -> Vector.toList children
  BulletedListItemBlock {children} -> Vector.toList children
  NumberedListItemBlock {children} -> Vector.toList children
  ToDoBlock {children} -> Vector.toList children
  ToggleBlock {children} -> Vector.toList children
  QuoteBlock {children} -> Vector.toList children
  CalloutBlock {children} -> Vector.toList children
  TableBlock {children} -> Vector.toList children
  _ -> []

-- ---------------------------------------------------------------------------
-- Block constructs (rows 1–6, 10–13, 16, 23 of the inventory)
-- ---------------------------------------------------------------------------

blockConstructs :: TestTree
blockConstructs =
  testGroup
    "block constructs"
    [ testCase "row 1: heading levels 1–4 map directly" $ do
        blockTypes (parse "# h1")
          @?= ["heading_1"]
        blockTypes (parse "## h2")
          @?= ["heading_2"]
        blockTypes (parse "### h3")
          @?= ["heading_3"]
        blockTypes (parse "#### h4")
          @?= ["heading_4"],
      testCase "row 1: heading levels 5 and 6 clamp to heading_4" $ do
        blockTypes (parse "##### h5")
          @?= ["heading_4"]
        blockTypes (parse "###### h6")
          @?= ["heading_4"],
      testCase "row 3: paragraph" $
        blockTypes (parse "hello world") @?= ["paragraph"],
      testCase "row 4: bulleted list preserves items" $
        blockTypes (parse "- one\n- two\n- three")
          @?= ["bulleted_list_item", "bulleted_list_item", "bulleted_list_item"],
      testCase "row 5: numbered list" $
        blockTypes (parse "1. one\n2. two")
          @?= ["numbered_list_item", "numbered_list_item"],
      testCase "row 6: nested list produces children" $ do
        let blocks = parse "- outer\n    - inner"
        blockTypes blocks @?= ["bulleted_list_item"]
        case blocks of
          [b] ->
            blockTypes (blockChildren b) @?= ["bulleted_list_item"]
          _ -> assertFailure "expected exactly one top-level bulleted item",
      testCase "row 8: fenced code with language maps to haskell" $
        case parse "```haskell\nx = 1\n```" of
          [CodeBlock {language = Haskell}] -> pure ()
          other -> assertFailure ("expected haskell CodeBlock, got " <> show other),
      testCase "row 9: fenced code without language maps to PlainText" $
        case parse "```\nplain code\n```" of
          [CodeBlock {language = PlainText}] -> pure ()
          other -> assertFailure ("expected PlainText CodeBlock, got " <> show other),
      testCase "row 10: indented 4-space code block becomes PlainText code" $
        case parse "    printf(\"hi\");" of
          [CodeBlock {language = PlainText}] -> pure ()
          other -> assertFailure ("expected PlainText CodeBlock for indented code, got " <> show other),
      testCase "row 11: blockquote becomes quote" $
        blockTypes (parse "> a quote") @?= ["quote"],
      testCase "row 13: horizontal rule becomes divider" $
        case parse "---\n" of
          [DividerBlock] -> pure ()
          other -> assertFailure ("expected DividerBlock, got " <> show other),
      testCase "row 23: block-level image becomes image block" $
        case parse "![alt](https://example.com/img.png)" of
          [ImageBlock {imageSource = ExternalSource (ExternalFile u)}] ->
            u @?= "https://example.com/img.png"
          other -> assertFailure ("expected ImageBlock, got " <> show other),
      testCase "row 25/26: loose list items carry multi-paragraph children" $
        case parse "- first para\n\n  second para\n" of
          [b@BulletedListItemBlock {}] ->
            blockTypes (blockChildren b) @?= ["paragraph"]
          other -> assertFailure ("expected one bulleted item with paragraph child, got " <> show other),
      testCase "row 27: code inside list item lives as child block" $
        case parse "- intro\n\n  ```haskell\n  x = 1\n  ```\n" of
          [b@BulletedListItemBlock {}] ->
            blockTypes (blockChildren b) @?= ["code"]
          other -> assertFailure ("expected list item with code child, got " <> show other)
    ]

-- ---------------------------------------------------------------------------
-- Inline constructs (rows 31–36)
-- ---------------------------------------------------------------------------

inlineConstructs :: TestTree
inlineConstructs =
  testGroup
    "inline constructs"
    [ testCase "row 31: bold sets bold annotation" $
        case parse "**hi**" of
          [b@ParagraphBlock {}] ->
            case richTexts b of
              [rt] -> do
                plainText rt @?= "hi"
                bold (annotations rt) @?= True
              rts -> assertFailure ("expected one run, got " <> show rts)
          other -> assertFailure ("expected paragraph, got " <> show other),
      testCase "row 32: italic sets italic annotation" $
        case parse "*hi*" of
          [b@ParagraphBlock {}] ->
            case richTexts b of
              [rt] -> italic (annotations rt) @?= True
              rts -> assertFailure ("expected one run, got " <> show rts)
          other -> assertFailure ("expected paragraph, got " <> show other),
      testCase "row 33: bold+italic combines annotations" $
        case parse "***hi***" of
          [b@ParagraphBlock {}] ->
            case richTexts b of
              [rt] -> do
                bold (annotations rt) @?= True
                italic (annotations rt) @?= True
              _ -> pure ()
          other -> assertFailure ("expected paragraph, got " <> show other),
      testCase "row 34: inline code sets code annotation" $
        case parse "text `code` more" of
          [b@ParagraphBlock {}] ->
            let anns = fmap annotations (richTexts b)
                codes = fmap code anns
             in True `elem` codes @?= True
          other -> assertFailure ("expected paragraph, got " <> show other),
      testCase "row 35: strikethrough sets strikethrough annotation" $
        case parse "~~gone~~" of
          [b@ParagraphBlock {}] ->
            let hasStrike = any (strikethrough . annotations) (richTexts b)
             in hasStrike @?= True
          other -> assertFailure ("expected paragraph, got " <> show other),
      testCase "row 36: inline link carries href and link" $
        case parse "[click](https://example.com)" of
          [b@ParagraphBlock {}] ->
            case richTexts b of
              [RichText {href = h, content = TextContentWrapper (TextContent _ mLink)}] -> do
                h @?= Just "https://example.com"
                mLink @?= Just (Link "https://example.com")
              rts -> assertFailure ("expected one link run, got " <> show rts)
          other -> assertFailure ("expected paragraph, got " <> show other),
      testCase "row 38: bare URL auto-detect becomes link" $
        case parse "see https://example.com for details" of
          [b@ParagraphBlock {}] ->
            let hrefs = [h | Just h <- fmap href (richTexts b)]
             in elem "https://example.com" hrefs @?= True
          other -> assertFailure ("expected paragraph with autolink, got " <> show other)
    ]

-- ---------------------------------------------------------------------------
-- Task lists (row 7)
-- ---------------------------------------------------------------------------

taskLists :: TestTree
taskLists =
  testGroup
    "row 7: task lists"
    [ testCase "unchecked task becomes to_do with checked=False" $
        case parse "- [ ] todo" of
          [ToDoBlock {checked = False}] -> pure ()
          other -> assertFailure ("expected unchecked to_do, got " <> show other),
      testCase "checked task becomes to_do with checked=True" $
        case parse "- [x] done" of
          [ToDoBlock {checked = True}] -> pure ()
          other -> assertFailure ("expected checked to_do, got " <> show other),
      testCase "uppercase X also accepted" $
        case parse "- [X] done" of
          [ToDoBlock {checked = True}] -> pure ()
          other -> assertFailure ("expected checked to_do, got " <> show other),
      testCase "task marker stripped from rich text" $
        case parse "- [ ] milk" of
          [b@ToDoBlock {}] ->
            blockPlainText b @?= "milk"
          other -> assertFailure ("expected to_do, got " <> show other)
    ]

-- ---------------------------------------------------------------------------
-- Admonitions (row 24)
-- ---------------------------------------------------------------------------

admonitions :: TestTree
admonitions =
  testGroup
    "row 24: GitHub admonitions as callouts"
    [ testCase "NOTE becomes callout with 💡 icon" $
        case parse "> [!NOTE]\n> pay attention" of
          [CalloutBlock {calloutIcon = Just (EmojiIcon e)}] ->
            e @?= "\x1F4A1"
          other -> assertFailure ("expected callout, got " <> show other),
      testCase "WARNING becomes callout with ⚠️ icon" $
        case parse "> [!WARNING]\n> danger" of
          [CalloutBlock {calloutIcon = Just (EmojiIcon e)}] ->
            e @?= "\x26A0\xFE0F"
          other -> assertFailure ("expected callout, got " <> show other),
      testCase "plain blockquote stays as quote" $
        case parse "> just a quote" of
          [QuoteBlock {}] -> pure ()
          other -> assertFailure ("expected quote, got " <> show other)
    ]

-- ---------------------------------------------------------------------------
-- Code languages
-- ---------------------------------------------------------------------------

codeLanguages :: TestTree
codeLanguages =
  testGroup
    "code language mapping"
    [ testCase "hs alias maps to Haskell" $
        case parse "```hs\nx\n```" of
          [CodeBlock {language = Haskell}] -> pure ()
          other -> assertFailure ("expected Haskell, got " <> show other),
      testCase "py alias maps to Python" $
        case parse "```py\nx\n```" of
          [CodeBlock {language = Python}] -> pure ()
          other -> assertFailure ("expected Python, got " <> show other),
      testCase "ts alias maps to TypeScript" $
        case parse "```ts\nx\n```" of
          [CodeBlock {language = TypeScript}] -> pure ()
          other -> assertFailure ("expected TypeScript, got " <> show other),
      testCase "unknown language is preserved" $
        case parse "```dogescript\nx\n```" of
          [CodeBlock {language = OtherLanguage "dogescript"}] -> pure ()
          other -> assertFailure ("expected OtherLanguage, got " <> show other)
    ]

-- ---------------------------------------------------------------------------
-- Phase A pruning (plan 41)
-- ---------------------------------------------------------------------------

pruning :: TestTree
pruning =
  testGroup
    "plan 41: translator pruning"
    [ testCase "HTML comment alone produces no blocks" $
        parse "<!-- just a comment -->\n" @?= [],
      testCase "multi-line HTML comment produces no blocks" $
        parse "<!--\nrow 1\n-->\n" @?= [],
      testCase "non-comment HTML still emits a paragraph" $
        case parse "<div>hi</div>\n" of
          [ParagraphBlock {richText = rt}] ->
            let firstRun = Vector.toList rt !! 0
             in plainText firstRun @?= "[!html] "
          other -> assertFailure ("expected a paragraph, got " <> show other),
      testCase "comment followed by heading only emits the heading" $
        blockTypes (parse "<!-- row 1 -->\n# Hello\n") @?= ["heading_1"],
      testCase "YAML front matter is stripped; body still parses" $
        blockTypes (parse "---\ntitle: x\nauthor: y\n---\n\n# Body\n")
          @?= ["heading_1"],
      testCase "YAML front matter alone produces no blocks" $
        parse "---\ntitle: x\n---\n" @?= [],
      testCase "interior '---' (thematic break) is not treated as front matter" $
        -- Document does not start with '---\\n', so no stripping happens.
        blockTypes (parse "# Heading\n\n---\n\npara\n")
          @?= ["heading_1", "divider", "paragraph"],
      testCase "blank-only paragraph produces no block" $
        parse "   \n" @?= [],
      testCase "soft-broken paragraph merges into a single run" $
        case parse "line one\nline two\nline three\n" of
          [b@ParagraphBlock {}] -> do
            let rts = richTexts b
            length rts @?= 1
            case rts of
              [rt] -> plainText rt @?= "line one line two line three"
              _ -> assertFailure "expected one run"
          other -> assertFailure ("expected one paragraph, got " <> show other)
    ]

-- ---------------------------------------------------------------------------
-- Fixture block-count regression (plan 41 acceptance item 3)
-- ---------------------------------------------------------------------------

fixtureRegression :: TestTree
fixtureRegression =
  testGroup
    "plan 41: fixture block-count regression"
    [ testCase "markdown_limits.md produces 62 blocks after Phase A pruning" $ do
        -- The plan-40 fixture has 42 HTML-comment markers plus one
        -- YAML front-matter block (3 divider/heading/divider emit
        -- points); both are dropped by Phase A. The exact post-Phase-A
        -- count is asserted here to make future regressions loud.
        src <- TextIO.readFile "test/fixtures/markdown_limits.md"
        case markdownToBlocks src of
          Left err -> assertFailure ("markdownToBlocks failed: " <> show err)
          Right blocks -> Vector.length blocks @?= 62
    ]

-- ---------------------------------------------------------------------------
-- Tables (rows 14–15)
-- ---------------------------------------------------------------------------

tables :: TestTree
tables =
  testGroup
    "row 14: pipe tables"
    [ testCase "simple table produces table with rows" $
        case parse "| a | b |\n| - | - |\n| 1 | 2 |\n" of
          [TableBlock {tableWidth = w, hasColumnHeader = hch, children = rows}] -> do
            w @?= 2
            hch @?= True
            length (Vector.toList rows) @?= 2
            -- Each row is a TableRowBlock with 2 cells.
            case Vector.toList rows of
              [TableRowBlock {cells = hdr}, TableRowBlock {cells = body}] -> do
                length (Vector.toList hdr) @?= 2
                length (Vector.toList body) @?= 2
              _ -> assertFailure "expected two table rows"
          other -> assertFailure ("expected table, got " <> show other)
    ]

mentionsAndBreaks :: TestTree
mentionsAndBreaks =
  testGroup
    "mentions and breaks"
    [ testCase "user mention JSON and adjacent text" $ do
        let tag = "<mention-user url=\"user://" <> compact <> "\"/>"
        case concatMap richTexts (parse ("owner " <> tag <> " end")) of
          [a, rt, b] -> do
            plainText a @?= "owner "
            type_ rt @?= "mention"
            href rt @?= Nothing
            plainText b @?= " end"
            case rt of
              RichText {content = MentionContentWrapper mention} ->
                Aeson.toJSON mention
                  @?= Aeson.object
                    [ "type" Aeson..= ("user" :: Text),
                      "user"
                        Aeson..= Aeson.object ["object" Aeson..= ("user" :: Text), "id" Aeson..= uuid]
                    ]
              other -> assertFailure (show other)
          other -> assertFailure (show other),
      testCase "page mention alone, IDs and URLs" $
        mapM_
          ( \value ->
              case concatMap richTexts (parse ("<mention-page url='" <> value <> "' />")) of
                [RichText {content = MentionContentWrapper (PageMention pid)}] -> pid @?= UUID uuid
                other -> assertFailure (show other)
          )
          [uuid, compact, "https://www.notion.so/Title-" <> compact <> "?x=y", "https://demo.notion.site/" <> compact],
      testCase "annotations and adjacent mentions survive merging" $ do
        let tag = "<mention-page url=\"" <> uuid <> "\"/>"
            runs = concatMap richTexts (parse ("***" <> tag <> tag <> "***"))
        length runs @?= 2
        mapM_ (\rt -> do bold (annotations rt) @?= True; italic (annotations rt) @?= True; type_ rt @?= "mention") runs,
      testCase "malformed and unrelated tags remain literal" $
        mapM_
          ( \tag ->
              map blockPlainText (parse ("before " <> tag <> " after")) @?= ["before " <> tag <> " after"]
          )
          [ "<mention-user url='https://example.com'/>",
            "<mention-user url='user://bad'/>",
            "<mention-page url='bad'/>",
            "<mention-page url='" <> uuid <> "' extra='x'/>",
            "<mention-page url='" <> uuid <> "' url='" <> uuid <> "'/>",
            "<mention-page>",
            "<mention-user/>",
            "<span>literal</span>",
            "<mention-page url='" <> uuid <> "'>"
          ],
      testCase "escaped and code tags are text" $ do
        let tag = "<mention-page url=\"" <> uuid <> "\"/>"
        map blockPlainText (parse ("\\" <> tag)) @?= [tag]
        map blockPlainText (parse ("`" <> tag <> "`")) @?= [tag]
        map blockPlainText (parse ("```\n" <> tag <> "\n```")) @?= [tag]
        mapM_
          (\src -> assertBool "no mentions" (all ((== "text") . type_) (concatMap richTexts (parse src))))
          ["\\" <> tag, "`" <> tag <> "`", "```\n" <> tag <> "\n```"],
      testCase "soft and both hard breaks" $ do
        map blockPlainText (parse "one\ntwo") @?= ["one two"]
        map blockPlainText (parse "one\\\ntwo") @?= ["one\ntwo"]
        map blockPlainText (parse "one  \ntwo") @?= ["one\ntwo"]
        map blockPlainText (parse "- one\n  two\n\n> three\n> four") @?= ["one two", "three four"],
      testCase "many wrapped lines merge to one bounded run" $ do
        let src = Text.intercalate "\n" (replicate 150 "word")
            runs = concatMap richTexts (parse src)
        length runs @?= 1
        map plainText runs @?= [Text.intercalate " " (replicate 150 "word")]
        assertBool "within content limit" (all ((<= 2000) . Text.length . plainText) runs)
    ]
  where
    uuid = "e62befc8-9da3-492f-8d4b-7c2ee2684cfb"
    compact = "e62befc89da3492f8d4b7c2ee2684cfb"
