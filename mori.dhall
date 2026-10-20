let Schema =
      https://raw.githubusercontent.com/shinzui/mori-schema/3522f4a51181d73c9c90fc27a7c0838bd29ae95f/package.dhall
        sha256:dcb19e2312e790bad14e622cc98a1281cd2298c5b564a2f0d0534d3c718d8803

in  Schema.Project::{ project =
      Schema.ProjectIdentity::{ name = "notion-cli"
      , namespace = "shinzui"
      , type = Schema.PackageType.Application
      , description = Some "CLI tool for interacting with the Notion API"
      , language = Schema.Language.Haskell
      , lifecycle = Schema.Lifecycle.Active
      , domains = [ "notion", "cli" ]
      , owners = [ "shinzui" ]
      }
    , repos =
      [ Schema.Repo::{ name = "notion-cli"
        , github = Some "shinzui/notion-cli"
        }
      ]
    , packages =
      [ Schema.Package::{ name = "notion-cli-core"
        , type = Schema.PackageType.Library
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-core"
        , description = Some
            "Shared core library (alias store, URL parsing, KDL config)"
        , visibility = Schema.Visibility.Internal
        , dependencies =
          [ Schema.Dependency.ByName "haskell/aeson:aeson"
          , Schema.Dependency.ByName "shinzui/cmark-gfm-hs:cmark-gfm"
          , Schema.Dependency.WithAugmentation
              { name = "brandonchinn178/kdl-hs"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=1.0 && <1.1"
              }
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/notion-client:notion-client"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.10 && <0.11"
              }
          ]
        }
      , Schema.Package::{ name = "notion-cli-exe"
        , type = Schema.PackageType.Library
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-exe"
        , description = Some
            "CLI commands, FZF glue, and Notion HTTP client wiring for the ntn executable"
        , visibility = Schema.Visibility.Internal
        , dependencies =
          [ Schema.Dependency.ByName "haskell/aeson:aeson"
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/baikai:baikai"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.7 && <0.8"
              }
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/baikai:baikai-claude"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.7 && <0.8"
              }
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/baikai:baikai-openai"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.7 && <0.8"
              }
          , Schema.Dependency.ByName "effectful/effectful:effectful"
          , Schema.Dependency.ByName "effectful/effectful:effectful-core"
          , Schema.Dependency.ByName "ekmett/lens:lens"
          , Schema.Dependency.ByName "ekmett/lens:generic-lens"
          , Schema.Dependency.WithAugmentation
              { name = "brandonchinn178/kdl-hs"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=1.0 && <1.1"
              }
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/notion-client:notion-client"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.10 && <0.11"
              }
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/notion-client:notion-client-effectful"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.4 && <0.5"
              }
          , Schema.Dependency.ByName "pcapriotti/optparse-applicative"
          ]
        }
      , Schema.Package::{ name = "ntn"
        , type = Schema.PackageType.Tool
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-exe"
        , description = Some "ntn executable"
        }
      , Schema.Package::{ name = "notion-cli-test"
        , type = Schema.PackageType.Other "test-suite"
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-exe"
        , description = Some "Test suite for notion-cli"
        , visibility = Schema.Visibility.Internal
        , dependencies =
          [ Schema.Dependency.ByName "haskell/aeson:aeson"
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/baikai:baikai"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.7 && <0.8"
              }
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/baikai:baikai-claude"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.7 && <0.8"
              }
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/baikai:baikai-openai"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.7 && <0.8"
              }
          , Schema.Dependency.WithAugmentation
              { name = "shinzui/notion-client:notion-client"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Regular
              , versionConstraint = Some ">=0.10 && <0.11"
              }
          , Schema.Dependency.ByName "pcapriotti/optparse-applicative"
          , Schema.Dependency.WithAugmentation
              { name = "UnkindPartition/tasty:tasty"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Test
              , versionConstraint = None Text
              }
          , Schema.Dependency.WithAugmentation
              { name = "UnkindPartition/tasty:tasty-hunit"
              , extraDocs = [] : List Schema.DocRef.Type
              , localPathOverride = None Text
              , kind = Some Schema.DependencyKind.ThirdParty
              , source = Some Schema.DependencySource.Hackage
              , scope = Some Schema.DependencyScope.Test
              , versionConstraint = None Text
              }
          ]
        }
      ]
    , dependencies =
      [ "shinzui/notion-client:notion-client"
      , "shinzui/notion-client:notion-client-effectful"
      , "shinzui/baikai:baikai"
      , "shinzui/baikai:baikai-claude"
      , "shinzui/baikai:baikai-openai"
      , "brandonchinn178/kdl-hs"
      , "pcapriotti/optparse-applicative"
      , "haskell/aeson:aeson"
      , "shinzui/cmark-gfm-hs:cmark-gfm"
      , "effectful/effectful:effectful"
      , "effectful/effectful:effectful-core"
      , "ekmett/lens:lens"
      , "ekmett/lens:generic-lens"
      , "UnkindPartition/tasty:tasty"
      , "UnkindPartition/tasty:tasty-hunit"
      ]
    , dependencyRefs =
      [ Schema.MoriRef::{ namespace = "shinzui"
        , name = "notion-client"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "notion-client"
        }
      , Schema.MoriRef::{ namespace = "shinzui"
        , name = "notion-client"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "notion-client-effectful"
        }
      , Schema.MoriRef::{ namespace = "shinzui"
        , name = "baikai"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "baikai"
        }
      , Schema.MoriRef::{ namespace = "shinzui"
        , name = "baikai"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "baikai-claude"
        }
      , Schema.MoriRef::{ namespace = "shinzui"
        , name = "baikai"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "baikai-openai"
        }
      , Schema.MoriRef::{ namespace = "brandonchinn178", name = "kdl-hs" }
      , Schema.MoriRef::{ namespace = "pcapriotti", name = "optparse-applicative" }
      , Schema.MoriRef::{ namespace = "haskell"
        , name = "aeson"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "aeson"
        }
      , Schema.MoriRef::{ namespace = "shinzui"
        , name = "cmark-gfm-hs"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "cmark-gfm"
        }
      , Schema.MoriRef::{ namespace = "effectful"
        , name = "effectful"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "effectful"
        }
      , Schema.MoriRef::{ namespace = "effectful"
        , name = "effectful"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "effectful-core"
        }
      , Schema.MoriRef::{ namespace = "ekmett"
        , name = "lens"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "lens"
        }
      , Schema.MoriRef::{ namespace = "ekmett"
        , name = "lens"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "generic-lens"
        }
      , Schema.MoriRef::{ namespace = "UnkindPartition"
        , name = "tasty"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "tasty"
        }
      , Schema.MoriRef::{ namespace = "UnkindPartition"
        , name = "tasty"
        , kind = Some Schema.MoriArtifactKind.Package
        , key = Some "tasty-hunit"
        }
      ]
    , standards = [ "shinzui/haskell-jitsurei" ]
    , standardRefs =
      [ Schema.MoriRef::{ namespace = "shinzui", name = "haskell-jitsurei" } ]
    , docs =
      [ Schema.DocRef::{ key = "readme"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Project overview and usage"
        , location = Schema.DocLocation.LocalFile "README.md"
        }
      , Schema.DocRef::{ key = "help-pages"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Page commands reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/pages.md"
        }
      , Schema.DocRef::{ key = "help-databases"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Database commands reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/databases.md"
        }
      , Schema.DocRef::{ key = "help-aliases"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Alias system reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/aliases.md"
        }
      , Schema.DocRef::{ key = "help-browse"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Browse command reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/browse.md"
        }
      , Schema.DocRef::{ key = "help-config"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Configuration reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/config.md"
        }
      , Schema.DocRef::{ key = "help-filtering"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Advanced filtering and sorting guide"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/filtering.md"
        }
      , Schema.DocRef::{ key = "help-fzf"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Fzf integration guide"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/fzf.md"
        }
      , Schema.DocRef::{ key = "help-groups"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Groups of pages and databases reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/groups.md"
        }
      , Schema.DocRef::{ key = "help-command-aliases"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Command aliases reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/command-aliases.md"
        }
      ]
    , okfBundles =
      [ Schema.OkfBundle::{
        , name = "bug-reports"
        , path = "docs/bug-reports"
        , profileBinding = Some
            ( Schema.ProfileBinding.Published
                Schema.PinnedImport::{
                , publisher = "shinzui/okf-profiles"
                , publisherRef = Some Schema.MoriRef::{ namespace = "shinzui", name = "okf-profiles" }
                , export = Some "coordination.bugReports"
                , version = Some "v0.15.0"
                , pin = Some
                    "sha256:e1e7eaac9d08fd3409fe0d19057dba5634a4186733ccbf28323e9aa2a2512dc0"
                }
            )
        , okfVersion = "0.2"
        , description = Some
            "Defects in behavior ntn already provides, one reproduction per report"
        }
      , Schema.OkfBundle::{
        , name = "improvement-requests"
        , path = "docs/improvement-requests"
        , profileBinding = Some
            ( Schema.ProfileBinding.Published
                Schema.PinnedImport::{
                , publisher = "shinzui/okf-profiles"
                , publisherRef = Some Schema.MoriRef::{ namespace = "shinzui", name = "okf-profiles" }
                , export = Some "coordination.improvementRequests"
                , version = Some "v0.15.0"
                , pin = Some
                    "sha256:e1e7eaac9d08fd3409fe0d19057dba5634a4186733ccbf28323e9aa2a2512dc0"
                }
            )
        , okfVersion = "0.2"
        , description = Some
            "Cross-repository improvement requests owned by notion-cli"
        }
      ]
    }
