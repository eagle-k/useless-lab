module CollatzProgress.UI.State
  ( Status(..)
  , Speed(..)
  , Scale(..)
  , Action(..)
  , State
  , Preset
  , presets
  , speeds
  , speedLabel
  , speedValue
  , parseSpeed
  , pace
  , initialState
  , update
  ) where

import Prelude

import CollatzProgress.PositiveBigInt as N
import CollatzProgress.Run (Run)
import CollatzProgress.Run as Run
import Data.Either (Either(..))
import Data.Int (toNumber)
import Data.Maybe (Maybe(..))
import Data.Show.Generic (genericShow)
import Data.Generic.Rep (class Generic)

data Status = Idle | Running | Paused | Done

derive instance Eq Status
derive instance Generic Status _
instance Show Status where
  show = genericShow

data Speed = Slow | Normal | Fast | Blazing

derive instance Eq Speed
derive instance Generic Speed _
instance Show Speed where
  show = genericShow

data Scale = Linear | Logarithmic

derive instance Eq Scale
derive instance Generic Scale _
instance Show Scale where
  show = genericShow

data Action
  = SetInput String
  | Choose String
  | SetSpeed Speed
  | SetScale Scale
  | Start
  | Pause
  | Resume
  | Reset
  | Tick

type State =
  { input :: String
  , speed :: Speed
  , scale :: Scale
  , status :: Status
  , run :: Maybe Run
  , message :: String
  -- Bumped whenever the timer must start over, so a stale timer stops itself.
  , generation :: Int
  }

type Preset = { label :: String, value :: String }

presets :: Array Preset
presets =
  [ { label: "27", value: "27" }
  , { label: "97", value: "97" }
  , { label: "871", value: "871" }
  , { label: "77031", value: "77031" }
  , { label: "837799", value: "837799" }
  , { label: "63728127", value: "63728127" }
  , { label: "670617279", value: "670617279" }
  , { label: "931386509544713451", value: "931386509544713451" }
  , { label: "2^64", value: "18446744073709551616" }
  ]

speeds :: Array Speed
speeds = [ Slow, Normal, Fast, Blazing ]

speedLabel :: Speed -> String
speedLabel = case _ of
  Slow -> "低速"
  Normal -> "標準"
  Fast -> "高速"
  Blazing -> "最高速"

speedValue :: Speed -> String
speedValue = case _ of
  Slow -> "slow"
  Normal -> "normal"
  Fast -> "fast"
  Blazing -> "blazing"

parseSpeed :: String -> Speed
parseSpeed = case _ of
  "slow" -> Slow
  "fast" -> Fast
  "blazing" -> Blazing
  _ -> Normal

-- | How often the timer fires and how many steps each firing takes.
pace :: Speed -> { intervalMs :: Int, stepsPerTick :: Int }
pace = case _ of
  Slow -> { intervalMs: 500, stepsPerTick: 1 }
  Normal -> { intervalMs: 200, stepsPerTick: 1 }
  Fast -> { intervalMs: 50, stepsPerTick: 1 }
  Blazing -> { intervalMs: 50, stepsPerTick: 20 }

initialState :: State
initialState =
  { input: "27"
  , speed: Normal
  , scale: Logarithmic
  , status: Idle
  , run: Nothing
  , message: "タスクの大きさを入力し、「開始」を選択してください。"
  , generation: 0
  }

update :: Action -> State -> State
update action state = case action of
  SetInput input -> state { input = input }
  Choose input -> start (state { input = input })
  SetSpeed speed -> state { speed = speed }
  SetScale scale -> state { scale = scale }
  Start -> start state
  Pause
    | state.status == Running -> state { status = Paused, generation = state.generation + 1, message = "一時停止中です。" }
    | otherwise -> state
  Resume
    | state.status == Paused -> state { status = Running, generation = state.generation + 1, message = "" }
    | otherwise -> state
  Reset -> initialState { input = state.input, speed = state.speed, scale = state.scale, generation = state.generation + 1 }
  Tick
    | state.status == Running -> tick state
    | otherwise -> state

start :: State -> State
start state = case N.parse state.input of
  Left error -> state { message = parseMessage error }
  Right n ->
    let
      run = Run.start n
      finished = Run.isFinished run
    in
      state
        { status = if finished then Done else Running
        , run = Just run
        , generation = state.generation + 1
        , message = if finished then completeMessage run else ""
        }

tick :: State -> State
tick state = case state.run of
  Nothing -> state
  Just run ->
    let
      p = pace state.speed
      dt = toNumber p.intervalMs / toNumber p.stepsPerTick
      next = go p.stepsPerTick run
      go k r
        | k <= 0 || Run.isFinished r = r
        | otherwise = go (k - 1) (Run.advance dt r)
    in
      if Run.isFinished next then state { run = Just next, status = Done, generation = state.generation + 1, message = completeMessage next }
      else state { run = Just next }

completeMessage :: Run -> String
completeMessage run = "完了しました（" <> show run.steps <> "ステップ）。"

parseMessage :: N.ParseError -> String
parseMessage = case _ of
  N.Empty -> "タスクの大きさを入力してください。"
  N.NotInteger -> "タスクの大きさは1以上の整数で入力してください。"
  N.NotPositive -> "タスクの大きさは1以上の整数で入力してください。"
  N.TooLong -> "タスクの大きさは" <> show N.maxDigits <> "桁以内で入力してください。"
