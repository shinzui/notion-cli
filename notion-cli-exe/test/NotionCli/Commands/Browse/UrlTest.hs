module NotionCli.Commands.Browse.UrlTest (tests) where

import NotionCli.Commands.Browse.Url (buildNotionUrl)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
    testGroup
        "Browse.buildNotionUrl"
        [ testCase "uses notion:// scheme and strips hyphens" $
            buildNotionUrl "33299d8a-8dd8-8145-99ba-f6670eaf100d"
                @?= "notion://www.notion.so/33299d8a8dd8814599baf6670eaf100d"
        , testCase "leaves already-stripped UUID unchanged" $
            buildNotionUrl "33299d8a8dd8814599baf6670eaf100d"
                @?= "notion://www.notion.so/33299d8a8dd8814599baf6670eaf100d"
        , testCase "preserves uppercase hex" $
            buildNotionUrl "33299D8A-8DD8-8145-99BA-F6670EAF100D"
                @?= "notion://www.notion.so/33299D8A8DD8814599BAF6670EAF100D"
        ]
