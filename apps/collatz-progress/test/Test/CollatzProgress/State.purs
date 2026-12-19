module Test.CollatzProgress.State (spec) where

import Prelude

import CollatzProgress.UI.State as UI
import Data.Array ((..))
import Data.Foldable (foldl)
import Data.Maybe (Maybe(..), isNothing)
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

run :: Array UI.Action -> UI.State
run = foldl (flip UI.update) UI.initialState

steps :: UI.State -> Int
steps s = case s.run of
  Just r -> r.steps
  Nothing -> -1

spec :: Spec Unit
spec = describe "UI state" do
  it "starts, ticks and finishes 27" do
    let s = run ([ UI.Start ] <> map (const UI.Tick) (1 .. 200))
    s.status `shouldEqual` UI.Done
    steps s `shouldEqual` 111

  it "ignores ticks while paused and resumes" do
    let s = run [ UI.Start, UI.Tick, UI.Pause, UI.Tick, UI.Tick ]
    s.status `shouldEqual` UI.Paused
    steps s `shouldEqual` 1
    steps (UI.update UI.Tick (UI.update UI.Resume s)) `shouldEqual` 2

  it "starts a new timer generation on start, pause, resume and reset" do
    let gens = map (\as -> (run as).generation) [ [], [ UI.Start ], [ UI.Start, UI.Pause ], [ UI.Start, UI.Pause, UI.Resume ], [ UI.Start, UI.Reset ] ]
    gens `shouldEqual` [ 0, 1, 2, 3, 2 ]

  it "takes several steps per tick when blazing" do
    steps (run [ UI.SetSpeed UI.Blazing, UI.Start, UI.Tick ]) `shouldEqual` 20

  it "rejects bad input and keeps the previous run" do
    let s = run [ UI.Start, UI.Tick, UI.SetInput "abc", UI.Start ]
    steps s `shouldEqual` 1
    s.status `shouldEqual` UI.Running
    s.message `shouldEqual` "タスクの大きさは1以上の整数で入力してください。"

  it "finishes immediately for 1" do
    (run [ UI.SetInput "1", UI.Start ]).status `shouldEqual` UI.Done

  it "starts a preset at once and resets back to idle" do
    let s = run [ UI.Choose "97" ]
    s.input `shouldEqual` "97"
    s.status `shouldEqual` UI.Running
    let r = UI.update UI.Reset s
    r.status `shouldEqual` UI.Idle
    isNothing r.run `shouldEqual` true
    r.input `shouldEqual` "97"
