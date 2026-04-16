module NotionCli.Commands.Group.Handler (
    handleGroupCommand,
) where

import Control.Exception (SomeException, try)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Database.SQLite.Simple qualified
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.Databases (DatabaseObject (..))
import Notion.V1.Pages (PageObject (..))
import NotionCli.Alias (Alias (..), getAlias, looksLikeUUID, resourceTypeToText, withAliasDb)
import NotionCli.Commands.Group.Types
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Group (
    AddMemberResult (..),
    CreateResult (..),
    Group (..),
    GroupMember (..),
    GroupMemberResourceType (..),
    MemberKind (..),
    RenameGroupResult (..),
    addMember,
    cacheResourceName,
    countMembers,
    createGroup,
    deleteGroup,
    getGroup,
    listGroups,
    listMembers,
    lookupResourceName,
    memberResourceTypeToAlias,
    memberResourceTypeToText,
    removeMember,
    removeMemberByAlias,
    renameGroup,
    withGroupDb,
 )
import NotionCli.Prelude
import NotionCli.Pretty (bold, dim, sectionHeader)
import NotionCli.RichText (extractPageTitleFromProps, extractTitle)
import NotionCli.Url (extractIdFromUrl, looksLikeNotionUrl)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hPutStrLn, stderr)

handleGroupCommand :: FzfConfig -> ResolvedConfig -> Methods -> GroupCommand -> IO ()
handleGroupCommand _fzfConfig config methods = \case
    GroupCreate opts -> handleCreate config opts
    GroupDelete opts -> handleDelete config opts
    GroupList -> handleList config
    GroupShow opts -> handleShow config opts
    GroupRename opts -> handleRename config opts
    GroupAdd opts -> handleAdd config methods opts
    GroupRemove opts -> handleRemove config opts
    GroupRefresh opts -> handleRefresh config methods opts

handleCreate :: ResolvedConfig -> GroupCreateOpts -> IO ()
handleCreate config GroupCreateOpts{name, description} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    result <- withGroupDb dir $ \conn -> createGroup conn ws name description
    case result of
        CreateOk ->
            Text.putStrLn $
                "Group "
                    <> bold ("'" <> name <> "'")
                    <> " created in workspace "
                    <> bold ("'" <> ws <> "'")
                    <> "."
        CreateAlreadyExists -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack name
                    <> "' already exists in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)

handleDelete :: ResolvedConfig -> GroupDeleteOpts -> IO ()
handleDelete config GroupDeleteOpts{name} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    deleted <- withGroupDb dir $ \conn -> deleteGroup conn ws name
    if deleted
        then
            Text.putStrLn $
                "Group " <> bold ("'" <> name <> "'") <> " deleted."
        else do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack name
                    <> "' not found in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)

handleList :: ResolvedConfig -> IO ()
handleList config = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    rows <- withGroupDb dir $ \conn -> do
        gs <- listGroups conn ws
        traverse
            ( \g@Group{name = gName} -> do
                n <- countMembers conn ws gName
                pure (g, n)
            )
            gs
    if null rows
        then
            Text.putStrLn $
                "No groups defined for workspace " <> bold ("'" <> ws <> "'") <> "."
        else do
            sectionHeader $ "Groups for workspace '" <> ws <> "'"
            Text.putStrLn ""
            forM_ rows $ \(Group{name = gName, description}, count) ->
                Text.putStrLn $
                    "  "
                        <> bold gName
                        <> "  ("
                        <> Text.pack (show count)
                        <> " members)"
                        <> maybe "" (\d -> "  " <> dim d) description

handleRename :: ResolvedConfig -> GroupRenameOpts -> IO ()
handleRename config GroupRenameOpts{oldName, newName} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    result <- withGroupDb dir $ \conn -> renameGroup conn ws oldName newName
    case result of
        RenameGroupOk ->
            Text.putStrLn $
                "Group "
                    <> bold ("'" <> oldName <> "'")
                    <> " renamed to "
                    <> bold ("'" <> newName <> "'")
                    <> "."
        RenameGroupOldMissing -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack oldName
                    <> "' not found in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)
        RenameGroupNewExists -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack newName
                    <> "' already exists in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)

