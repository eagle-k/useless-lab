module EventualCalculator.Arithmetic where

import Prelude

import Data.Either (Either(..))
import Data.Number (isFinite)

data Operation = Add | Subtract | Multiply | Divide

data ArithmeticError
  = DivisionByZero
  | NonFiniteOperand
  | NonFiniteResult

derive instance Eq ArithmeticError

instance Show ArithmeticError where
  show DivisionByZero = "DivisionByZero"
  show NonFiniteOperand = "NonFiniteOperand"
  show NonFiniteResult = "NonFiniteResult"

evaluate :: Operation -> Number -> Number -> Either ArithmeticError Number
evaluate operation left right
  | not (isFinite left && isFinite right) = Left NonFiniteOperand
  | otherwise =
      case operation of
        Add -> checked (left + right)
        Subtract -> checked (left - right)
        Multiply -> checked (left * right)
        Divide
          | right == 0.0 -> Left DivisionByZero
          | otherwise -> checked (left / right)
      where
      checked result
        | isFinite result = Right result
        | otherwise = Left NonFiniteResult
