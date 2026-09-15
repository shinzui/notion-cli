module NotionCli.Commands.Page.EditTest
  ( tests,
  )
where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy.Char8 qualified as LBS8
import Data.Text (Text)
import Data.Text qualified as Text
import Notion.V1.Pages (ContentUpdate)
import Notion.V1.Pages qualified as Pages
import NotionCli.Commands.Page.Edit
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Page edit"
    [ testGroup "request encoding" encodingTests,
      testGroup "usage errors" usageTests,
      testGroup "replace file" replaceFileTests,
      testGroup "mismatch diagnosis" diagnosisTests,
      testCase "summarizeNotionMessage cuts the embedded page" $ do
        summarizeNotionMessage "String not found: <pattern>a...a</pattern> in current version of the page <target># Page\nbody"
          @?= "String not found: <pattern>a...a</pattern>"
        summarizeNotionMessage "No matches found for x." @?= "No matches found for x."
    ]

encodingTests :: [TestTree]
encodingTests =
  [ testCase "replace pairs keep order and omit optional fields" $
      encoded noInputs {replaceOlds = ["A", "C"], replaceNews = ["B", "D"]}
        @?= Right
          ( Aeson.object
              [ "type" .= ("update_content" :: Text),
                "update_content"
                  .= Aeson.object
                    [ "content_updates"
                        .= [ Aeson.object ["old_str" .= ("A" :: Text), "new_str" .= ("B" :: Text)],
                             Aeson.object ["old_str" .= ("C" :: Text), "new_str" .= ("D" :: Text)]
                           ]
                    ]
              ]
          ),
    testCase "--allow-deleting-content adds allow_deleting_content" $
      encoded noInputs {replaceOlds = ["A"], replaceNews = ["B"], allowDeletingContent = True}
        @?= Right
          ( Aeson.object
              [ "type" .= ("update_content" :: Text),
                "update_content"
                  .= Aeson.object
                    [ "content_updates" .= [Aeson.object ["old_str" .= ("A" :: Text), "new_str" .= ("B" :: Text)]],
                      "allow_deleting_content" .= True
                    ]
              ]
          ),
    testCase "--replace-all marks every pair" $
      encoded noInputs {replaceOlds = ["A", "C"], replaceNews = ["B", "D"], replaceAll = True}
        @?= Right
          ( Aeson.object
              [ "type" .= ("update_content" :: Text),
                "update_content"
                  .= Aeson.object
                    [ "content_updates"
                        .= [ Aeson.object ["old_str" .= ("A" :: Text), "new_str" .= ("B" :: Text), "replace_all_matches" .= True],
                             Aeson.object ["old_str" .= ("C" :: Text), "new_str" .= ("D" :: Text), "replace_all_matches" .= True]
                           ]
                    ]
              ]
          ),
    testCase "--replace-all fills only unset file entries" $
      encoded noInputs {replaceFileUpdates = Just [update "A" "B" Nothing, update "C" "D" (Just False)], replaceAll = True}
        @?= Right
          ( Aeson.object
              [ "type" .= ("update_content" :: Text),
                "update_content"
                  .= Aeson.object
                    [ "content_updates"
                        .= [ Aeson.object ["old_str" .= ("A" :: Text), "new_str" .= ("B" :: Text), "replace_all_matches" .= True],
                             Aeson.object ["old_str" .= ("C" :: Text), "new_str" .= ("D" :: Text), "replace_all_matches" .= False]
                           ]
                    ]
              ]
          ),
    testCase "--insert-after sends after" $
      encoded (withContent "New") {insertAfter = Just "Status"}
        @?= Right (insertJson ["content" .= ("New" :: Text), "after" .= ("Status" :: Text)]),
    testCase "--insert-start sends position start" $
      encoded (withContent "New") {insertStart = True}
        @?= Right (insertJson ["content" .= ("New" :: Text), "position" .= Aeson.object ["type" .= ("start" :: Text)]]),
    testCase "--insert-end sends position end" $
      encoded (withContent "New") {insertEnd = True}
        @?= Right (insertJson ["content" .= ("New" :: Text), "position" .= Aeson.object ["type" .= ("end" :: Text)]]),
    testCase "--replace-range sends content_range" $
      encoded (withContent "New") {replaceRange = Just "a...b"}
        @?= Right
          ( Aeson.object
              [ "type" .= ("replace_content_range" :: Text),
                "replace_content_range" .= Aeson.object ["content" .= ("New" :: Text), "content_range" .= ("a...b" :: Text)]
              ]
          ),
    testCase "--replace-range with --allow-deleting-content" $
      encoded (withContent "New") {replaceRange = Just "a...b", allowDeletingContent = True}
        @?= Right
          ( Aeson.object
              [ "type" .= ("replace_content_range" :: Text),
                "replace_content_range"
                  .= Aeson.object
                    [ "content" .= ("New" :: Text),
                      "content_range" .= ("a...b" :: Text),
                      "allow_deleting_content" .= True
                    ]
              ]
          ),
    testCase "requestUpdates returns replace updates only" $ do
      fmap (fmap (map updateTexts) . requestUpdates) (buildEditRequest noInputs {replaceOlds = ["A"], replaceNews = ["B"]})
        @?= Right (Just [("A", "B")])
      fmap (fmap (map updateTexts) . requestUpdates) (buildEditRequest (withContent "x") {insertEnd = True})
        @?= Right Nothing
  ]
  where
    insertJson fields = Aeson.object ["type" .= ("insert_content" :: Text), "insert_content" .= Aeson.object fields]

