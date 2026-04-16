module NotionCli.Commands.Group.Render (
    renderMemberRow,
) where

import Data.Text qualified as Text
import NotionCli.Group (GroupMemberResourceType, MemberKind (..), memberResourceTypeToText)
import NotionCli.Prelude
import NotionCli.Pretty (dim)

{- | Render a single group member row.

The resolved id is 'Nothing' when the member is an 'AliasRef' whose alias has
been deleted (so we have no id to display); the renderer substitutes the
sentinel @(alias 'KEY' missing)@ for the title field in that case. The cached
title is 'Nothing' when the resource has not yet been fetched; the renderer
substitutes a "name not cached" sentinel pointing the user at @ntn group
refresh@.
-}
renderMemberRow ::
    Int ->
    GroupMemberResourceType ->
    MemberKind ->
    Maybe Text ->
    Maybe Text ->
    Text
renderMemberRow position rt kind mResolvedId mCachedTitle =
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
    aliasMissing = case (mResolvedId, kind) of
        (Nothing, AliasRef _) -> True
        _ -> False
    titleField
        | aliasMissing
        , AliasRef k <- kind =
            dim ("(alias '" <> k <> "' missing)")
        | Just t <- mCachedTitle = t
        | otherwise = dim "(name not cached — run 'ntn group refresh NAME')"
    idField = case mResolvedId of
        Just rid -> dim (Text.take 12 rid <> "...")
        Nothing -> dim "(no id)"
    kindField = case kind of
        DirectId _ -> dim "(direct id)"
        AliasRef k -> dim ("(alias: " <> k <> ")")

padRight :: Int -> Text -> Text
padRight n t
    | Text.length t >= n = t
    | otherwise = t <> Text.replicate (n - Text.length t) " "
