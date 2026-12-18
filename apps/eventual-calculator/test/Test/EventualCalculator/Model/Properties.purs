module Test.EventualCalculator.Model.Properties (spec) where

import Prelude

import Data.Array (scanl)
import Data.Foldable (all, foldl)
import Data.Int (toNumber)
import Effect.Class (liftEffect)
import EventualCalculator.Model as M
import Test.QuickCheck (Result, quickCheckGen', (<?>))
import Test.QuickCheck.Gen (Gen, chooseInt, vectorOf)
import Test.Spec (Spec, describe, it)

-- Each generated history contains up to 80 writes, reads and synchronizations.
-- Finite integer operands keep these tests focused on replication semantics.
data Command = Write Int | Read Int | Sync Int

instance Show Command where
  show (Write value) = "Write " <> show value
  show (Read replica) = "Read " <> show replica
  show (Sync replica) = "Sync " <> show replica

replicaId :: Int -> M.ReplicaId
replicaId 0 = M.Tokyo
replicaId 1 = M.Osaka
replicaId _ = M.Nagoya

command :: Gen Command
command = do
  kind <- chooseInt 0 2
  case kind of
    0 -> Write <$> chooseInt (-1000000) 1000000
    1 -> Read <$> chooseInt 0 2
    _ -> Sync <$> chooseInt 0 2

applyCommand :: M.State -> Command -> M.State
applyCommand state (Write value) = M.calculate (toNumber value) state
applyCommand state (Read replica) = M.read (replicaId replica) state
applyCommand state (Sync replica) = M.sync (replicaId replica) state

historyProperty :: (Array M.State -> M.State -> Boolean) -> Gen Result
historyProperty property = do
  count <- chooseInt 0 80
  commands <- vectorOf count command
  let
    states = scanl applyCommand M.initialState commands
    final = foldl applyCommand M.initialState commands
  pure $ property states final <?> ("History: " <> show commands)

replicas :: Array M.ReplicaId
replicas = [ M.Tokyo, M.Osaka, M.Nagoya ]

spec :: Spec Unit
spec = describe "Model properties (500 histories per property)" do
  it "reads never change replicas and return the chosen record"
    $ liftEffect
    $ quickCheckGen' 500
    $ historyProperty \_ state ->
        all
          ( \replica ->
              let
                after = M.read replica state
              in
                after.replicas == state.replicas && after.displayed == M.getReplica replica state.replicas
          )
          replicas

  it "synchronization is idempotent and preserves the primary and display"
    $ liftEffect
    $ quickCheckGen' 500
    $ historyProperty \_ state ->
        all
          ( \replica ->
              let
                after = M.sync replica state
              in
                after == M.sync replica after
                  && after.replicas.tokyo == state.replicas.tokyo
                  && after.displayed == state.displayed
          )
          replicas

  it "synchronizing both secondaries converges without changing the display"
    $ liftEffect
    $ quickCheckGen' 500
    $ historyProperty \_ state ->
        let
          after = M.sync M.Nagoya (M.sync M.Osaka state)
        in
          after.replicas.tokyo == after.replicas.osaka
            && after.replicas.tokyo == after.replicas.nagoya
            && after.displayed == state.displayed

  it "writes advance the primary version while preserving secondaries and display"
    $ liftEffect
    $ quickCheckGen' 500
    $ historyProperty \_ state ->
        let
          after = M.calculate 42.0 state
        in
          after.replicas.tokyo == { version: state.replicas.tokyo.version + 1, value: 42.0 }
            && after.replicas.osaka == state.replicas.osaka
            && after.replicas.nagoya == state.replicas.nagoya
            && after.displayed == state.displayed

  it "no replica or displayed version exceeds the primary throughout a history"
    $ liftEffect
    $ quickCheckGen' 500
    $ historyProperty \states _ ->
        all
          ( \state ->
              state.displayed.version >= 0
                && state.displayed.version <= state.replicas.tokyo.version
                && all
                  ( \replica ->
                      let
                        version = (M.getReplica replica state.replicas).version
                      in
                        version >= 0 && version <= state.replicas.tokyo.version
                  )
                  replicas
          )
          states
