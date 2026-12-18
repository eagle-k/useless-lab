module Test.EventualCalculator.Arithmetic (spec) where

import Prelude

import Data.Either (Either(..))
import Data.Number (infinity, nan)
import EventualCalculator.Arithmetic as A
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

spec :: Spec Unit
spec = describe "Arithmetic" do
  it "adds numbers" do
    A.evaluate A.Add 2.0 3.0 `shouldEqual` Right 5.0

  it "subtracts numbers" do
    A.evaluate A.Subtract 2.0 3.0 `shouldEqual` Right (-1.0)

  it "multiplies numbers" do
    A.evaluate A.Multiply 2.0 3.0 `shouldEqual` Right 6.0

  it "divides numbers" do
    A.evaluate A.Divide 5.0 2.0 `shouldEqual` Right 2.5

  it "rejects division by zero" do
    A.evaluate A.Divide 1.0 0.0
      `shouldEqual` Left A.DivisionByZero

  it "rejects NaN operands" do
    A.evaluate A.Add nan 1.0
      `shouldEqual` Left A.NonFiniteOperand

  it "rejects infinite operands" do
    A.evaluate A.Add 1.0 infinity
      `shouldEqual` Left A.NonFiniteOperand

  it "rejects overflowing results" do
    A.evaluate A.Multiply 1.0e308 2.0
      `shouldEqual` Left A.NonFiniteResult
