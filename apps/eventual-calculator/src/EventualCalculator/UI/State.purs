module EventualCalculator.UI.State (State, Mode(..), Event, Action(..), initialState, update, isConverged, replicaName) where

import Prelude

import Data.Array (cons, take)
import Data.Either (Either(..))
import Data.Maybe (Maybe(..))
import Data.Number (fromString)
import Data.String (trim)
import Data.String.Regex (regex, test)
import Data.String.Regex.Flags (noFlags)
import EventualCalculator.Arithmetic as A
import EventualCalculator.Model as M
import EventualCalculator.UI.Number (formatNumber)
import EventualCalculator.UI.Timing as Timing

type State =
  { model :: M.State
  , left :: String
  , right :: String
  , operation :: A.Operation
  , message :: String
  , mode :: Mode
  , replicationPaused :: Boolean
  , nextRead :: M.ReplicaId
  , readFrom :: M.ReplicaId
  , ticks :: Int
  , modeTicks :: Int
  , events :: Array Event
  , eventSequence :: Int
  , syncCount :: { osaka :: Int, nagoya :: Int }
  , lastSync :: { osaka :: Int, nagoya :: Int }
  }

data Mode = Automatic | Manual

derive instance Eq Mode

type Event = { sequence :: Int, elapsedMs :: Int, description :: String }

data Action
  = SetLeft String
  | SetRight String
  | SetOperation A.Operation
  | Calculate
  | Clear
  | Read M.ReplicaId
  | Sync M.ReplicaId
  | AutoRead M.ReplicaId
  | AutoSync M.ReplicaId
  | SetMode Mode
  | SetReplicationPaused Boolean
  | Tick

initialState :: State
initialState = { model: M.initialState, left: "2", right: "3", operation: A.Add, message: "計算結果は東京に保存されます。拠点から読み取ると表示が変わります。", mode: Automatic, replicationPaused: false, nextRead: M.Tokyo, readFrom: M.Tokyo, ticks: 0, modeTicks: 0, events: [], eventSequence: 0, syncCount: { osaka: 0, nagoya: 0 }, lastSync: { osaka: -Timing.timing.syncFlashTicks, nagoya: -Timing.timing.syncFlashTicks } }

update :: Action -> State -> State
update action state = case action of
  Calculate -> logEvent ("計算要求: " <> state.left <> " " <> operationSymbol state.operation <> " " <> state.right <> " → " <> calculated.message) calculated
    where
    calculated = updateCore Calculate state
  Clear -> logEvent "AC: 東京に 0 を保存して表示をクリア" ((updateCore Clear state) { readFrom = M.Tokyo })
  Read replicaId -> readReplica false replicaId state
  Sync replicaId -> syncReplica false replicaId state
  AutoRead replicaId | state.mode == Automatic -> readReplica true replicaId state
  AutoSync replicaId | state.mode == Automatic -> syncReplica true replicaId state
  AutoRead _ -> state
  AutoSync _ -> state
  SetMode mode -> logEvent (if mode == Automatic then "自動モード" else "手動モード")
    (state { mode = mode, nextRead = M.Tokyo, modeTicks = 0 })
  SetReplicationPaused paused -> logEvent (if paused then "レプリケーション停止" else "レプリケーション再開") (state { replicationPaused = paused })
  Tick ->
    let
      advanced = state { ticks = state.ticks + 1, modeTicks = mod (state.modeTicks + 1) Timing.cycleTicks }
      osaka = if mod advanced.modeTicks Timing.timing.osakaSyncTicks == 0 then update (AutoSync M.Osaka) advanced else advanced
      nagoya = if mod advanced.modeTicks Timing.timing.nagoyaSyncTicks == 0 then update (AutoSync M.Nagoya) osaka else osaka
    in
      if mod advanced.modeTicks Timing.timing.readTicks == 0 && state.mode == Automatic then
        (update (AutoRead state.nextRead) nagoya) { nextRead = nextReplica state.nextRead }
      else nagoya
  _ -> updateCore action state

