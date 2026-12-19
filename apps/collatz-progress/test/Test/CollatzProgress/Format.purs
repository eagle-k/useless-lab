module Test.CollatzProgress.Format (spec) where

import Prelude

import CollatzProgress.Format (formatDuration, formatRemaining, formatPercent, formatSeconds, formatValue, percentText)
import CollatzProgress.Run as Run
import Data.Maybe (Maybe(..))
import Data.Number (ln10, log)
import Test.CollatzProgress.Helpers (nat)
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

pct :: String -> String
pct = percentText <<< formatPercent <<< Run.logPercent <<< nat

spec :: Spec Unit
spec = describe "Format" do
  it "shows three significant digits without trailing zeros" do
    pct "1" `shouldEqual` "100%"
    pct "2" `shouldEqual` "50%"
    pct "3" `shouldEqual` "33.3%"
    pct "16" `shouldEqual` "6.25%"
    pct "27" `shouldEqual` "3.7%"
    pct "9232" `shouldEqual` "0.0108%"

  it "switches to powers of ten below 0.001 %" do
    pct "100000" `shouldEqual` "0.001%"
    pct "100001" `shouldEqual` "1 × 10^-3%"
    formatPercent (Run.logPercent (nat "300000")) `shouldEqual` { mantissa: "3.33", exponent: Just (-4) }
    pct "100000000000000000000" `shouldEqual` "1 × 10^-18%"

  it "carries a mantissa rounded up to 10" do
    -- 100 / 100050 ≈ 9.995e-4
    pct "100050" `shouldEqual` "1 × 10^-3%"

  it "shortens long values" do
    formatValue (nat "9232") `shouldEqual` "9232"
    formatValue (nat "1234567890123456789012345678901") `shouldEqual` "1234567890…678901（31桁）"

  it "names durations from seconds to years" do
    formatDuration 3200.0 `shouldEqual` "約3.2秒"
    formatDuration 90000.0 `shouldEqual` "約1.5分"
    formatDuration 7200000.0 `shouldEqual` "約2時間"
    formatDuration (3.0 * 31557600000.0) `shouldEqual` "約3年"

  it "writes a million years or more as a power of ten" do
    formatDuration (999999.0 * 31557600000.0) `shouldEqual` "約1000000年"
    formatDuration (1.0e6 * 31557600000.0) `shouldEqual` "約1 × 10^6年"

  it "writes remaining times beyond Number in log space" do
    formatRemaining (log 3200.0 / ln10) `shouldEqual` "約3.2秒"
    -- 10^400 ms ≈ 3.17 × 10^389 years.
    formatRemaining 400.0 `shouldEqual` "約3.17 × 10^389年"

  it "formats chart seconds without padding, including scientific notation" do
    formatSeconds 2000.0 `shouldEqual` "2"
    formatSeconds 2100.0 `shouldEqual` "2.1"
    formatSeconds 1.0 `shouldEqual` "0"
    formatSeconds 1.0e24 `shouldEqual` "1e+21"
