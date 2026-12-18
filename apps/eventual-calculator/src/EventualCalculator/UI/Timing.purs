module EventualCalculator.UI.Timing where

import Prelude

import Data.Int (toNumber)
import EventualCalculator.UI.Number (formatNumber)

-- Durations are expressed in ticks so every action falls on a timer boundary.
timing :: { tickMs :: Int, readTicks :: Int, osakaSyncTicks :: Int, nagoyaSyncTicks :: Int, syncFlashTicks :: Int }
timing =
  { tickMs: 200
  , readTicks: 4
  , osakaSyncTicks: 25
  , nagoyaSyncTicks: 40
  , syncFlashTicks: 3
  }

cycleTicks :: Int
cycleTicks = lcm timing.readTicks (lcm timing.osakaSyncTicks timing.nagoyaSyncTicks)

elapsedMs :: Int -> Int
elapsedMs ticks = ticks * timing.tickMs

secondsLabel :: Int -> String
secondsLabel ticks = formatNumber (toNumber (elapsedMs ticks) / 1000.0) <> "秒"
