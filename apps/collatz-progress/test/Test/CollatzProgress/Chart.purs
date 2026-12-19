module Test.CollatzProgress.Chart (spec) where

import Prelude

import CollatzProgress.Run (Point)
import CollatzProgress.Run as Run
import CollatzProgress.UI.Chart as Chart
import CollatzProgress.UI.State (Scale(..))
import Data.Array as Array
import Data.Foldable (all, for_)
import Data.Maybe (Maybe(..), fromMaybe)
import Data.Number (isFinite)
import Effect.Class (liftEffect)
import Test.CollatzProgress.Helpers (finish, nat)
import Test.QuickCheck ((<?>), quickCheckGen')
import Test.QuickCheck.Gen (Gen, arrayOf1, choose)
import Data.Array.NonEmpty as NonEmpty
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)

f :: Chart.Frame
f = Chart.frame

edge :: { top :: Number, bottom :: Number, left :: Number, right :: Number }
edge = { top: f.top, bottom: f.height - f.bottom, left: f.left, right: f.width - f.right }

inside :: { x :: Number, y :: Number } -> Boolean
inside p = isFinite p.x && isFinite p.y && edge.left <= p.x && p.x <= edge.right && edge.top <= p.y && p.y <= edge.bottom

genPoints :: Gen (Array Point)
genPoints = do
  ps <- arrayOf1 do
    elapsedMs <- choose 0.0 1.0e7
    -- From far below 10^-324 % up to 100 %.
    logPercent <- choose (-2000.0) 2.0
    pure { elapsedMs, logPercent }
  pure (NonEmpty.toArray ps)

spec :: Spec Unit
spec = describe "Chart" do
  it "puts 100 % at the top edge on both scales" do
    for_ [ Logarithmic, Linear ] \scale -> do
      let plot = Chart.plot scale 2.0 [ { elapsedMs: 0.0, logPercent: Run.logPercent (nat "8") }, { elapsedMs: 100.0, logPercent: 2.0 } ]
      map _.y (Array.last plot.points) `shouldEqual` Just edge.top
      map _.position (Array.last plot.yTicks) `shouldEqual` Just edge.top

  it "keeps every point and tick inside the plot area" do
    liftEffect $ quickCheckGen' 300 do
      ps <- genPoints
      lowest <- choose (-2000.0) 2.0
      let
        ok scale =
          let
            plot = Chart.plot scale lowest ps
          in
            all inside plot.points
              && all (\t -> edge.top <= t.position && t.position <= edge.bottom) plot.yTicks
              && all (\t -> edge.left <= t.position && t.position <= edge.right) plot.xTicks
      pure $ (ok Logarithmic && ok Linear) <?> ("lowest = " <> show lowest <> ", points = " <> show ps)

  it "spans tiny progress on the log scale" do
    -- 10^-998 %: far below what Number can hold as a plain percentage.
    let plot = Chart.plot Logarithmic (-998.0) [ { elapsedMs: 0.0, logPercent: -998.0 }, { elapsedMs: 1.0, logPercent: 2.0 } ]
    map _.y plot.points `shouldEqual` [ edge.bottom, edge.top ]
    all (\t -> isFinite t.position) plot.yTicks `shouldEqual` true
    map _.label (Array.head plot.yTicks) `shouldEqual` Just "10^-998%"

  it "scales to the lowest progress even when thinning dropped it" do
    let
      ps = [ { elapsedMs: 0.0, logPercent: 0.0 }, { elapsedMs: 1.0, logPercent: 2.0 } ]
      withLow = Chart.plot Logarithmic (-10.0) ps
      drawnLow = Chart.plot Logarithmic 2.0 (Array.insertAt 1 { elapsedMs: 0.5, logPercent: -10.0 } ps # fromMaybe ps)
    map _.label (Array.head withLow.yTicks) `shouldEqual` Just "10^-10%"
    withLow.yTicks `shouldEqual` drawnLow.yTicks

  it "ends the line at the right edge and at 100 %" do
    let
      run = finish (nat "837799")
      plot = Chart.plot Logarithmic (Run.logPercent run.peak) (Run.points run)
    Array.last plot.points `shouldEqual` Just { x: edge.right, y: edge.top }
