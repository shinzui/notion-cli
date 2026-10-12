module NotionCli.Commands.DataSource.FilterJsonTest (tests) where

import Data.Aeson (Value, eitherDecodeStrict', toJSON)
import Data.ByteString (ByteString)
import Data.ByteString qualified as ByteString
import Data.Text qualified as Text
import NotionCli.Commands.DataSource.FilterJson (decodeFilterJson, loadFilterJson)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "DataSource.FilterJson"
    [ testGroup "preserves modeled shapes" [testCase (show raw) (roundTrip raw) | raw <- valid],
      testGroup "rejects invalid input locally" [testCase (show raw) (reject raw path) | (raw, path) <- invalid],
      testCase "rejects invalid UTF-8" $ reject (ByteString.pack [123, 34, 255, 34, 58, 49, 125]) "$",
      testCase "unreadable file gives a local error" $ do
        result <- loadFilterJson "/this-filter-json-file-does-not-exist.json"
        case result of
          Left err -> assertBool "names input flag" ("--filter-json" `Text.isInfixOf` err)
          Right _ -> assertFailure "expected read failure"
    ]

roundTrip :: ByteString -> IO ()
roundTrip raw = case decodeFilterJson raw of
  Left err -> assertFailure (Text.unpack err)
  Right f -> Right (toJSON f) @?= (eitherDecodeStrict' raw :: Either String Value)

reject :: ByteString -> Text.Text -> IO ()
reject raw path = case decodeFilterJson raw of
  Left err -> assertBool ("expected path " <> Text.unpack path <> " in " <> Text.unpack err) (path `Text.isInfixOf` err)
  Right f -> assertFailure ("unexpected valid filter: " <> show f)

valid :: [ByteString]
valid =
  [ "{\"and\":[{\"property\":\"Status\",\"status\":{\"equals\":\"Proposed\"}},{\"or\":[{\"property\":\"A\",\"checkbox\":{\"equals\":true}},{\"property\":\"B\",\"checkbox\":{\"equals\":true}}]}]}",
    "{\"or\":[{\"and\":[{\"property\":\"A\",\"checkbox\":{\"equals\":false}}]}]}",
    "{\"property\":\"Names, with: spaces\",\"rich_text\":{\"equals\":\"Austin, TX: east side\"}}",
    "{\"timestamp\":\"created_time\",\"created_time\":{\"on_or_after\":\"2026-01-01\"}}",
    "{\"property\":\"Formula\",\"formula\":{\"string\":{\"contains\":\"abc\"}}}",
    "{\"property\":\"Formula\",\"formula\":{\"number\":{\"greater_than\":1}}}",
    "{\"property\":\"Formula\",\"formula\":{\"checkbox\":{\"equals\":true}}}",
    "{\"property\":\"Formula\",\"formula\":{\"date\":{\"next_week\":{}}}}",
    "{\"property\":\"Rollup\",\"rollup\":{\"any\":{\"rich_text\":{\"is_not_empty\":true}}}}",
    "{\"property\":\"Rollup\",\"rollup\":{\"every\":{\"checkbox\":{\"equals\":true}}}}",
    "{\"property\":\"Rollup\",\"rollup\":{\"none\":{\"status\":{\"equals\":\"Done\"}}}}",
    "{\"property\":\"Rollup\",\"rollup\":{\"number\":{\"less_than\":3}}}",
    "{\"property\":\"Rollup\",\"rollup\":{\"date\":{\"past_month\":{}}}}"
  ]
    <> [ "{\"property\":\"P\",\"" <> key <> "\":" <> condition <> "}"
       | (key, condition) <-
           [ ("title", "{\"starts_with\":\"a\"}"),
             ("number", "{\"equals\":1.25}"),
             ("select", "{\"equals\":[\"a\",\"b\"]}"),
             ("multi_select", "{\"contains\":[\"a\",\"b\"]}"),
             ("date", "{\"this_year\":{}}"),
             ("people", "{\"contains\":\"person-id\"}"),
             ("files", "{\"is_empty\":true}"),
             ("relation", "{\"contains\":\"page-id\"}"),
             ("unique_id", "{\"greater_than\":2}"),
             ("verification", "{\"status\":\"verified\"}"),
             ("created_time", "{\"after\":\"2026-01-01\"}"),
             ("last_edited_time", "{\"before\":\"2026-01-01\"}"),
             ("created_by", "{\"is_empty\":true}"),
             ("last_edited_by", "{\"is_not_empty\":true}"),
             ("phone_number", "{\"contains\":\"555\"}"),
             ("url", "{\"ends_with\":\".org\"}"),
             ("email", "{\"does_not_equal\":\"a@b.org\"}")
           ]
       ]

invalid :: [(ByteString, Text.Text)]
invalid =
  [(raw, "$") | raw <- ["", "{", "null", "true", "2", "\"text\"", "[]", "{}", "{\"filter\":{\"and\":[]}}"]]
    <> [ ("{\"and\":[]}", "$.and"),
         ("{\"or\":[]}", "$.or"),
         ("{\"and\":[{\"or\":[{\"and\":[{\"property\":\"P\",\"checkbox\":{\"equals\":true}}]}]}]}", "$.and[0].or[0].and"),
         ("{\"and\":[{\"property\":\"P\",\"unsupported\":{\"equals\":1}}]}", "$.and[0].unsupported"),
         ("{\"property\":\"P\",\"checkbox\":{\"equals\":\"yes\"}}", "$.checkbox"),
         ("{\"property\":\"P\",\"rich_text\":{\"is_empty\":false}}", "$.rich_text"),
         ("{\"property\":\"P\",\"checkbox\":{}}", "$.checkbox"),
         ("{\"property\":\" \t\",\"checkbox\":{\"equals\":true}}", "$"),
         ("{\"property\":\"P\",\"checkbox\":{\"equals\":true,\"typo\":1}}", "$.checkbox.typo"),
         ("{\"property\":\"P\",\"checkbox\":{\"equals\":true,\"does_not_equal\":false}}", "$.checkbox.does_not_equal"),
         ("{\"property\":\"P\",\"date\":{\"next_week\":null}}", "$.date.next_week"),
         ("{\"property\":\"P\",\"rollup\":{\"any\":{\"typo\":{\"equals\":1}}}}", "$.rollup.any.typo"),
         ("{\"property\":\"P\",\"checkbox\":{\"equals\":true},\"number\":{\"equals\":1}}", "$"),
         ("{\"and\":[{\"property\":\"P\",\"checkbox\":{\"equals\":true}}],\"property\":\"P\"}", "$.property"),
         ("{\"and\":[{\"property\":\"P\",\"checkbox\":{\"equals\":true}}],\"or\":[]}", "$.or")
       ]
