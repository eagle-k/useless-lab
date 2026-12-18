module Test.EventualCalculator.Model.Sync (spec) where

import Prelude

import EventualCalculator.Model as M
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

spec :: Spec Unit
spec = describe "Sync" do
  it "replicates the latest result to Osaka" do
    let
      calculated = M.calculate 8.0 (M.calculate 5.0 M.initialState)
      synced = M.sync M.Osaka calculated
    synced.replicas.osaka `shouldEqual` calculated.replicas.tokyo

  it "replicates the latest result to Nagoya" do
    let
      calculated = M.calculate 5.0 M.initialState
      synced = M.sync M.Nagoya calculated
    synced.replicas.nagoya `shouldEqual` calculated.replicas.tokyo

  it "does not change other replicas or the display" do
    let
      before = M.read M.Tokyo (M.calculate 5.0 M.initialState)
      after = M.sync M.Osaka before
    after.replicas.tokyo `shouldEqual` before.replicas.tokyo
    after.replicas.nagoya `shouldEqual` before.replicas.nagoya
    after.displayed `shouldEqual` before.displayed

  it "does nothing when the target is already current" do
    let state = M.sync M.Osaka (M.calculate 5.0 M.initialState)
    M.sync M.Osaka state `shouldEqual` state

  it "does nothing when syncing the primary" do
    let state = M.calculate 5.0 M.initialState
    M.sync M.Tokyo state `shouldEqual` state

  it "does nothing before any calculation" do
    M.sync M.Nagoya M.initialState `shouldEqual` M.initialState