handleAdd :: ResolvedConfig -> Methods -> GroupAddOpts -> IO ()
handleAdd config methods GroupAddOpts{name, resourceRef, skipValidation} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
        (resType, rawInput) = case resourceRef of
            GroupPageRef r -> (GroupPage, r)
            GroupDatabaseRef r -> (GroupDatabase, r)
    kind <- classifyInput dir ws resType rawInput
    case kind of
        DirectId resId -> do
            when (not skipValidation) $ do
                title <- validateAndFetchTitle methods resType resId
                withGroupDb dir $ \conn -> cacheResourceName conn ws resType resId title
            insertMember dir ws name resType kind
        AliasRef _ ->
            insertMember dir ws name resType kind

insertMember :: FilePath -> Text -> Text -> GroupMemberResourceType -> MemberKind -> IO ()
insertMember dir ws gName resType kind = do
    result <- withGroupDb dir $ \conn -> addMember conn ws gName resType kind
    case result of
        AddOk pos -> do
            let kindLabel = case kind of
                    DirectId i -> "id " <> dim (Text.take 12 i <> "...")
                    AliasRef k -> "alias " <> bold ("'" <> k <> "'")
            Text.putStrLn $
                "Added member #"
                    <> Text.pack (show pos)
                    <> " to group "
                    <> bold ("'" <> gName <> "'")
                    <> " ("
                    <> memberResourceTypeToText resType
                    <> " "
                    <> kindLabel
                    <> ")."
        AddGroupMissing -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack gName
                    <> "' not found in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)
        AddDuplicateMember -> do
            hPutStrLn stderr $
                "Error: That member is already in group '" <> Text.unpack gName <> "'."
            exitWith (ExitFailure 1)

{- | Classify a user-supplied resource reference into a 'MemberKind'.

The rules are: a string that looks like a UUID (hyphenated or 32-hex) is a
direct id; a Notion share URL has its id extracted; otherwise the input is
treated as an alias key, which must exist in this workspace and point at the
same resource type as the flag (--page vs --database).
-}
classifyInput ::
    FilePath ->
    Text ->
    GroupMemberResourceType ->
    Text ->
    IO MemberKind
classifyInput dir ws resType raw
    | looksLikeUUID raw = pure (DirectId (normalizeId raw))
    | looksLikeNotionUrl raw =
        case extractIdFromUrl raw of
            Just rid -> pure (DirectId rid)
            Nothing -> do
                hPutStrLn stderr $
                    "Error: Could not extract an ID from URL: " <> Text.unpack raw
                exitWith (ExitFailure 1)
    | otherwise = do
        mAlias <- withAliasDb dir $ \conn -> getAlias conn ws raw
        case mAlias of
            Nothing -> do
                hPutStrLn stderr $
                    "Error: '"
                        <> Text.unpack raw
                        <> "' is not a UUID, share URL, or known alias in workspace '"
                        <> Text.unpack ws
                        <> "'.\n  Hint: create the alias first with 'ntn alias set "
                        <> Text.unpack raw
                        <> " --"
                        <> Text.unpack (memberResourceTypeToText resType)
                        <> " <ID>'."
                exitWith (ExitFailure 1)
            Just Alias{resourceType = aliasType} ->
                let expected = memberResourceTypeToAlias resType
                 in if aliasType == expected
                        then pure (AliasRef raw)
                        else do
                            hPutStrLn stderr $
                                "Error: Alias '"
                                    <> Text.unpack raw
                                    <> "' points to a "
                                    <> Text.unpack (resourceTypeToText aliasType)
                                    <> ", but a "
                                    <> Text.unpack (memberResourceTypeToText resType)
                                    <> " was expected."
                            exitWith (ExitFailure 1)
  where
    normalizeId t
        | Text.length t == 32 = t
        | otherwise = Text.filter (/= '-') t

