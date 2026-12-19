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
import Data.Maybe (Maybe(..))
import Data.Number (ln10, log, pow)
import Data.Number.Format (fixed, toStringWith)

type Frame = { width :: Number, height :: Number, left :: Number, right :: Number, top :: Number, bottom :: Number }

frame :: Frame
frame = { width: 640.0, height: 280.0, left: 56.0, right: 16.0, top: 16.0, bottom: 36.0 }

type Tick = { position :: Number, label :: String }

type Plot = { points :: Array { x :: Number, y :: Number }, xTicks :: Array Tick, yTicks :: Array Tick }

-- | Browsers draw a few thousand points without trouble; thin out beyond that.
maxPoints :: Int
maxPoints = 4000

plot :: Scale -> Array Point -> Plot
plot scale raw =
  let
    sampled = thin raw
    maxT = max 1.0 (foldl (\m p -> max m p.elapsedMs) 0.0 raw)
    plotW = frame.width - frame.left - frame.right
    plotH = frame.height - frame.top - frame.bottom
    x t = frame.left + plotW * t / maxT
    lowest = foldl (\m p -> min m p.logPercent) 2.0 raw
    -- Log scale: whole powers of ten from below the lowest point up to 100 %.
    logBottom = toNumber (min 1 (floor lowest))
    yFrac lp = case scale of
      Linear -> pow 10.0 lp / 100.0
      Logarithmic -> (lp - logBottom) / (2.0 - logBottom)
    y lp = frame.top + plotH * (1.0 - yFrac lp)
    xTicks = map (\k -> let t = maxT * toNumber k / 4.0 in { position: x t, label: formatSeconds t }) (Array.range 0 4)
    yTicks = case scale of
      Linear -> map (\k -> { position: y (if k == 0 then -1000.0 else log10 (toNumber k)), label: show k <> "%" }) [ 0, 25, 50, 75, 100 ]
      Logarithmic ->
        let
          bottom = floor logBottom
          stride = max 1 (ceil (toNumber (2 - bottom) / 5.0))
          exps = Array.filter (\e -> (2 - e) `mod` stride == 0) (Array.range bottom 2)
        in
          map (\e -> { position: y (toNumber e), label: expLabel e }) exps
  in
    { points: map (\p -> { x: x p.elapsedMs, y: y p.logPercent }) sampled, xTicks, yTicks }
  where
  log10 v = log v / ln10

expLabel :: Int -> String
expLabel e
  | e >= 0 = show (floor (pow 10.0 (toNumber e))) <> "%"
  | e >= -3 = toStringWith (fixed (-e)) (pow 10.0 (toNumber e)) <> "%"
  | otherwise = "10^" <> show e <> "%"

thin :: Array Point -> Array Point
thin ps =
  let
    n = Array.length ps
    stride = ceil (toNumber n / toNumber maxPoints)
  in
    if n <= maxPoints then ps
    else Array.mapMaybe (\i -> if i `mod` stride == 0 || i == n - 1 then Array.index ps i else Nothing) (Array.range 0 (n - 1))