usageTests :: [TestTree]
usageTests =
  [ rejects "no operation" noInputs "choose exactly one",
    rejects "two operations" (withContent "x") {insertStart = True, insertEnd = True} "choose exactly one",
    rejects "replace with insert" (withContent "x") {replaceOlds = ["a"], replaceNews = ["b"], insertEnd = True} "choose exactly one",
    rejects "flags with file" noInputs {replaceOlds = ["a"], replaceNews = ["b"], replaceFileUpdates = Just [update "c" "d" Nothing]} "cannot be combined",
    rejects "unequal pairs" noInputs {replaceOlds = ["a"]} "same number of times",
    rejects "--with alone" noInputs {replaceNews = ["b"], insertEnd = True, content = Just "x", contentSourceCount = 1} "--with requires",
    rejects "empty old string" noInputs {replaceOlds = [""], replaceNews = ["b"]} "must not be empty",
    rejects "empty file" noInputs {replaceFileUpdates = Just []} "at least one",
    rejects "too many" noInputs {replaceOlds = replicate 101 "a", replaceNews = replicate 101 "b"} "at most 100",
    rejects "content with replace" (withContent "x") {replaceOlds = ["a"], replaceNews = ["b"]} "cannot be used with --replace",
    rejects "--replace-all with insert" (withContent "x") {insertEnd = True, replaceAll = True} "--replace-all can only",
    rejects "insert without content" noInputs {insertEnd = True} "needs --content",
    rejects "two content sources" noInputs {insertEnd = True, content = Just "x", contentSourceCount = 2} "only one of --content",
    rejects "empty selection" (withContent "x") {insertAfter = Just ""} "selection must not be empty",
    rejects "deleting with insert" (withContent "x") {insertStart = True, allowDeletingContent = True} "cannot be used with insert"
  ]
  where
    rejects name inputs fragment = testCase name $ case buildEditRequest inputs of
      Left (EditUsageError msg)
        | fragment `Text.isInfixOf` msg -> pure ()
        | otherwise -> assertFailure ("unexpected message: " <> Text.unpack msg)
      Right _ -> assertFailure "expected a usage error"

replaceFileTests :: [TestTree]
replaceFileTests =
  [ testCase "accepts entries and preserves text byte for byte" $ do
      let mention = "Owner: <mention-user url=\"user://e62befc8-9da3-492f-8d4b-7c2ee2684cfb\"/>"
          multiLine = "line one\n- item\n  café"
          file =
            Aeson.encode
              [ Aeson.object ["old_str" .= ("Owner: @name" :: Text), "new_str" .= (mention :: Text)],
                Aeson.object ["old_str" .= ("x" :: Text), "new_str" .= (multiLine :: Text), "replace_all_matches" .= True]
              ]
      fmap (map updateFields) (decodeReplaceFile file)
        @?= Right [("Owner: @name", mention, Nothing), ("x", multiLine, Just True)],
    testCase "rejects a non-array" $
      isLeft (decodeReplaceFile (LBS8.pack "{\"old_str\":\"a\",\"new_str\":\"b\"}")) @?= True,
    testCase "rejects a missing new_str" $
      isLeft (decodeReplaceFile (LBS8.pack "[{\"old_str\":\"a\"}]")) @?= True,
    testCase "rejects invalid JSON" $
      isLeft (decodeReplaceFile (LBS8.pack "[")) @?= True
  ]
  where
    isLeft = either (const True) (const False)

diagnosisTests :: [TestTree]
diagnosisTests =
  [ testCase "reports missing and repeated strings" $
      diagnoseMismatches page [update "Status: draft" "x" Nothing, update "- [ ] todo" "y" Nothing, update "Owner" "z" Nothing]
        @?= [NotFound "Status: draft", MultipleMatches "- [ ] todo" 2],
    testCase "replace_all_matches allows repeats but not absence" $
      diagnoseMismatches page [update "- [ ] todo" "y" (Just True), update "gone" "z" (Just True)]
        @?= [NotFound "gone"],
    testCase "renders one line per problem" $ do
      renderMismatch (NotFound "Status: draft") @?= "  not found: \"Status: draft\""
      renderMismatch (MultipleMatches "a\nb" 2) @?= "  matches 2 times (use --replace-all): \"a\\nb\""
  ]
  where
    page = "# Probe\nStatus: ready\n- [ ] todo\n- [ ] todo\nOwner: @name"

noInputs :: EditInputs
noInputs =
  EditInputs
    { replaceOlds = [],
      replaceNews = [],
      replaceFileUpdates = Nothing,
      replaceAll = False,
      replaceRange = Nothing,
      insertAfter = Nothing,
      insertStart = False,
      insertEnd = False,
      content = Nothing,
      contentSourceCount = 0,
      allowDeletingContent = False
    }

withContent :: Text -> EditInputs
withContent markdown = noInputs {content = Just markdown, contentSourceCount = 1}

encoded :: EditInputs -> Either EditUsageError Aeson.Value
encoded = fmap Aeson.toJSON . buildEditRequest

update :: Text -> Text -> Maybe Bool -> ContentUpdate
update old new allMatches = Pages.ContentUpdate {Pages.oldStr = old, Pages.newStr = new, Pages.replaceAllMatches = allMatches}

updateFields :: ContentUpdate -> (Text, Text, Maybe Bool)
updateFields Pages.ContentUpdate {Pages.oldStr = old, Pages.newStr = new, Pages.replaceAllMatches = allMatches} = (old, new, allMatches)

updateTexts :: ContentUpdate -> (Text, Text)
updateTexts u = let (old, new, _) = updateFields u in (old, new)