{- | Fetch a page or database by id and return its display title. On any failure
(404, auth, network), exit with a precise error.
-}
validateAndFetchTitle :: Methods -> GroupMemberResourceType -> Text -> IO Text
validateAndFetchTitle methods resType resId = do
    result <- try @SomeException fetchTitle
    case result of
        Right title -> pure title
        Left err -> do
            hPutStrLn stderr $
                "Error: Notion rejected the "
                    <> Text.unpack (memberResourceTypeToText resType)
                    <> " lookup for '"
                    <> Text.unpack resId
                    <> "'."
            hPutStrLn stderr $ "  " <> show err
            hPutStrLn stderr "Member was not added. Use --no-validate to skip this check."
            exitWith (ExitFailure 1)
  where
    uuid = UUID resId
    fetchTitle = case resType of
        GroupPage -> do
            PageObject{properties = props} <- retrievePage methods uuid
            pure (extractPageTitleFromProps props)
        GroupDatabase -> do
            DatabaseObject{title = dbTitle} <- retrieveDatabase methods uuid
            pure (extractTitle dbTitle)

handleRemove :: ResolvedConfig -> GroupRemoveOpts -> IO ()
handleRemove config GroupRemoveOpts{name, target} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    case target of
        RemoveByPosition pos -> do
            removed <- withGroupDb dir $ \conn -> removeMember conn ws name pos
            if removed
                then
                    Text.putStrLn $
                        "Removed member #"
                            <> Text.pack (show pos)
                            <> " from group "
                            <> bold ("'" <> name <> "'")
                            <> "."
                else do
                    hPutStrLn stderr $
                        "Error: No member at position "
                            <> show pos
                            <> " in group '"
                            <> Text.unpack name
                            <> "'."
                    exitWith (ExitFailure 1)
        RemoveByAliasKey aliasKey -> do
            removed <- withGroupDb dir $ \conn -> removeMemberByAlias conn ws name aliasKey
            if removed
                then
                    Text.putStrLn $
                        "Removed alias member "
                            <> bold ("'" <> aliasKey <> "'")
                            <> " from group "
                            <> bold ("'" <> name <> "'")
                            <> "."
                else do
                    hPutStrLn stderr $
                        "Error: No alias member '"
                            <> Text.unpack aliasKey
                            <> "' in group '"
                            <> Text.unpack name
                            <> "'."
                    exitWith (ExitFailure 1)

{- | Result of resolving a single member to its displayable id and cached title.

`resolvedId` is 'Nothing' only when the member is an 'AliasRef' whose alias
has been deleted. `cachedTitle` is 'Nothing' when the resource has not been
fetched and cached yet.
-}
data ResolvedMember = ResolvedMember
    { rmMember :: !GroupMember
    , rmResolvedId :: !(Maybe Text)
    , rmCachedTitle :: !(Maybe Text)
    , rmAliasMissing :: !Bool
    }

resolveMember ::
    Database.SQLite.Simple.Connection ->
    FilePath ->
    Text ->
    GroupMember ->
    IO ResolvedMember
resolveMember groupConn dir ws m@GroupMember{kind, resourceType = rt} = case kind of
    DirectId rid -> do
        cached <- lookupResourceName groupConn ws rt rid
        pure
            ResolvedMember
                { rmMember = m
                , rmResolvedId = Just rid
                , rmCachedTitle = cached
                , rmAliasMissing = False
                }
    AliasRef aliasKey -> do
        mAlias <- withAliasDb dir $ \aconn -> getAlias aconn ws aliasKey
        case mAlias of
            Nothing ->
                pure
                    ResolvedMember
                        { rmMember = m
                        , rmResolvedId = Nothing
                        , rmCachedTitle = Nothing
                        , rmAliasMissing = True
                        }
            Just Alias{resourceId = rid} -> do
                cached <- lookupResourceName groupConn ws rt rid
                pure
                    ResolvedMember
                        { rmMember = m
                        , rmResolvedId = Just rid
                        , rmCachedTitle = cached
                        , rmAliasMissing = False
                        }

