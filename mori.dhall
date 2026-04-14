let Schema =
      https://raw.githubusercontent.com/shinzui/mori-schema/8415b4b8a746a84eecf982f0f1d7194368bf7b54/package.dhall
        sha256:d19ae156d6c357d982a1aea0f1b6ba1f01d76d2d848545b150db75ed4c39a8a9

let Dependency = Schema.Dependency

let DocRef = Schema.DocRef

let ApiSource = Schema.ApiSource

let ConfigItem = Schema.ConfigItem

in  { project =
      { name = "notion-cli"
      , namespace = "shinzui"
      , type = Schema.PackageType.Application
      , description = Some "CLI tool for interacting with the Notion API"
      , language = Schema.Language.Haskell
      , lifecycle = Schema.Lifecycle.Active
      , domains = [ "notion", "cli" ]
      , owners = [ "shinzui" ]
      , origin = Schema.Origin.Own
      }
    , repos =
      [ { name = "notion-cli"
        , github = Some "shinzui/notion-cli"
        , gitlab = None Text
        , git = None Text
        , localPath = None Text
        }
      ]
    , packages =
      [ { name = "notion-cli-core"
        , type = Schema.PackageType.Library
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-core"
        , description = Some
            "Shared core library (alias store, URL parsing, KDL config)"
        , lifecycle = None Schema.Lifecycle
        , visibility = Schema.Visibility.Internal
        , runtime = { deployable = False, exposesApi = False }
        , runtimeEnvironment = None Schema.RuntimeEnvironment
        , dependencies = [] : List Dependency
        , docs = [] : List DocRef
        , config = [] : List ConfigItem
        , apiSource = None ApiSource
        }
      , { name = "notion-cli-exe"
        , type = Schema.PackageType.Library
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-exe"
        , description = Some
            "CLI commands, FZF glue, and Notion HTTP client wiring for the ntn executable"
        , lifecycle = None Schema.Lifecycle
        , visibility = Schema.Visibility.Internal
        , runtime = { deployable = False, exposesApi = False }
        , runtimeEnvironment = None Schema.RuntimeEnvironment
        , dependencies = [] : List Dependency
        , docs = [] : List DocRef
        , config = [] : List ConfigItem
        , apiSource = None ApiSource
        }
      , { name = "ntn"
        , type = Schema.PackageType.Tool
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-exe"
        , description = Some "ntn executable"
        , lifecycle = None Schema.Lifecycle
        , visibility = Schema.Visibility.Public
        , runtime = { deployable = False, exposesApi = False }
        , runtimeEnvironment = None Schema.RuntimeEnvironment
        , dependencies = [] : List Dependency
        , docs = [] : List DocRef
        , config = [] : List ConfigItem
        , apiSource = None ApiSource
        }
      , { name = "notion-cli-test"
        , type = Schema.PackageType.Other "test-suite"
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-exe"
        , description = Some "Test suite for notion-cli"
        , lifecycle = None Schema.Lifecycle
        , visibility = Schema.Visibility.Internal
        , runtime = { deployable = False, exposesApi = False }
        , runtimeEnvironment = None Schema.RuntimeEnvironment
        , dependencies = [] : List Dependency
        , docs = [] : List DocRef
        , config = [] : List ConfigItem
        , apiSource = None ApiSource
        }
      ]
    , bundles = [] : List Schema.PackageBundle
    , dependencies =
      [ "shinzui/notion-client", "pcapriotti/optparse-applicative" ]
    , apis = [] : List Schema.Api
    , agents = [] : List Schema.AgentHint
    , skills = [] : List Schema.Skill
    , subagents = [] : List Schema.Subagent
    , standards = [ "shinzui/haskell-jitsurei" ]
    , docs =
      [ { key = "readme"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Project overview and usage"
        , location = Schema.DocLocation.LocalFile "README.md"
        }
      , { key = "help-pages"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Page commands reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/pages.md"
        }
      , { key = "help-databases"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Database commands reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/databases.md"
        }
      , { key = "help-aliases"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Alias system reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/aliases.md"
        }
      , { key = "help-config"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Configuration reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/config.md"
        }
      , { key = "help-filtering"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Advanced filtering and sorting guide"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/filtering.md"
        }
      , { key = "help-fzf"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Fzf integration guide"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/fzf.md"
        }
      , { key = "help-command-aliases"
        , kind = Schema.DocKind.Guide
        , audience = Schema.DocAudience.User
        , description = Some "Command aliases reference"
        , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/command-aliases.md"
        }
      ]
    }
