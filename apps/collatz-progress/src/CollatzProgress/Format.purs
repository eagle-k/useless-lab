-- | Text for numbers whose size ranges from 100 % down to 10^-1000 %.
module CollatzProgress.Format
  ( Percent
  , formatPercent
  , percentText
  , formatValue
  , formatDuration
  , formatRemaining
  , formatOverdue
  , formatSeconds
  ) where

import Prelude

import CollatzProgress.PositiveBigInt (PositiveBigInt)
import CollatzProgress.PositiveBigInt as N
import Data.Int (floor, toNumber)
import Data.Maybe (Maybe(..))
import Data.Number (ln10, log, pow)
import Data.Number.Format (fixed, precision, toStringWith)
import Data.String as String
import NumberFormat (formatNumberWith)

-- | `mantissa × 10^exponent` %, or just `mantissa` % when the exponent is absent.
type Percent = { mantissa :: String, exponent :: Maybe Int }

-- | Three significant digits. Plain decimals down to 0.001 %, scientific below.
formatPercent :: Number -> Percent
formatPercent lp
  | lp >= -3.0 = { mantissa: formatNumberWith (precision 3) (pow 10.0 lp), exponent: Nothing }
  | otherwise =
      let
        e = floor lp
        m = formatNumberWith (precision 3) (pow 10.0 (lp - toNumber e))
      in
        -- Rounding can carry the mantissa up to 10.
        if m == "10" then { mantissa: "1", exponent: Just (e + 1) }
        else { mantissa: m, exponent: Just e }

percentText :: Percent -> String
percentText p = case p.exponent of
  Nothing -> p.mantissa <> "%"
  Just e -> p.mantissa <> " × 10^" <> show e <> "%"

-- | Long values keep their head and tail with the digit count.
formatValue :: PositiveBigInt -> String
formatValue n =
  let
    s = N.toString n
    len = String.length s
  in
    if len <= 24 then s
    else String.take 10 s <> "…" <> String.drop (len - 6) s <> "（" <> show len <> "桁）"

formatDuration :: Number -> String
formatDuration ms = "約" <> durationBody ms

durationBody :: Number -> String
durationBody ms =
  let
    s = ms / 1000.0
  in
    if s < 60.0 then toStringWith (fixed 1) s <> "秒"
    else if s < 3600.0 then roundTo (s / 60.0) <> "分"
    else if s < 86400.0 then roundTo (s / 3600.0) <> "時間"
    else if s < 31557600.0 then roundTo (s / 86400.0) <> "日"
    else
      let
        years = s / 31557600.0
      in
        if years < 1.0e6 then roundTo years <> "年"
        else scientific (log years / ln10) <> "年"
  where
  roundTo x = formatNumberWith (precision 3) x

-- | A duration given as log10 of milliseconds. Beyond what Number holds,
-- | years are written as `mantissa × 10^exponent` like `formatDuration` does.
formatRemaining :: Number -> String
formatRemaining log10Ms = "約" <> remainingBody log10Ms

-- | A negative duration, given as log10 of its magnitude in milliseconds.
formatOverdue :: Number -> String
formatOverdue log10Ms = "約−" <> remainingBody log10Ms

remainingBody :: Number -> String
remainingBody log10Ms
  | log10Ms < 300.0 = durationBody (pow 10.0 log10Ms)
  | otherwise = scientific (log10Ms - 3.0 - log 31557600.0 / ln10) <> "年"

-- | `mantissa × 10^exponent` with three significant digits, from a log10 value.
scientific :: Number -> String
scientific log10Value =
  let
    e = floor log10Value
    m = formatNumberWith (precision 3) (pow 10.0 (log10Value - toNumber e))
  in
    -- Rounding can carry the mantissa up to 10.
    if m == "10" then "1 × 10^" <> show (e + 1)
    else m <> " × 10^" <> show e

formatSeconds :: Number -> String
formatSeconds ms = formatNumberWith (fixed 1) (ms / 1000.0)
