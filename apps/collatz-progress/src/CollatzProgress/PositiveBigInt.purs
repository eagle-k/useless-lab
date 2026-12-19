-- | Positive integers of any size, backed by JavaScript BigInt.
module CollatzProgress.PositiveBigInt
  ( PositiveBigInt
  , ParseError(..)
  , maxDigits
  , parse
  , toString
  , digitCount
  , isOne
  , isEven
  , step
  , log10
  ) where

import Prelude

import Data.Either (Either(..))
import Data.String as String
import Data.String.CodeUnits as CodeUnits
import Data.Foldable (all)
import Data.Int as Int
import Data.Maybe (Maybe(..), fromMaybe)
import Data.Number as Number
import JS.BigInt as BigInt

-- | The constructor is private so every value is strictly positive.
newtype PositiveBigInt = PositiveBigInt BigInt.BigInt

derive newtype instance Eq PositiveBigInt
derive newtype instance Ord PositiveBigInt

instance Show PositiveBigInt where
  show n = "(PositiveBigInt " <> toString n <> ")"

toString :: PositiveBigInt -> String
toString (PositiveBigInt n) = BigInt.toString n

isOne :: PositiveBigInt -> Boolean
isOne (PositiveBigInt n) = n == one

isEven :: PositiveBigInt -> Boolean
isEven (PositiveBigInt n) = BigInt.even n

-- | One Collatz step preserves strict positivity.
step :: PositiveBigInt -> PositiveBigInt
step (PositiveBigInt n) = PositiveBigInt $
  if BigInt.even n then n `div` BigInt.fromInt 2
  else BigInt.fromInt 3 * n + one

-- | Approximate log10 using the first 15 decimal digits to avoid overflow.
log10 :: PositiveBigInt -> Number
log10 n =
  let
    s = toString n
    head = min (String.length s) 15
    leading = fromMaybe 1.0 (Number.fromString (String.take head s))
  in
    Number.log leading / Number.ln10 + Int.toNumber (String.length s - head)

data ParseError = Empty | NotInteger | NotPositive | TooLong

derive instance Eq ParseError

instance Show ParseError where
  show = case _ of
    Empty -> "Empty"
    NotInteger -> "NotInteger"
    NotPositive -> "NotPositive"
    TooLong -> "TooLong"

-- | Inputs longer than this would keep the bar running for a very long time.
maxDigits :: Int
maxDigits = 1000

parse :: String -> Either ParseError PositiveBigInt
parse raw =
  let
    s = String.trim raw
    -- Leading zeros do not count toward the digit limit.
    digits = CodeUnits.dropWhile (_ == '0') s
  in
    if s == "" then Left Empty
    else if not (all (\c -> c >= '0' && c <= '9') (CodeUnits.toCharArray s)) then Left NotInteger
    else if digits == "" then Left NotPositive
    else if String.length digits > maxDigits then Left TooLong
    else case BigInt.fromString digits of
      Nothing -> Left NotInteger
      Just n -> Right (PositiveBigInt n)

digitCount :: PositiveBigInt -> Int
digitCount = String.length <<< toString
