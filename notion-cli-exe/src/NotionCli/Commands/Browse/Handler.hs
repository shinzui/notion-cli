module NotionCli.Commands.Browse.Handler (
    handleBrowseCommand,
) where

import Data.Text qualified as Text
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Browse.Types (BrowseCommand (..), BrowseOpts (..))
import NotionCli.Commands.Browse.Url (buildPageUrl)
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import NotionCli.Prelude
import System.Info (os)
import System.Process (callProcess)

handleBrowseCommand :: FzfConfig -> ResolvedConfig -> BrowseCommand -> IO ()
handleBrowseCommand fzfConfig config (Browse BrowseOpts{pageRef}) = do
    let ResolvedConfig{dataDir, workspaceName = ws} = config
    resolvedId <- resolveWithFzf fzfConfig dataDir ws (Just PageResource) pageRef
    openInBrowser (buildPageUrl resolvedId)

openInBrowser :: Text -> IO ()
openInBrowser url = callProcess cmd args
  where
    (cmd, args) = case os of
        "darwin" -> ("open", [Text.unpack url])
        "mingw32" -> ("cmd", ["/c", "start", "", Text.unpack url])
        _ -> ("xdg-open", [Text.unpack url])
