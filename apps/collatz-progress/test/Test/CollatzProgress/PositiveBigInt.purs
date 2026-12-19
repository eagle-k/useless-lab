module Test.CollatzProgress.PositiveBigInt (spec) where

import Prelude

import CollatzProgress.PositiveBigInt as N
import Data.Either (Either(..), isRight)
import Data.Number (abs)
import Data.String.CodeUnits (fromCharArray)
import Data.Array (replicate)
import Test.CollatzProgress.Helpers (nat)
import Test.QuickCheck (quickCheckGen', (===))
import Test.QuickCheck.Gen (chooseInt)
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)
import Effect.Class (liftEffect)

spec :: Spec Unit
spec = describe "PositiveBigInt" do
  it "accepts positive integers with surrounding spaces and leading zeros" do
    map N.toString (N.parse " 27 ") `shouldEqual` Right "27"
    map N.toString (N.parse "007") `shouldEqual` Right "7"

  it "rejects empty, non-integer, zero and overlong input" do
    map N.toString (N.parse "  ") `shouldEqual` Left N.Empty
    map N.toString (N.parse "-3") `shouldEqual` Left N.NotInteger
    map N.toString (N.parse "2.5") `shouldEqual` Left N.NotInteger
    map N.toString (N.parse "1e3") `shouldEqual` Left N.NotInteger
    map N.toString (N.parse "000") `shouldEqual` Left N.NotPositive
    isRight (N.parse (fromCharArray (replicate N.maxDigits '9'))) `shouldEqual` true
    map N.toString (N.parse (fromCharArray (replicate (N.maxDigits + 1) '9'))) `shouldEqual` Left N.TooLong

  it "does not count leading zeros toward the digit limit" do
    map N.toString (N.parse (fromCharArray (replicate N.maxDigits '0') <> "27")) `shouldEqual` Right "27"

  it "halves even numbers and sends odd numbers to 3n + 1" do
    N.step (nat "6") `shouldEqual` nat "3"
    N.step (nat "3") `shouldEqual` nat "10"
    N.step (nat "1") `shouldEqual` nat "4"

  it "keeps precision beyond 2^53" do
    N.toString (N.step (nat "9007199254740993")) `shouldEqual` "27021597764222980"
    N.toString (N.step (nat "18446744073709551616")) `shouldEqual` "9223372036854775808"

  it "orders values numerically" do
    compare (nat "9") (nat "10") `shouldEqual` LT
    compare (nat "100000000000000000000") (nat "99999999999999999999") `shouldEqual` GT

  it "computes log10 for small and huge numbers" do
    (abs (N.log10 (nat "1000") - 3.0) < 1.0e-12) `shouldEqual` true
    (abs (N.log10 (nat ("1" <> fromCharArray (replicate 500 '0'))) - 500.0) < 1.0e-9) `shouldEqual` true

  it "agrees with Int arithmetic for one step" do
    liftEffect $ quickCheckGen' 300 do
      k <- chooseInt 1 1000000
      pure $ N.toString (N.step (nat (show k))) === show (if k `mod` 2 == 0 then k / 2 else 3 * k + 1)
