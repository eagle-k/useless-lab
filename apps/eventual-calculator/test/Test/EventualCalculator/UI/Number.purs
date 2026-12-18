module Test.EventualCalculator.UI.Number (spec) where

import Prelude

import EventualCalculator.UI.Number (formatNumber)
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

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
