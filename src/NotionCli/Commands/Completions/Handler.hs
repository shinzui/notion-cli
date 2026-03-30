module NotionCli.Commands.Completions.Handler (
    handleCompletionsCommand,
    generateBashCompletion,
    generateZshCompletion,
    generateFishCompletion,
) where

import Data.Text qualified as T
import Data.Text.IO qualified as TIO
import NotionCli.Commands.Completions.Types (CompletionsCommand (..))
import NotionCli.Prelude

handleCompletionsCommand :: CompletionsCommand -> IO ()
handleCompletionsCommand = \case
    CompletionsBash -> TIO.putStrLn generateBashCompletion
    CompletionsZsh -> TIO.putStrLn generateZshCompletion
    CompletionsFish -> TIO.putStrLn generateFishCompletion

generateBashCompletion :: Text
generateBashCompletion =
    T.unlines
        [ "_notion_cli_completions() {"
        , "    local CMDLINE"
        , "    local IFS=$'\\n'"
        , "    CMDLINE=(--bash-completion-index $COMP_CWORD)"
        , ""
        , "    for arg in ${COMP_WORDS[@]}; do"
        , "        CMDLINE=(${CMDLINE[@]} --bash-completion-word \"$arg\")"
        , "    done"
        , ""
        , "    COMPREPLY=( $(notion-cli \"${CMDLINE[@]}\" 2>/dev/null) )"
        , "}"
        , ""
        , "complete -o filenames -F _notion_cli_completions notion-cli"
        ]

generateZshCompletion :: Text
generateZshCompletion =
    T.unlines
        [ "#compdef notion-cli"
        , ""
        , "_notion_cli() {"
        , "    local -a completions"
        , "    local CMDLINE"
        , "    local IFS=$'\\n'"
        , ""
        , "    CMDLINE=(--bash-completion-enriched --bash-completion-index $((CURRENT - 1)))"
        , ""
        , "    for arg in ${words[@]}; do"
        , "        CMDLINE=(${CMDLINE[@]} --bash-completion-word \"$arg\")"
        , "    done"
        , ""
        , "    local line"
        , "    for line in $(notion-cli \"${CMDLINE[@]}\" 2>/dev/null); do"
        , "        local word=${line%%$'\\t'*}"
        , "        local desc=${line#*$'\\t'}"
        , "        if [[ \"$word\" != \"$desc\" ]]; then"
        , "            completions+=(\"${word//:/\\\\:}:${desc}\")"
        , "        else"
        , "            completions+=(\"$word\")"
        , "        fi"
        , "    done"
        , ""
        , "    if [[ ${#completions[@]} -gt 0 ]]; then"
        , "        _describe 'notion-cli' completions"
        , "    fi"
        , "}"
        , ""
        , "_notion_cli"
        ]

generateFishCompletion :: Text
generateFishCompletion =
    T.unlines
        [ "# Disable file completion by default"
        , "complete -c notion-cli -f"
        , ""
        , "function __notion_cli_complete"
        , "    set -l tokens (commandline -cop)"
        , "    set -l current (commandline -ct)"
        , "    set -l index (count $tokens)"
        , ""
        , "    set -l args --bash-completion-enriched --bash-completion-index $index"
        , "    for token in $tokens"
        , "        set args $args --bash-completion-word $token"
        , "    end"
        , "    set args $args --bash-completion-word \"$current\""
        , ""
        , "    for line in (notion-cli $args 2>/dev/null)"
        , "        # Split on tab: word<TAB>description"
        , "        set -l parts (string split \\t -- $line)"
        , "        if test (count $parts) -ge 2"
        , "            printf '%s\\t%s\\n' $parts[1] $parts[2]"
        , "        else"
        , "            echo $line"
        , "        end"
        , "    end"
        , "end"
        , ""
        , "complete -c notion-cli -a '(__notion_cli_complete)'"
        ]
