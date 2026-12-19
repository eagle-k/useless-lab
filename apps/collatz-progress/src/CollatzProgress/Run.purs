-- | One run of the progress bar: the Collatz sequence from the task size down to 1.
module CollatzProgress.Run
  ( Point
  , Estimate(..)
  , Run
  , logPercent
  , start
  , advance
  , isFinished
  , points
  ) where

import Prelude

import CollatzProgress.PositiveBigInt (PositiveBigInt)
import CollatzProgress.PositiveBigInt as N
import Data.Array as Array
import Data.List (List(..), (:))
import Data.List as List
import Data.Number (ln10, log, pow)

type Point = { elapsedMs :: Number, logPercent :: Number }

-- | A naive remaining-time estimate from the most recent step, as real progress bars do.
-- | `Remaining` holds log10 of the milliseconds, since huge tasks overflow Number.
-- | When progress drops, the same extrapolation runs backwards in time:
-- | `Receding` holds log10 of how many milliseconds ago the run would have finished.
data Estimate
  = NoEstimate
  | Remaining Number
  | Receding Number
  | Finished

derive instance Eq Estimate

instance Show Estimate where
  show = case _ of
    NoEstimate -> "NoEstimate"
    Remaining log10Ms -> "(Remaining " <> show log10Ms <> ")"
    Receding log10Ms -> "(Receding " <> show log10Ms <> ")"
    Finished -> "Finished"

type Run =
  { start :: PositiveBigInt
  , current :: PositiveBigInt
  , steps :: Int
  , elapsedMs :: Number
  , peak :: PositiveBigInt
  , estimate :: Estimate
  -- Newest first, so each step is O(1).
  , history :: List Point
  }

-- | log10 of the progress in percent: progress = 100 / n %.
logPercent :: PositiveBigInt -> Number
logPercent n = 2.0 - N.log10 n

start :: PositiveBigInt -> Run
start n =
  { start: n
  , current: n
  , steps: 0
  , elapsedMs: 0.0
  , peak: n
  , estimate: if N.isOne n then Finished else NoEstimate
  , history: { elapsedMs: 0.0, logPercent: logPercent n } : Nil
  }

isFinished :: Run -> Boolean
isFinished run = N.isOne run.current

-- | Take one step that lasts `dtMs` of elapsed time. A finished run stays as it is.
-- | Progress below about 10^-324 % underflows Number, so compare in log space.
advance :: Number -> Run -> Run
advance dtMs run
  | isFinished run = run
  | otherwise =
      let
        next = N.step run.current
        elapsedMs = run.elapsedMs + dtMs
        before = logPercent run.current
        after = logPercent next
        estimate
          | N.isOne next = Finished
          | after > before = Remaining (log10RemainingMs dtMs before after)
          | otherwise = Receding (log10OverdueMs dtMs before after)
      in
        run
          { current = next
          , steps = run.steps + 1
          , elapsedMs = elapsedMs
          , peak = max run.peak next
          , estimate = estimate
          , history = { elapsedMs, logPercent: after } : run.history
          }

-- | log10 of `dtMs × (100 − a) / (a − b)` for a = 10^after, b = 10^before,
-- | rewritten as `dtMs × (10^(2−after) − 1) / (1 − 10^(before−after))`
-- | and kept in log space so neither term overflows nor underflows.
log10RemainingMs :: Number -> Number -> Number -> Number
log10RemainingMs dtMs before after =
  let
    x = 2.0 - after
  in
    log10 dtMs + x + log10 (1.0 - pow 10.0 (-x)) - log10 (1.0 - pow 10.0 (before - after))
  where
  log10 v = log v / ln10

-- | log10 of `−dtMs × (100 − a) / (a − b)` for a = 10^after < b = 10^before:
-- | the extrapolated time to 100 %, which is negative when progress drops.
-- | Rewritten as `dtMs × (10^(2−after) − 1) / (10^(before−after) − 1)`.
log10OverdueMs :: Number -> Number -> Number -> Number
log10OverdueMs dtMs before after =
  let
    x = 2.0 - after
    d = before - after
  in
    log10 dtMs + x + log10 (1.0 - pow 10.0 (-x)) - d - log10 (1.0 - pow 10.0 (-d))
  where
  log10 v = log v / ln10

-- | The chart points in time order.
points :: Run -> Array Point
points = Array.reverse <<< List.toUnfoldable <<< _.history