handleShow :: ResolvedConfig -> GroupShowOpts -> IO ()
handleShow config GroupShowOpts{name = gName} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    (mGroup, members) <- withGroupDb dir $ \conn -> do
        g <- getGroup conn ws gName
        ms <- listMembers conn ws gName
        pure (g, ms)
    case mGroup of
        Nothing -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack gName
                    <> "' not found in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)
        Just Group{description} -> do
            resolved <- withGroupDb dir $ \conn ->
                traverse (resolveMember conn dir ws) members
            let count = length members
            Text.putStrLn $
                bold "Group: "
                    <> bold gName
                    <> "   ("
                    <> Text.pack (show count)
                    <> " members)"
            forM_ description $ \d -> Text.putStrLn $ "Description: " <> d
            Text.putStrLn ""
            forM_ resolved $ \rm -> Text.putStrLn (renderMemberRow rm)

renderMemberRow :: ResolvedMember -> Text
renderMemberRow ResolvedMember{rmMember = GroupMember{position, resourceType = rt, kind}, rmResolvedId, rmCachedTitle, rmAliasMissing} =
    "  "
        <> Text.pack (show position)
        <> ". "
        <> padRight 9 (memberResourceTypeToText rt)
        <> "  "
        <> titleField
        <> "  "
        <> idField
        <> "   "
        <> kindField
  where
    titleField
        | rmAliasMissing
        , AliasRef k <- kind =
            dim ("(alias '" <> k <> "' missing)")
        | Just t <- rmCachedTitle = t
        | otherwise = dim "(name not cached — run 'ntn group refresh NAME')"
    idField = case rmResolvedId of
        Just rid -> dim (Text.take 12 rid <> "...")
        Nothing -> dim "(no id)"
    kindField = case kind of
        DirectId _ -> dim "(direct id)"
        AliasRef k -> dim ("(alias: " <> k <> ")")

padRight :: Int -> Text -> Text
padRight n t
    | Text.length t >= n = t
    | otherwise = t <> Text.replicate (n - Text.length t) " "

handleRefresh :: ResolvedConfig -> Methods -> GroupRefreshOpts -> IO ()
handleRefresh config methods GroupRefreshOpts{name = gName} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    (mGroup, members) <- withGroupDb dir $ \conn -> do
        g <- getGroup conn ws gName
        ms <- listMembers conn ws gName
        pure (g, ms)
    case mGroup of
        Nothing -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack gName
                    <> "' not found in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)
        Just _ -> do
            resolved <- withGroupDb dir $ \conn ->
                traverse (resolveMember conn dir ws) members
            refreshed <- foldRefresh dir ws methods resolved
            Text.putStrLn $
                "Refreshed "
                    <> Text.pack (show refreshed)
                    <> " member title(s) in group "
                    <> bold ("'" <> gName <> "'")
                    <> "."

foldRefresh :: FilePath -> Text -> Methods -> [ResolvedMember] -> IO Int
foldRefresh dir ws methods = go 0
  where
    go !n [] = pure n
    go !n (rm : rest) = case rm of
        ResolvedMember{rmAliasMissing = True} -> go n rest
        ResolvedMember{rmResolvedId = Nothing} -> go n rest
        ResolvedMember
            { rmMember = GroupMember{resourceType = rt, kind}
            , rmResolvedId = Just rid
            } -> do
                title <- validateAndFetchTitle methods rt rid
                withGroupDb dir $ \conn -> cacheResourceName conn ws rt rid title
                let label = case kind of
                        DirectId _ -> dim (Text.take 12 rid <> "...")
                        AliasRef k -> bold ("'" <> k <> "'") <> " -> " <> dim (Text.take 12 rid <> "...")
                Text.putStrLn $
                    "  refreshed "
                        <> memberResourceTypeToText rt
                        <> " "
                        <> label
                        <> "  ("
                        <> title
                        <> ")"
                go (n + 1) rest
