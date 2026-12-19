module Test.CollatzProgress.Helpers where

import Prelude

import CollatzProgress.PositiveBigInt (PositiveBigInt)
import CollatzProgress.PositiveBigInt as N
import CollatzProgress.Run (Run)
import CollatzProgress.Run as Run
import Data.Either (Either(..))
import Partial.Unsafe (unsafeCrashWith)

nat :: String -> PositiveBigInt
nat s = case N.parse s of
  Right n -> n
  Left e -> unsafeCrashWith ("bad test number " <> s <> ": " <> show e)

-- | Run to completion with 1 ms per step.
finish :: PositiveBigInt -> Run
finish = go <<< Run.start
  where
  go r = if Run.isFinished r then r else go (Run.advance 1.0 r)
