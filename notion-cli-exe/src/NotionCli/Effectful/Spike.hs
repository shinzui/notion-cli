{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE TypeOperators #-}

{- | SPIKE. Do not depend on this module.

Throwaway prototype validating the shape of an @effectful@-based
wrapper around 'Notion.V1.Methods'. Will be deleted once
@notion-client-effectful@ lands — see
@docs\/plans\/42-notion-client-effectful-wrapper.md@.
-}
module NotionCli.Effectful.Spike (
    Notion,
    retrieveMyUser,
    retrievePage,
    search,
    runNotion,
) where

import Control.Exception qualified as Exception
import Data.Aeson (Value)
import Effectful (Dispatch (..), DispatchOf, Eff, Effect, IOE, liftIO, (:>))
import Effectful.Dispatch.Dynamic (interpret, send)
import Effectful.Error.Static (Error, throwError)
import Notion.V1 (Methods)
import Notion.V1 qualified as Notion
import Notion.V1.Error (NotionError)
import Notion.V1.ListOf (ListOf)
import Notion.V1.Pages (PageID, PageObject)
import Notion.V1.Search (SearchRequest)
import Notion.V1.Users (UserObject)

data Notion :: Effect where
    RetrieveMyUser :: Notion m UserObject
    RetrievePage :: PageID -> Notion m PageObject
    Search :: SearchRequest -> Notion m (ListOf Value)

type instance DispatchOf Notion = 'Dynamic

retrieveMyUser :: (Notion :> es) => Eff es UserObject
retrieveMyUser = send RetrieveMyUser

retrievePage :: (Notion :> es) => PageID -> Eff es PageObject
retrievePage = send . RetrievePage

search :: (Notion :> es) => SearchRequest -> Eff es (ListOf Value)
search = send . Search

runNotion ::
    (IOE :> es, Error NotionError :> es) =>
    Methods ->
    Eff (Notion : es) a ->
    Eff es a
runNotion methods = interpret $ \_ -> \case
    RetrieveMyUser -> runIO (Notion.retrieveMyUser methods)
    RetrievePage pid -> runIO (Notion.retrievePage methods pid)
    Search req -> runIO (Notion.search methods req)
  where
    runIO :: (IOE :> es, Error NotionError :> es) => IO a -> Eff es a
    runIO action = do
        result <- liftIO (Exception.try action)
        case result of
            Left (ne :: NotionError) -> throwError ne
            Right a -> pure a