updateCore :: Action -> State -> State
updateCore action state = case action of
  SetLeft value -> state { left = value }
  SetRight value -> state { right = value }
  SetOperation operation -> state { operation = operation }
  Calculate -> case parseNumber state.left, parseNumber state.right of
    Just left, Just right -> case A.evaluate state.operation left right of
      Right value -> state { model = M.calculate value state.model, message = "東京に保存しました。読み取りで結果を表示できます。" }
      Left error -> state
        { message = case error of
            A.DivisionByZero -> "0 では割れません。"
            A.NonFiniteOperand -> "有限の数を入力してください。"
            A.NonFiniteResult -> "計算結果が大きすぎます。"
        }
    _, _ -> state { message = "左右に数を入力してください。" }
  Clear -> state { model = M.read M.Tokyo (M.calculate 0.0 state.model), message = "東京の結果をクリアしました。他の拠点には古い結果が残っています。" }
  Read replicaId -> state { model = M.read replicaId state.model, message = "選んだ拠点の結果を表示しました。" }
  Sync replicaId -> state { model = M.sync replicaId state.model, message = "東京から同期しました。表示の更新には読み取りが必要です。" }
  AutoRead replicaId -> state { model = M.read replicaId state.model }
  AutoSync replicaId -> state { model = M.sync replicaId state.model }
  _ -> state

readReplica :: Boolean -> M.ReplicaId -> State -> State
readReplica automatic replicaId state =
  let
    read = updateCore (if automatic then AutoRead replicaId else Read replicaId) state
    record = read.model.displayed
    updated = read { readFrom = replicaId }
  in
    if automatic && record == state.model.displayed then updated
    else
      logEvent ((if automatic then "自動読み取り: " else "読み取り: ") <> replicaName replicaId <> " → " <> formatNumber record.value <> " / v" <> show record.version)
        updated

syncReplica :: Boolean -> M.ReplicaId -> State -> State
syncReplica automatic replicaId state
  | state.replicationPaused = state
  | otherwise =
      let
        synced = updateCore (if automatic then AutoSync replicaId else Sync replicaId) state
        record = M.getReplica replicaId synced.model.replicas
        changed = record /= M.getReplica replicaId state.model.replicas
        lastSync = case replicaId of
          M.Osaka | changed || not automatic -> state.lastSync { osaka = state.ticks }
          M.Nagoya | changed || not automatic -> state.lastSync { nagoya = state.ticks }
          _ -> state.lastSync
        syncCount = case replicaId of
          M.Osaka | changed || not automatic -> state.syncCount { osaka = state.syncCount.osaka + 1 }
          M.Nagoya | changed || not automatic -> state.syncCount { nagoya = state.syncCount.nagoya + 1 }
          _ -> state.syncCount
        updated = synced { lastSync = lastSync, syncCount = syncCount }
      in
        if automatic && not changed then updated
        else
          logEvent ((if automatic then "自動同期: 東京 → " else "同期: 東京 → ") <> replicaName replicaId <> " / v" <> show record.version) updated

logEvent :: String -> State -> State
logEvent description state = state
  { events = take 100 (cons { sequence: state.eventSequence + 1, elapsedMs: Timing.elapsedMs state.ticks, description } state.events)
  , eventSequence = state.eventSequence + 1
  }

isConverged :: State -> Boolean
isConverged state = state.model.replicas.tokyo == state.model.replicas.osaka && state.model.replicas.tokyo == state.model.replicas.nagoya

replicaName :: M.ReplicaId -> String
replicaName = case _ of
  M.Tokyo -> "東京"
  M.Osaka -> "大阪"
  M.Nagoya -> "名古屋"

nextReplica :: M.ReplicaId -> M.ReplicaId
nextReplica = case _ of
  M.Tokyo -> M.Osaka
  M.Osaka -> M.Nagoya
  M.Nagoya -> M.Tokyo

operationSymbol :: A.Operation -> String
operationSymbol = case _ of
  A.Add -> "+"
  A.Subtract -> "−"
  A.Multiply -> "×"
  A.Divide -> "÷"

-- Accept complete decimal numbers, including scientific notation.
parseNumber :: String -> Maybe Number
parseNumber input = case regex "^[+-]?([0-9]+(\\.[0-9]*)?|\\.[0-9]+)([eE][+-]?[0-9]+)?$" noFlags of
  Right pattern | test pattern (trim input) -> fromString (trim input)
  _ -> Nothing
