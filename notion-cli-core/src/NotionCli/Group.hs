module NotionCli.Group (
    -- * Types
    Group (..),
    GroupMember (..),
    MemberKind (..),
    GroupMemberResourceType (..),
    memberResourceTypeToText,
    memberResourceTypeFromText,
    memberResourceTypeToAlias,

    -- * Database operations
    withGroupDb,
    dbFilePath,
    createGroup,
    CreateResult (..),
    deleteGroup,
    renameGroup,
    RenameGroupResult (..),
    listGroups,
    getGroup,
    addMember,
    AddMemberResult (..),
    removeMember,
    removeMemberByAlias,
    listMembers,
    countMembers,
    cacheResourceName,
    lookupResourceName,
    forgetResourceName,
) where

import NotionCli.Group.Db
import NotionCli.Group.Types
