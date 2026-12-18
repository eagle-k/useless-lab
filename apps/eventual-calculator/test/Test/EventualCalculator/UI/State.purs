module Test.EventualCalculator.UI.State (spec) where

import Prelude

import Data.Array (length, range)
import Data.Foldable (foldl, for_)
import EventualCalculator.Arithmetic as A
import EventualCalculator.Model as M
import EventualCalculator.UI.State as UI
import EventualCalculator.UI.Timing as Timing
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

spec :: Spec Unit
spec = describe "UI state" do
  it "derives duration labels and the repeating schedule from timing constants" do
    Timing.secondsLabel Timing.timing.readTicks `shouldEqual` "0.8秒"
    Timing.secondsLabel Timing.timing.osakaSyncTicks `shouldEqual` "5秒"
    Timing.secondsLabel Timing.timing.nagoyaSyncTicks `shouldEqual` "8秒"
    mod Timing.cycleTicks Timing.timing.readTicks `shouldEqual` 0
    mod Timing.cycleTicks Timing.timing.osakaSyncTicks `shouldEqual` 0
    mod Timing.cycleTicks Timing.timing.nagoyaSyncTicks `shouldEqual` 0
    (ticks Timing.cycleTicks UI.initialState).modeTicks `shouldEqual` 0

  it "calculates edited operands with the selected operation without refreshing the display" do
    let
      state = UI.initialState
        # UI.update (UI.SetLeft "8")
        # UI.update (UI.SetRight "2")
        # UI.update (UI.SetOperation A.Divide)
        # UI.update UI.Calculate
    state.model.replicas.tokyo `shouldEqual` { version: 1, value: 4.0 }
    state.model.displayed `shouldEqual` M.initialRecord

  it "preserves existing results when input is invalid" do
    let
      before = UI.update UI.Calculate UI.initialState
      after = before # UI.update (UI.SetLeft "") # UI.update UI.Calculate
    after.model `shouldEqual` before.model
    after.message `shouldEqual` "左右に数を入力してください。"

  it "preserves existing results when arithmetic fails" do
    let
      before = UI.update UI.Calculate UI.initialState
      after = before
        # UI.update (UI.SetOperation A.Divide)
        # UI.update (UI.SetRight "0")
        # UI.update UI.Calculate
    after.model `shouldEqual` before.model
    after.message `shouldEqual` "0 では割れません。"

  it "rejects partial numbers without changing results" do
    for_ [ "123abc", "1e", "1.2.3", "0x10", "", "   " ] \input -> do
      let
        before = UI.update UI.Calculate UI.initialState
        left = before # UI.update (UI.SetLeft input) # UI.update UI.Calculate
        right = before # UI.update (UI.SetRight input) # UI.update UI.Calculate
      left.model `shouldEqual` before.model
      right.model `shouldEqual` before.model
      left.message `shouldEqual` "左右に数を入力してください。"
      right.message `shouldEqual` left.message

  it "accepts complete decimals and scientific notation with surrounding whitespace" do
    let
      state = UI.initialState
        # UI.update (UI.SetLeft " +1.25e2 ")
        # UI.update (UI.SetRight "-.5")
        # UI.update UI.Calculate
    state.model.replicas.tokyo.value `shouldEqual` 124.5

  it "preserves an error message while automatic actions update replicas and the display" do
    let
      before = UI.initialState
        # UI.update UI.Calculate
        # UI.update (UI.SetOperation A.Divide)
        # UI.update (UI.SetRight "0")
        # UI.update UI.Calculate
      synced = UI.update (UI.AutoSync M.Osaka) before
      read = UI.update (UI.AutoRead M.Osaka) synced
    synced.model `shouldEqual` M.sync M.Osaka before.model
    read.model `shouldEqual` M.read M.Osaka synced.model
    synced.message `shouldEqual` "0 では割れません。"
    read.message `shouldEqual` synced.message

  it "allows a secondary read to resurrect a cleared result" do
    let
      before = UI.initialState # UI.update UI.Calculate # UI.update (UI.Sync M.Osaka)
      cleared = UI.update UI.Clear before
      resurrected = UI.update (UI.Read M.Osaka) cleared
    cleared.model.displayed `shouldEqual` { version: 2, value: 0.0 }
    resurrected.model.displayed `shouldEqual` { version: 1, value: 5.0 }
    resurrected.model.replicas.tokyo `shouldEqual` cleared.model.replicas.tokyo

  it "does not refresh the display when synchronizing a replica" do
    let
      before = UI.initialState # UI.update UI.Calculate # UI.update (UI.Read M.Osaka)
      synced = UI.update (UI.Sync M.Osaka) before
      read = UI.update (UI.Read M.Osaka) synced
    synced.model.displayed `shouldEqual` M.initialRecord
    read.model.displayed `shouldEqual` { version: 1, value: 5.0 }

  it "reads Tokyo, Osaka, Nagoya, then Tokyo every 800ms and allows a stale read" do
    let
      before = UI.update UI.Calculate UI.initialState
      tokyo = ticks 4 before
      osaka = ticks 4 tokyo
      nagoya = ticks 4 osaka
      again = ticks 4 nagoya
    (ticks 3 before).model.displayed `shouldEqual` M.initialRecord
    tokyo.model.displayed.value `shouldEqual` 5.0
    UI.replicaName osaka.readFrom `shouldEqual` "大阪"
    osaka.model.displayed.value `shouldEqual` 0.0
    UI.replicaName nagoya.readFrom `shouldEqual` "名古屋"
    UI.replicaName again.readFrom `shouldEqual` "東京"
    again.model.displayed.value `shouldEqual` 5.0

  it "synchronizes Osaka at 5 seconds and Nagoya at 8 seconds" do
    let
      before = UI.update UI.Calculate UI.initialState
      at5 = ticks 25 before
      at8 = ticks 15 at5
    (ticks 24 before).model.replicas.osaka `shouldEqual` M.initialRecord
    at5.model.replicas.osaka `shouldEqual` before.model.replicas.tokyo
    at5.model.replicas.nagoya `shouldEqual` M.initialRecord
    (ticks 14 at5).model.replicas.nagoya `shouldEqual` M.initialRecord
    at8.model.replicas.nagoya `shouldEqual` before.model.replicas.tokyo
    UI.isConverged before `shouldEqual` false
    UI.isConverged at8 `shouldEqual` true

  it "stops synchronization while continuing automatic reads and resumes synchronization" do
    let
      before = UI.initialState # UI.update UI.Calculate # UI.update (UI.SetReplicationPaused true)
      paused = ticks 44 before
      resumed = paused # UI.update (UI.SetReplicationPaused false) # ticks 6
    paused.model.replicas `shouldEqual` before.model.replicas
    UI.replicaName paused.readFrom `shouldEqual` "大阪"
    paused.model.displayed `shouldEqual` M.initialRecord
    (UI.update (UI.Sync M.Osaka) paused).model `shouldEqual` paused.model
    resumed.model.replicas.osaka `shouldEqual` before.model.replicas.tokyo

  it "disables all automatic work in manual mode and restarts the sequence on return" do
    let
      manual = UI.initialState # UI.update UI.Calculate # UI.update (UI.SetMode UI.Manual)
      waited = ticks 60 manual
      synced = waited # UI.update (UI.Sync M.Osaka) # UI.update (UI.Read M.Osaka)
      automatic = UI.update (UI.SetMode UI.Automatic) synced
    waited.model `shouldEqual` manual.model
    waited.events `shouldEqual` manual.events
    synced.model.displayed.value `shouldEqual` 5.0
    (ticks 3 automatic).eventSequence `shouldEqual` automatic.eventSequence
    UI.replicaName (ticks 4 automatic).readFrom `shouldEqual` "東京"

  it "keeps arithmetic errors during automatic synchronization and reads" do
    let
      error = UI.initialState
        # UI.update (UI.SetRight "0")
        # UI.update (UI.SetOperation A.Divide)
        # UI.update UI.Calculate
    (ticks 80 error).message `shouldEqual` "0 では割れません。"

  it "bounds the chronological log and records failed calculation requests" do
    let
      invalid = UI.initialState # UI.update (UI.SetLeft "abc") # UI.update UI.Calculate
      after = foldl (\current _ -> UI.update (UI.Read M.Tokyo) current) invalid (range 1 150)
    length invalid.events `shouldEqual` 1
    length after.events `shouldEqual` 100
    after.eventSequence `shouldEqual` 151

  it "keeps idle automatic reads and synchronizations out of the log" do
    let
      invalid = UI.initialState # UI.update (UI.SetLeft "abc") # UI.update UI.Calculate
      after = ticks 500 invalid
    after.events `shouldEqual` invalid.events
    after.eventSequence `shouldEqual` invalid.eventSequence
    UI.replicaName (ticks 8 invalid).readFrom `shouldEqual` "大阪"

  it "logs automatic display changes including stale reads and same-value new versions" do
    let
      calculated = UI.update UI.Calculate UI.initialState
      fresh = UI.update (UI.AutoRead M.Tokyo) calculated
      stale = UI.update (UI.AutoRead M.Osaka) fresh
      unchanged = UI.update (UI.AutoRead M.Nagoya) stale
      restored = UI.update (UI.AutoRead M.Tokyo) unchanged
      newer = restored # UI.update UI.Calculate # UI.update (UI.AutoRead M.Tokyo)
    fresh.eventSequence `shouldEqual` (calculated.eventSequence + 1)
    stale.eventSequence `shouldEqual` (fresh.eventSequence + 1)
    unchanged.events `shouldEqual` stale.events
    newer.eventSequence `shouldEqual` (restored.eventSequence + 2)

  it "logs automatic synchronization only when the replica changes" do
    let
      calculated = UI.update UI.Calculate UI.initialState
      synced = UI.update (UI.AutoSync M.Osaka) calculated
      repeated = UI.update (UI.AutoSync M.Osaka) synced
    synced.eventSequence `shouldEqual` (calculated.eventSequence + 1)
    repeated.events `shouldEqual` synced.events
    repeated.lastSync `shouldEqual` synced.lastSync
    synced.syncCount `shouldEqual` { osaka: 1, nagoya: 0 }
    repeated.syncCount `shouldEqual` synced.syncCount

  it "counts each manual sync independently without advancing time" do
    let
      manual = UI.initialState # UI.update (UI.SetMode UI.Manual)
      first = manual # UI.update UI.Calculate # UI.update (UI.Sync M.Osaka)
      second = first # UI.update UI.Calculate # UI.update (UI.Sync M.Osaka)
      unchanged = UI.update (UI.Sync M.Osaka) second
      nagoya = UI.update (UI.Sync M.Nagoya) unchanged
      paused = nagoya # UI.update (UI.SetReplicationPaused true) # UI.update (UI.Sync M.Osaka)
    first.syncCount `shouldEqual` { osaka: 1, nagoya: 0 }
    second.syncCount `shouldEqual` { osaka: 2, nagoya: 0 }
    unchanged.syncCount `shouldEqual` { osaka: 3, nagoya: 0 }
    nagoya.syncCount `shouldEqual` { osaka: 3, nagoya: 1 }
    paused.syncCount `shouldEqual` nagoya.syncCount
    nagoya.ticks `shouldEqual` manual.ticks

ticks :: Int -> UI.State -> UI.State
ticks count state = foldl (\current _ -> UI.update UI.Tick current) state (range 1 count)
