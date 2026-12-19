module Test.NumberFormat.Main where

import Prelude

import Data.Number.Format (exponential, fixed, precision)
import Effect (Effect)
import NumberFormat (formatNumberWith)
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)
import Test.Spec.Reporter.Console (consoleReporter)
import Test.Spec.Runner.Node (runSpecAndExitProcess)

main :: Effect Unit
main = runSpecAndExitProcess [ consoleReporter ] spec

formatNumber :: Number -> String
formatNumber = formatNumberWith (precision 15)

spec :: Spec Unit
spec = describe "Number display" do
  it "hides floating-point arithmetic noise" do
    formatNumber (0.1 + 0.2) `shouldEqual` "0.3"
    formatNumber (0.3 - 0.1) `shouldEqual` "0.2"
    formatNumber (0.1 * 0.2) `shouldEqual` "0.02"

  it "removes trailing zeros and normalizes negative zero" do
    formatNumber 2.0 `shouldEqual` "2"
    formatNumber 2.5 `shouldEqual` "2.5"
    formatNumber (-0.0) `shouldEqual` "0"

  it "preserves tiny and large values and bounds repeating decimals" do
    formatNumber 1.0e-20 `shouldEqual` "1e-20"
    formatNumber 1.0e30 `shouldEqual` "1e+30"
    formatNumber (1.0 / 3.0) `shouldEqual` "0.333333333333333"

  it "accepts significant-digit and fixed-decimal rounding" do
    formatNumberWith (precision 3) 3.7001 `shouldEqual` "3.7"
    formatNumberWith (precision 3) 9.999 `shouldEqual` "10"
    formatNumberWith (fixed 1) 2.04 `shouldEqual` "2"
    formatNumberWith (fixed 1) 2.06 `shouldEqual` "2.1"

  it "normalizes scientific notation after rounding" do
    formatNumberWith (precision 3) 1.0e-7 `shouldEqual` "1e-7"
    formatNumberWith (precision 3) 1.0e21 `shouldEqual` "1e+21"
    formatNumberWith (fixed 1) 1.0e21 `shouldEqual` "1e+21"
    formatNumberWith (exponential 2) 1000.0 `shouldEqual` "1000"
