-- | Geometry of the progress chart: elapsed time across, progress up.
module CollatzProgress.UI.Chart
  ( Frame
  , frame
  , Tick
  , Plot
  , plot
  ) where

import Prelude

import CollatzProgress.Run (Point)
import CollatzProgress.UI.State (Scale(..))
import CollatzProgress.Format (formatSeconds)
import Data.Array as Array
import Data.Foldable (foldl)
import Data.Int (ceil, floor, toNumber)
import Data.Number (pow)
import Data.Number.Format (fixed, toStringWith)

type Frame = { width :: Number, height :: Number, left :: Number, right :: Number, top :: Number, bottom :: Number }

frame :: Frame
frame = { width: 640.0, height: 280.0, left: 56.0, right: 16.0, top: 16.0, bottom: 36.0 }

type Tick = { position :: Number, label :: String }

type Plot = { points :: Array { x :: Number, y :: Number }, xTicks :: Array Tick, yTicks :: Array Tick }

-- | `lowest` is log10 of the lowest progress so far in percent. The points are already
-- | thinned by `Run.points` and may miss that low point, but the scale should not.
plot :: Scale -> Number -> Array Point -> Plot
plot scale lowestSoFar raw =
  let
    maxT = max 1.0 (foldl (\m p -> max m p.elapsedMs) 0.0 raw)
    plotW = frame.width - frame.left - frame.right
    plotH = frame.height - frame.top - frame.bottom
    -- Divide first so the latest point lands exactly on the right edge.
    x t = frame.left + plotW * (t / maxT)
    lowest = foldl (\m p -> min m p.logPercent) (min 2.0 lowestSoFar) raw
    -- Log scale: whole powers of ten from below the lowest point up to 100 %.
    logBottom = toNumber (min 1 (floor lowest))
    yFrac lp = case scale of
      Linear -> pow 10.0 lp / 100.0
      Logarithmic -> (lp - logBottom) / (2.0 - logBottom)
    yAt frac = frame.top + plotH * (1.0 - frac)
    y lp = yAt (yFrac lp)
    xTicks = map (\k -> let t = maxT * toNumber k / 4.0 in { position: x t, label: formatSeconds t }) (Array.range 0 4)
    yTicks = case scale of
      Linear -> map (\k -> { position: yAt (toNumber k / 100.0), label: show k <> "%" }) [ 0, 25, 50, 75, 100 ]
      Logarithmic ->
        let
          bottom = floor logBottom
          stride = max 1 (ceil (toNumber (2 - bottom) / 5.0))
          exps = Array.filter (\e -> (2 - e) `mod` stride == 0) (Array.range bottom 2)
        in
          map (\e -> { position: y (toNumber e), label: expLabel e }) exps
  in
    { points: map (\p -> { x: x p.elapsedMs, y: y p.logPercent }) raw, xTicks, yTicks }

expLabel :: Int -> String
expLabel e
  | e >= 0 = show (floor (pow 10.0 (toNumber e))) <> "%"
  | e >= -3 = toStringWith (fixed (-e)) (pow 10.0 (toNumber e)) <> "%"
  | otherwise = "10^" <> show e <> "%"
