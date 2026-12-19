module Test.CollatzProgress.Run (spec) where

import Prelude

import CollatzProgress.PositiveBigInt as N
import CollatzProgress.Run (Estimate(..))
import CollatzProgress.Run as Run
import Data.Array as Array
import Data.Foldable (and)
import Data.Maybe (Maybe(..))
import Data.Number (abs, ln10, log, pow)
import Data.String.CodeUnits (fromCharArray)
import Test.CollatzProgress.Helpers (finish, nat)
import Test.QuickCheck (quickCheckGen', (<?>))
import Test.QuickCheck.Gen (chooseInt)
import Test.Spec (Spec, describe, it)
import Test.Spec.Assertions (shouldEqual)
import Effect.Class (liftEffect)

close :: Number -> Number -> Boolean
close a b = abs (a - b) < 1.0e-9

spec :: Spec Unit
spec = describe "Run" do
  it "starts at 100 / n percent" do
    close (Run.logPercent (nat "1")) 2.0 `shouldEqual` true
    close (Run.logPercent (nat "16")) (2.0 - 4.0 * log 2.0 / ln10) `shouldEqual` true

  it "finishes 27 in 111 steps after peaking at 9232" do
    let run = finish (nat "27")
    run.steps `shouldEqual` 111
    N.toString run.peak `shouldEqual` "9232"
    run.estimate `shouldEqual` Finished
    Array.length (Run.points run) `shouldEqual` 112

  it "always ends by doubling from 6.25 % to 100 %" do
    let
      lastFive n = map (\p -> p.logPercent) (Array.takeEnd 5 (Run.points (finish (nat n))))
      expected = map (\v -> Run.logPercent (nat v)) [ "16", "8", "4", "2", "1" ]
    lastFive "27" `shouldEqual` expected
    lastFive "77031" `shouldEqual` expected
    lastFive "18446744073709551616" `shouldEqual` expected

  it "starts partway along the doubling at 2, 4 and 8" do
    let percents n = map (\p -> p.logPercent) (Run.points (finish (nat n)))
    percents "2" `shouldEqual` map (\v -> Run.logPercent (nat v)) [ "2", "1" ]
    percents "8" `shouldEqual` map (\v -> Run.logPercent (nat v)) [ "8", "4", "2", "1" ]

  it "thins a long history but keeps the start and the latest point" do
    let
      long = nat ("1" <> power10 999)
      check k = do
        let
          run = advanceTimes k (Run.start long)
          ps = Run.points run
          times = map _.elapsedMs ps
        -- Bounded, yet never thinned below half the budget.
        (Array.length ps <= Run.maxPoints && Array.length ps > Run.maxPoints / 2) `shouldEqual` true
        map _.elapsedMs (Array.head ps) `shouldEqual` Just 0.0
        Array.last ps `shouldEqual` Just { elapsedMs: run.elapsedMs, logPercent: Run.logPercent run.current }
        and (Array.zipWith (<) times (Array.drop 1 times)) `shouldEqual` true
    check 3998
    check 3999
    check 4000
    check 4001
    check 9001

  it "starts finished at 1" do
    let run = Run.start (nat "1")
    Run.isFinished run `shouldEqual` true
    run.estimate `shouldEqual` Finished
    (Run.advance 1.0 run).steps `shouldEqual` 0

  it "accumulates elapsed time per step" do
    let run = Run.advance 50.0 (Run.advance 200.0 (Run.start (nat "27")))
    run.elapsedMs `shouldEqual` 250.0
    map _.elapsedMs (Run.points run) `shouldEqual` [ 0.0, 200.0, 250.0 ]

  it "estimates by naive extrapolation, backwards in time when receding" do
    -- 27 → 82: progress drops from 100/27 % to 100/82 % in 100 ms,
    -- so at that pace 100 % lay (100 − 100/82) / (100/27 − 100/82) × 100 ms ago.
    case (Run.advance 100.0 (Run.start (nat "27"))).estimate of
      Receding log10Ms ->
        close log10Ms (log ((100.0 - 100.0 / 82.0) / (100.0 / 27.0 - 100.0 / 82.0) * 100.0) / ln10) `shouldEqual` true
      other -> show other `shouldEqual` "Receding"
    -- 8 → 4: 12.5 % → 25 % in 100 ms, so 75 % more takes 600 ms.
    case (Run.advance 100.0 (Run.start (nat "8"))).estimate of
      Remaining log10Ms -> close (pow 10.0 log10Ms) 600.0 `shouldEqual` true
      other -> show other `shouldEqual` "Remaining"

  it "still sees progress when 100 / n underflows Number" do
    -- 2 × 10^399 → 10^399: progress doubles, though both are below 10^-324 %.
    let
      big = nat ("2" <> power10 399)
      after = Run.advance 100.0 (Run.start big)
    case after.estimate of
      Remaining log10Ms -> do
        -- Gaining 10^-397 / 2 % per 100 ms leaves about 2 × 10^401 ms.
        close log10Ms (401.0 + log 2.0 / ln10) `shouldEqual` true
      other -> show other `shouldEqual` "Remaining"
    -- 10^399 + 1 is odd: 3n + 1 still recedes, by 1 − 1/3 of 10^-397 % per 100 ms,
    -- so 100 % lay about 1.5 × 10^401 ms ago.
    case (Run.advance 100.0 (Run.start (nat ("1" <> power10 398 <> "1")))).estimate of
      Receding log10Ms -> close log10Ms (401.0 + log 1.5 / ln10) `shouldEqual` true
      other -> show other `shouldEqual` "Receding"

  it "doubles progress on even steps and cuts it on odd steps" do
    liftEffect $ quickCheckGen' 300 do
      k <- chooseInt 2 1000000
      let
        before = Run.logPercent (nat (show k))
        after = (Run.advance 1.0 (Run.start (nat (show k)))).history.points
        next = case Array.head (Array.fromFoldable after) of
          Just p -> p.logPercent
          Nothing -> before
      pure $
        ( if k `mod` 2 == 0 then abs (next - before - log 2.0 / ln10) < 1.0e-9
          else next < before
        ) <?> ("k = " <> show k)

advanceTimes :: Int -> Run.Run -> Run.Run
advanceTimes k run
  | k <= 0 = run
  | otherwise = advanceTimes (k - 1) (Run.advance 1.0 run)

power10 :: Int -> String
power10 k = fromCharArray (Array.replicate k '0')
