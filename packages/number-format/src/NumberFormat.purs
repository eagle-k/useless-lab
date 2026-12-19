module NumberFormat (formatNumberWith) where

import Prelude

import Data.Maybe (fromMaybe)
import Data.Number (fromString)
import Data.Number.Format (Format, toString, toStringWith)

-- | Round for display, then remove padding and normalize scientific notation.
-- | Stored values are unaffected; callers choose the rounding precision.
formatNumberWith :: Format -> Number -> String
formatNumberWith format value = normalize (toStringWith format value)

normalize :: String -> String
normalize value = fromMaybe value (map toString (fromString value))
