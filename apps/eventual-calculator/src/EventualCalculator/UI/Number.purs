module EventualCalculator.UI.Number (formatNumber) where

import Data.Number.Format (precision)
import NumberFormat (formatNumberWith)

-- Keep floating-point noise out of the UI without changing stored values.
formatNumber :: Number -> String
formatNumber = formatNumberWith (precision 15)
