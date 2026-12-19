module CollatzProgress.Component (component) where

import Prelude

import CollatzProgress.Format (formatOverdue, formatRemaining, formatPercent, formatValue, percentText)
import CollatzProgress.Run (Estimate(..))
import CollatzProgress.Run as Run
import CollatzProgress.UI.Chart.View as ChartView
import CollatzProgress.UI.State as UI
import Data.Int (toNumber)
import Data.Maybe (Maybe(..))
import Data.Number (pow)
import Data.Number.Format (fixed, toStringWith)
import Effect.Aff (Milliseconds(..), delay)
import Effect.Aff.Class (class MonadAff)
import Halogen as H
import Halogen.HTML as HH
import Halogen.HTML.Events as HE
import Halogen.HTML.Properties as HP

data Action = Dispatch UI.Action

component :: forall query input output m. MonadAff m => String -> H.Component query input output m
component logoUrl = H.mkComponent
  { initialState: const UI.initialState
  , render
  , eval: H.mkEval H.defaultEval { handleAction = handleAction }
  }
  where
  handleAction (Dispatch action) = do
    before <- H.get
    H.modify_ (UI.update action)
    after <- H.get
    when (after.status == UI.Running && after.generation /= before.generation) do
      void $ H.fork (loop after.generation)

  -- Each timer belongs to one generation and stops once the state moves on.
  loop generation = do
    state <- H.get
    when (state.status == UI.Running && state.generation == generation) do
      H.liftAff $ delay (Milliseconds (toNumber (UI.pace state.speed).intervalMs))
      current <- H.get
      when (current.status == UI.Running && current.generation == generation) do
        H.modify_ (UI.update UI.Tick)
        loop generation

  render state = HH.main_
    [ HH.header [ cls "page-header" ]
        [ HH.img [ HP.src logoUrl, HP.alt "", HP.width 48, HP.height 48 ]
        , HH.div_
            [ HH.p [ cls "eyebrow" ] [ HH.text "COLLATZ PROGRESS BAR" ]
            , HH.h1_ [ HH.text "コラッツプログレスバー" ]
            ]
        ]
    , renderStage state
    , renderControls state
    , renderChart state
    , HH.footer_
        [ HH.p_ [ HH.text "進捗率は「100 ÷ 現在の値」% で算出します。現在の値が偶数の場合は半分に、奇数の場合は 3n+1 に更新されます。進捗率はそれぞれ2倍、およそ3分の1になります。" ]
        ]
    ]

  renderStage state =
    let
      lp = case state.run of
        Just run -> Run.logPercent run.current
        Nothing -> -1000.0
      shown = case state.run of
        Just _ -> formatPercent lp
        Nothing -> { mantissa: "0", exponent: Nothing }
      width = min 100.0 (pow 10.0 lp)
    in
      HH.section [ cls "stage", HP.attr (HH.AttrName "aria-label") "進捗率" ]
        [ HH.p [ cls "percent", HP.attr (HH.AttrName "aria-label") ("進捗率 " <> percentText shown) ] (renderPercent shown)
        , HH.div
            [ cls (if state.status == UI.Done then "track done" else "track")
            , HP.attr (HH.AttrName "role") "progressbar"
            , HP.attr (HH.AttrName "aria-valuemin") "0"
            , HP.attr (HH.AttrName "aria-valuemax") "100"
            , HP.attr (HH.AttrName "aria-valuenow") (toStringWith (fixed 6) width)
            , HP.attr (HH.AttrName "aria-valuetext") (percentText shown)
            ]
            [ HH.div [ cls "fill", HP.style ("width: " <> toStringWith (fixed 4) width <> "%") ] [] ]
        , case state.run of
            Nothing -> HH.p [ cls "estimate" ] [ HH.text "残り時間: —" ]
            Just run -> HH.p [ cls ("estimate" <> estimateClass run.estimate) ] [ HH.text (estimateText run.estimate) ]
        , HH.dl [ cls "facts" ] case state.run of
            Nothing -> []
            Just run -> facts run
        ]

  renderPercent p = case p.exponent of
    Nothing -> [ HH.text p.mantissa, HH.span [ cls "unit" ] [ HH.text "%" ] ]
    Just e ->
      [ HH.text (p.mantissa <> " × 10")
      , HH.sup_ [ HH.text (show e) ]
      , HH.span [ cls "unit" ] [ HH.text "%" ]
      ]

  facts run =
    [ fact "ステップ数" (show run.steps)
    , fact "経過時間" (toStringWith (fixed 1) (run.elapsedMs / 1000.0) <> "秒")
    , fact "現在の値" (formatValue run.current)
    , fact "最低進捗率" (percentText (formatPercent (Run.logPercent run.peak)))
    ]

  fact label value = HH.div_ [ HH.dt_ [ HH.text label ], HH.dd_ [ HH.text value ] ]

  estimateText = case _ of
    NoEstimate -> "残り時間: 計算中…"
    Remaining log10Ms -> "残り時間: " <> formatRemaining log10Ms
    Receding log10Ms ->
      "残り時間: " <> formatOverdue log10Ms <> "（このペースなら" <> formatRemaining log10Ms <> "前に完了していました）"
    Finished -> "残り時間: 0秒（完了）"

  estimateClass = case _ of
    Receding _ -> " receding"
    Finished -> " finished"
    _ -> ""

  renderControls state = HH.section [ cls "controls" ]
    [ HH.div [ cls "task" ]
        [ HH.label_
            [ HH.text "タスクの大きさ（1以上の整数）"
            , HH.input
                [ HP.type_ HP.InputText
                , HP.attr (HH.AttrName "inputmode") "numeric"
                , HP.attr (HH.AttrName "autocomplete") "off"
                , HP.value state.input
                , HE.onValueInput (Dispatch <<< UI.SetInput)
                ]
            ]
        , HH.label_
            [ HH.text "実行速度"
            , HH.select [ HE.onValueChange (Dispatch <<< UI.SetSpeed <<< UI.parseSpeed) ]
                (map (\s -> HH.option [ HP.value (UI.speedValue s), HP.selected (s == state.speed) ] [ HH.text (UI.speedLabel s) ]) UI.speeds)
            ]
        ]
    , HH.div [ cls "presets", HP.attr (HH.AttrName "role") "group", HP.attr (HH.AttrName "aria-label") "タスクの大きさのプリセット" ]
        (map (\p -> button "preset" p.label (UI.Choose p.value)) UI.presets)
    , HH.div [ cls "actions" ]
        [ case state.status of
            UI.Running -> button "primary" "一時停止" UI.Pause
            UI.Paused -> button "primary" "再開" UI.Resume
            _ -> button "primary" "開始" UI.Start
        , button "" "リセット" UI.Reset
        ]
    , HH.p [ cls "message", HP.attr (HH.AttrName "role") "status" ] [ HH.text state.message ]
    ]

  renderChart state =
    HH.section [ cls "chart" ]
      [ HH.div [ cls "chart-heading" ]
          [ HH.h2_ [ HH.text "進捗率の推移" ]
          , HH.label_
              [ HH.text "縦軸の目盛り"
              , HH.select [ HE.onValueChange (Dispatch <<< UI.SetScale <<< (\v -> if v == "log" then UI.Logarithmic else UI.Linear)) ]
                  [ HH.option [ HP.value "linear", HP.selected (state.scale == UI.Linear) ] [ HH.text "線形目盛" ]
                  , HH.option [ HP.value "log", HP.selected (state.scale == UI.Logarithmic) ] [ HH.text "対数目盛" ]
                  ]
              ]
          ]
      , ChartView.render (maybe [] Run.points state.run) state.scale
      ]

  button extra label action = HH.button
    [ HP.type_ HP.ButtonButton, cls extra, HE.onClick (const (Dispatch action)) ]
    [ HH.text label ]

  maybe d f = case _ of
    Just x -> f x
    Nothing -> d

cls :: forall r i. String -> HP.IProp (class :: String | r) i
cls name = HP.class_ (HH.ClassName name)
