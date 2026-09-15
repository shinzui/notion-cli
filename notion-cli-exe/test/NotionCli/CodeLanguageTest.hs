module NotionCli.CodeLanguageTest
  ( tests,
  )
where

import Notion.V1.BlockContent (CodeLanguage (..))
import NotionCli.CodeLanguage (parseCodeLanguage, renderCodeLanguage)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "CodeLanguage"
    [ testCase "every named 0.8 language round-trips" $
        mapM_ (\language -> parseCodeLanguage (renderCodeLanguage language) @?= language) namedLanguages,
      testCase "common aliases remain accepted" $ do
        parseCodeLanguage "hs" @?= Haskell
        parseCodeLanguage "cpp" @?= Cpp
        parseCodeLanguage "tsx" @?= TypeScript,
      testCase "unknown labels round-trip losslessly" $ do
        parseCodeLanguage "dogescript" @?= OtherLanguage "dogescript"
        renderCodeLanguage (OtherLanguage "future-lang") @?= "future-lang"
    ]

namedLanguages :: [CodeLanguage]
namedLanguages =
  [ Abap,
    Abc,
    Agda,
    Arduino,
    AsciiArt,
    Assembly,
    Bash,
    Basic,
    Bnf,
    C,
    Clojure,
    CoffeeScript,
    Coq,
    Cpp,
    CSharp,
    Css,
    Dart,
    Dhall,
    Diff,
    Docker,
    Ebnf,
    Elixir,
    Elm,
    Erlang,
    Flow,
    Fortran,
    FSharp,
    Gherkin,
    Glsl,
    Go,
    GraphQL,
    Groovy,
    Haskell,
    Hcl,
    Html,
    Idris,
    Java,
    JavaScript,
    Json,
    Julia,
    Kotlin,
    LaTeX,
    Less,
    Lisp,
    LiveScript,
    LlvmIr,
    Lua,
    Makefile,
    Markdown,
    Markup,
    Mathematica,
    Matlab,
    Mermaid,
    Nix,
    NotionFormula,
    ObjectiveC,
    OCaml,
    Pascal,
    Perl,
    Php,
    PlainText,
    PowerShell,
    Prolog,
    Protobuf,
    PureScript,
    Python,
    R,
    Racket,
    Reason,
    Ruby,
    Rust,
    Sass,
    Scala,
    Scheme,
    Scss,
    Shell,
    Smalltalk,
    Solidity,
    Sql,
    Swift,
    Toml,
    TypeScript,
    VbNet,
    Verilog,
    Vhdl,
    VisualBasic,
    WebAssembly,
    Xml,
    Yaml,
    JavaCCppCSharp
  ]
