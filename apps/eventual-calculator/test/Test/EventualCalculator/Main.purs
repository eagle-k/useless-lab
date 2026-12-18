module Test.EventualCalculator.Main where

import Prelude

import Effect (Effect)
import Test.EventualCalculator.Arithmetic as Arithmetic
import Test.EventualCalculator.Model.Calculate as Calculate
import Test.EventualCalculator.Model.Read as Read
import Test.EventualCalculator.Model.Sync as Sync
import Test.EventualCalculator.Model.Properties as Properties
import Test.EventualCalculator.UI.State as UIState
import Test.EventualCalculator.UI.Number as UINumber
import Test.Spec (describe)
import Test.Spec.Reporter.Console (consoleReporter)
import Test.Spec.Runner.Node (runSpecAndExitProcess)

main :: Effect Unit
main = runSpecAndExitProcess [ consoleReporter ] do
  describe "EventualCalculator" do
    Arithmetic.spec
    Calculate.spec
    Sync.spec
    Read.spec
    Properties.spec
    UIState.spec
    UINumber.spec

