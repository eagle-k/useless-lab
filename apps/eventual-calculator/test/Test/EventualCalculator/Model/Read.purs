module Test.EventualCalculator.Model.Read (spec) where

import Prelude

import EventualCalculator.Model as M
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

spec :: Spec Unit
spec = describe "Read" do
  it "reads the primary value and version" do
    let state = M.read M.Tokyo (M.calculate 5.0 M.initialState)
    state.displayed `shouldEqual` { version: 1, value: 5.0 }

  it "intentionally allows the display to move back to a stale result" do
    let
      calculated = M.calculate 5.0 M.initialState
      fresh = M.read M.Tokyo calculated
      stale = M.read M.Nagoya fresh
    fresh.displayed `shouldEqual` { version: 1, value: 5.0 }
    stale.displayed `shouldEqual` M.initialRecord

  it "allows cleared results to resurrect" do
    let
      before = M.sync M.Osaka (M.calculate 5.0 M.initialState)
      cleared = M.read M.Tokyo (M.calculate 0.0 before)
      resurrected = M.read M.Osaka cleared

    cleared.displayed.value `shouldEqual` 0.0
    resurrected.displayed.value `shouldEqual` 5.0

  it "reads a synchronized secondary" do
    let
      synced = M.sync M.Osaka (M.calculate 5.0 M.initialState)
      state = M.read M.Osaka synced
    state.displayed `shouldEqual` { version: 1, value: 5.0 }

  it "does not synchronize replicas while reading" do
    let
      before = M.calculate 5.0 M.initialState
      after = M.read M.Nagoya before
    after.replicas `shouldEqual` before.replicas

  it "does not refresh the display until another read after syncing" do
    let
      stale = M.read M.Nagoya (M.calculate 5.0 M.initialState)
      synced = M.sync M.Nagoya stale
      fresh = M.read M.Nagoya synced
    synced.displayed `shouldEqual` M.initialRecord
    fresh.displayed `shouldEqual` { version: 1, value: 5.0 }
