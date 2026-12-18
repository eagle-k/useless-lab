module EventualCalculator.UI.Number (formatNumber) where

import Data.Maybe (fromMaybe)
import Data.Number (fromString)
import Data.Number.Format (precision, toString, toStringWith)

-- Keep floating-point noise out of the UI without changing stored values.
formatNumber :: Number -> String
formatNumber value =
  toString (fromMaybe value (fromString (toStringWith (precision 15) value)))
