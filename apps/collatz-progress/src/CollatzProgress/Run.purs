-- | One run of the progress bar: the Collatz sequence from the task size down to 1.
module CollatzProgress.Run
  ( Point
  , Estimate(..)
  , Run
  , History
  , logPercent
  , start
  , advance
  , isFinished
  , maxPoints
  , points
  ) where

import Prelude

import CollatzProgress.PositiveBigInt (PositiveBigInt)
import CollatzProgress.PositiveBigInt as N
import Data.Array as Array
import Data.List (List(..), (:))
import Data.List as List
import Data.FunctorWithIndex (mapWithIndex)
import Data.Maybe (Maybe(..))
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
  , history :: History
  }

-- | The chart history, thinned as the run goes on so memory and drawing stay bounded.
-- | It holds the points of steps 0, stride, 2 × stride, … up to the latest such step,
-- | newest first so each step is O(1) amortized.
type History = { points :: List Point, length :: Int, stride :: Int }

-- | Upper bound on `points`, including the latest point.
maxPoints :: Int
maxPoints = 4000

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
  , history: { points: { elapsedMs: 0.0, logPercent: logPercent n } : Nil, length: 1, stride: 1 }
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
          , history = record (run.steps + 1) { elapsedMs, logPercent: after } run.history
          }

-- | Keep the point of step `k` if it falls on the stride. When full, keep every other
-- | point from step 0 and double the stride; one slot stays free for the latest point.
record :: Int -> Point -> History -> History
record k p h
  | k `mod` h.stride /= 0 = h
  | h.length < maxPoints - 1 = h { points = p : h.points, length = h.length + 1 }
  | otherwise = record k p (halve h)

halve :: History -> History
halve h =
  let
    -- Newest first: position i holds step (length − 1 − i) × stride.
    keep = List.catMaybes (mapWithIndex (\i p -> if (h.length - 1 - i) `mod` 2 == 0 then Just p else Nothing) h.points)
  in
    { points: keep, length: List.length keep, stride: 2 * h.stride }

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

-- | The chart points in time order, at most `maxPoints`. The latest point is always last.
points :: Run -> Array Point
points run =
  let
    kept = Array.reverse (List.toUnfoldable run.history.points)
  in
    if run.steps `mod` run.history.stride == 0 then kept
    else Array.snoc kept { elapsedMs: run.elapsedMs, logPercent: logPercent run.current }
