module NotionCli.Commands.DataSource.PropertyUpdateTest
  ( tests,
  )
where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Vector qualified as Vector
import Notion.V1.Properties
  ( OptionTarget (..),
    OptionUpdate (..),
    PropertySchema (..),
    PropertyUpdate (..),
    SelectColor (..),
  )
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "DataSource.PropertyUpdate"
    [ testCase "remove encodes as null" $
        Aeson.toJSON RemoveProperty @?= Aeson.Null,
      testCase "rename sends only the new name" $
        Aeson.toJSON (RenameProperty "Renamed")
          @?= Aeson.object ["name" .= ("Renamed" :: String)],
      testCase "add sends a full schema" $
        Aeson.toJSON (SetPropertySchema (CheckboxSchema "checkbox-id" "" Nothing))
          @?= Aeson.object
            [ "id" .= ("checkbox-id" :: String),
              "name" .= ("" :: String),
              "type" .= ("checkbox" :: String),
              "checkbox" .= Aeson.object []
            ],
      testCase "option update preserves id, name, color, and description" $
        Aeson.toJSON
          UpdateSelectOptions
            { newName = Nothing,
              optionUpdates =
                Vector.singleton
                  OptionUpdate
                    { target = OptionWithId "option-id" (Just "Renamed"),
                      color = Just Blue,
                      description = Just "kept"
                    }
            }
          @?= Aeson.object
            [ "select"
                .= Aeson.object
                  [ "options"
                      .= [ Aeson.object
                             [ "id" .= ("option-id" :: String),
                               "name" .= ("Renamed" :: String),
                               "color" .= ("blue" :: String),
                               "description" .= ("kept" :: String)
                             ]
                         ]
                  ]
            ]
    ]
