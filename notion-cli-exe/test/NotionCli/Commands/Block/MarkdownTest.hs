module NotionCli.Commands.Block.MarkdownTest (tests) where

import Data.Aeson qualified as Aeson
import Data.Either (isLeft)
import Data.Vector qualified as Vector
import Notion.V1.BlockContent (BlockContent (..), CodeLanguage (..), mkRichText, paragraphBlock, toDoBlock)
import Notion.V1.RichText (Annotations (..), RichText (..))
import NotionCli.Commands.Block.Parser (blockCommandParser)
import NotionCli.Commands.Block.Request (buildBlockContent, updateBlockContent)
import NotionCli.Commands.Block.Types (BlockAddOpts (..), BlockCommand (..), BlockUpdateOpts (..))
import NotionCli.Markdown.ToBlocks (markdownToRichText)
import Options.Applicative (ParserResult (..), defaultPrefs, execParserPure, info)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit

tests :: TestTree
tests =
  testGroup
    "Block Markdown"
    [ testCase "add and update every inline text block" $
        mapM_
          ( \kind -> do
              expected <- either (assertFailure . show) pure (markdownToRichText formatted)
              added <- either (assertFailure . show) pure (add True kind formatted)
              richTextOf added @?= expected
              updated <- either (assertFailure . show) pure (updateBlockContent True added (Just formatted) Nothing)
              richTextOf updated @?= expected
          )
          textTypes,
      testCase "plain add and update retain literal payload" $ do
        add False "paragraph" formatted @?= Right (paragraphBlock (mkRichText formatted))
        updateBlockContent False (paragraphBlock (mkRichText "old")) (Just formatted) Nothing
          @?= Right (paragraphBlock (mkRichText formatted)),
      testCase "formatted runs carry all annotations, link and mention" $ do
        rt <- either (assertFailure . show) pure (markdownToRichText formatted)
        assertBool "bold" (any (bold . annotations) rt)
        assertBool "italic" (any (italic . annotations) rt)
        assertBool "code" (any (code . annotations) rt)
        assertBool "link" (any ((== Just "https://example.com") . href) rt)
        assertBool "mention" (any ((== "mention") . type_) rt)
        assertBool "serialized mention" (Aeson.toJSON rt /= Aeson.toJSON (mkRichText formatted)),
      testCase "nontext types reject Markdown" $
        mapM_
          ( \kind ->
              assertBool (show kind) (isLeft (add True kind formatted))
          )
          ["code", "equation", "divider", "bookmark", "image", "video", "audio", "file", "pdf"],
      testCase "code update remains literal and rejects Markdown" $ do
        let original = CodeBlock (mkRichText "old") Vector.empty Haskell
        assertBool "Markdown code update" (isLeft (updateBlockContent True original (Just formatted) Nothing))
        updateBlockContent False original (Just formatted) Nothing
          @?= Right (CodeBlock (mkRichText formatted) Vector.empty Haskell),
      testCase "todo checked-only update retains rich text" $ do
        let old = toDoBlock (mkRichText "old") False
        updateBlockContent True old Nothing (Just True) @?= Right (toDoBlock (mkRichText "old") True),
      testCase "inline helper empty, breaks, HTML and full-block refusal" $ do
        markdownToRichText "" @?= Right Vector.empty
        fmap (mconcat . fmap plainText . Vector.toList) (markdownToRichText "one\ntwo") @?= Right "one two"
        fmap (mconcat . fmap plainText . Vector.toList) (markdownToRichText "one\\\ntwo") @?= Right "one\ntwo"
        fmap (mconcat . fmap plainText . Vector.toList) (markdownToRichText "a <span>b</span>") @?= Right "a <span>b</span>"
        mapM_
          (\src -> assertBool (show src) (isLeft (markdownToRichText src)))
          ["# heading", "- item", "one\n\ntwo", "```\ncode\n```", "> quote", "| a |\n| - |\n| b |"],
      testCase "required text is preserved" $ do
        assertBool "add" (isLeft (buildBlockContent True "paragraph" Nothing Nothing False Nothing Nothing Nothing))
        assertBool "update" (isLeft (updateBlockContent True (paragraphBlock Vector.empty) Nothing Nothing)),
      testCase "CLI parses opt-in and plain default" $ do
        case parseArgs ["add", "parent", "--markdown", formattedArg] of
          Success (BlockAdd BlockAddOpts {markdownInput = True}) -> pure ()
          other -> assertFailure (show other)
        case parseArgs ["update", "block", "--markdown", formattedArg] of
          Success (BlockUpdate BlockUpdateOpts {markdownInput = True}) -> pure ()
          other -> assertFailure (show other)
        case parseArgs ["add", "parent", "plain"] of
          Success (BlockAdd BlockAddOpts {markdownInput = False}) -> pure ()
          other -> assertFailure (show other)
    ]
  where
    parseArgs = execParserPure defaultPrefs (info blockCommandParser mempty)
    formattedArg = "**bold**"
    formatted = "**bold** *italic* `code` [link](https://example.com) <mention-page url='e62befc8-9da3-492f-8d4b-7c2ee2684cfb'/>"
    add md kind text = buildBlockContent md kind (Just text) Nothing False Nothing Nothing Nothing
    textTypes = ["paragraph", "heading1", "heading2", "heading3", "bulleted_list_item", "numbered_list_item", "to_do", "toggle", "quote", "callout"]

richTextOf :: BlockContent -> Vector.Vector RichText
richTextOf = \case
  ParagraphBlock {richText} -> richText
  Heading1Block {richText} -> richText
  Heading2Block {richText} -> richText
  Heading3Block {richText} -> richText
  BulletedListItemBlock {richText} -> richText
  NumberedListItemBlock {richText} -> richText
  ToDoBlock {richText} -> richText
  ToggleBlock {richText} -> richText
  QuoteBlock {richText} -> richText
  CalloutBlock {richText} -> richText
  _ -> Vector.empty
