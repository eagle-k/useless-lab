module Test.CollatzProgress.Main where

import Prelude

import Effect (Effect)
import Test.CollatzProgress.Chart as Chart
import Test.CollatzProgress.PositiveBigInt as PositiveBigInt
import Test.CollatzProgress.Format as Format
import Test.CollatzProgress.Run as Run
import Test.CollatzProgress.State as State
import Test.Spec (describe)
import Test.Spec.Reporter.Console (consoleReporter)
import Test.Spec.Runner.Node (runSpecAndExitProcess)

main :: Effect Unit
main = runSpecAndExitProcess [ consoleReporter ] do
  describe "CollatzProgress" do
    PositiveBigInt.spec
    Run.spec
    Format.spec
    State.spec
    Chart.spec
