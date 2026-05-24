let Schema =
      https://raw.githubusercontent.com/shinzui/mori-schema/a3c59033a08c2eaef2cfba4a3c99fc9c192ca6d7/package.dhall
        sha256:18258ef583580a897f4af3e7c86db0342afb42fb40efc535b217ba1089230141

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
        }
      , Schema.Package::{ name = "notion-cli-exe"
        , type = Schema.PackageType.Library
        , language = Schema.Language.Haskell
        , path = Some "./notion-cli-exe"
        , description = Some
            "CLI commands, FZF glue, and Notion HTTP client wiring for the ntn executable"
        , visibility = Schema.Visibility.Internal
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
        }
      ]
    , dependencies =
      [ "shinzui/notion-client", "pcapriotti/optparse-applicative" ]
    , standards = [ "shinzui/haskell-jitsurei" ]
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
    }
