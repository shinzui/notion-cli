module NotionCli.CodeLanguage
  ( parseCodeLanguage,
    renderCodeLanguage,
  )
where

import Data.Aeson (Result (..), ToJSON (toJSON), Value (..), fromJSON)
import Data.Text (Text)
import Data.Text qualified as Text
import Notion.V1.BlockContent (CodeLanguage (..))

-- | Parse a Notion code-language label. Common Markdown aliases are
-- normalized, while unfamiliar non-empty labels are preserved by the
-- dependency's 'OtherLanguage' constructor.
parseCodeLanguage :: Text -> CodeLanguage
parseCodeLanguage raw
  | Text.null token = PlainText
  | otherwise = case fromJSON (String (canonical token)) of
      Success language -> language
      Error _ -> OtherLanguage token
  where
    token = Text.toLower (Text.strip raw)
    canonical = \case
      "cpp" -> "c++"
      "cs" -> "c#"
      "csharp" -> "c#"
      "clj" -> "clojure"
      "coffee" -> "coffeescript"
      "dockerfile" -> "docker"
      "ex" -> "elixir"
      "exs" -> "elixir"
      "erl" -> "erlang"
      "fs" -> "f#"
      "fsharp" -> "f#"
      "golang" -> "go"
      "hs" -> "haskell"
      "js" -> "javascript"
      "kt" -> "kotlin"
      "tex" -> "latex"
      "make" -> "makefile"
      "md" -> "markdown"
      "objectivec" -> "objective-c"
      "objc" -> "objective-c"
      "ml" -> "ocaml"
      "pl" -> "perl"
      "plaintext" -> "plain text"
      "text" -> "plain text"
      "txt" -> "plain text"
      "ps" -> "powershell"
      "ps1" -> "powershell"
      "proto" -> "protobuf"
      "py" -> "python"
      "rb" -> "ruby"
      "rs" -> "rust"
      "sh" -> "shell"
      "zsh" -> "shell"
      "ts" -> "typescript"
      "tsx" -> "typescript"
      "vbnet" -> "vb.net"
      "vb" -> "visual basic"
      "wasm" -> "webassembly"
      "yml" -> "yaml"
      other -> other

-- | Render the canonical wire spelling used by notion-client.
renderCodeLanguage :: CodeLanguage -> Text
renderCodeLanguage language = case toJSON language of
  String label -> label
  _ -> "plain text"
