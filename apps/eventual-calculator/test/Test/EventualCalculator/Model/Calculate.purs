module Test.EventualCalculator.Model.Calculate (spec) where

import Prelude

import EventualCalculator.Model as M
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

spec :: Spec Unit
spec = describe "Calculate" do
  it "updates the primary value and version" do
    let state = M.calculate 5.0 M.initialState
    state.replicas.tokyo `shouldEqual` { version: 1, value: 5.0 }

  it "increments the version even when the value is unchanged" do
    let state = M.calculate 5.0 (M.calculate 5.0 M.initialState)
    state.replicas.tokyo `shouldEqual` { version: 2, value: 5.0 }

  it "leaves secondary replicas unchanged" do
    let
      before = M.sync M.Osaka (M.calculate 5.0 M.initialState)
      after = M.calculate (-3.0) before
    after.replicas.tokyo `shouldEqual` { version: 2, value: -3.0 }
    after.replicas.osaka `shouldEqual` before.replicas.osaka
    after.replicas.nagoya `shouldEqual` before.replicas.nagoya

  it "does not update an already displayed result" do
    let
      before = M.read M.Tokyo (M.calculate 5.0 M.initialState)
      after = M.calculate 8.0 before
    after.displayed `shouldEqual` before.displayed

  it "does not update the initial display" do
    let state = M.calculate 5.0 M.initialState
    state.displayed `shouldEqual` M.initialRecord
