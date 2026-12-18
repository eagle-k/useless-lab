module EventualCalculator.Component (component) where

import Prelude

import Control.Monad.Rec.Class (forever)
import Data.Foldable (for_)
import Data.Maybe (Maybe(..))
import Data.Int (toNumber)
import Effect.Aff (Milliseconds(..), delay)
import Effect.Aff.Class (class MonadAff)
import EventualCalculator.Arithmetic as A
import EventualCalculator.Model as M
import EventualCalculator.UI.Number (formatNumber)
import EventualCalculator.UI.State as UI
import EventualCalculator.UI.Timing as Timing
import Halogen as H
import Halogen.HTML as HH
import Halogen.HTML.Events as HE
import Halogen.HTML.Properties as HP

data Action = Initialize | Dispatch UI.Action

component :: forall query input output m. MonadAff m => String -> H.Component query input output m
component logoUrl = H.mkComponent
  { initialState: const { ui: UI.initialState, timer: Nothing }
  , render: render <<< _.ui
  , eval: H.mkEval H.defaultEval
      { initialize = Just Initialize
      , handleAction = handleAction
      }
  }
  where
  startTimer = do
    state <- H.get
    case state.timer of
      Just _ -> pure unit
      Nothing -> do
        timer <- H.fork $ forever do
          H.liftAff $ delay (Milliseconds (toNumber Timing.timing.tickMs))
          H.modify_ (\current -> current { ui = UI.update UI.Tick current.ui })
        H.modify_ (_ { timer = Just timer })

  handleAction = case _ of
    Initialize -> startTimer
    Dispatch action -> do
      before <- H.get
      H.modify_ (\current -> current { ui = UI.update action current.ui })
      after <- H.get
      when (before.ui.mode /= after.ui.mode) case after.ui.mode of
        UI.Manual -> do
          for_ after.timer H.kill
          H.modify_ (_ { timer = Nothing })
        UI.Automatic -> startTimer

  render state = HH.main_
    [ HH.header [ HP.class_ (HH.ClassName "page-header") ]
        [ HH.img [ HP.src logoUrl, HP.alt "", HP.width 48, HP.height 48 ]
        , HH.div_
            [ HH.p [ HP.class_ (HH.ClassName "eyebrow") ] [ HH.text "EVENTUAL CALCULATOR" ]
            , HH.h1_ [ HH.text "結果整合性電卓" ]
            ]
        ]
    , HH.div [ HP.class_ (HH.ClassName "workspace") ]
        [ HH.section [ HP.class_ (HH.ClassName "calculator"), HP.attr (HH.AttrName "aria-label") "電卓" ]
            [ renderResult state, renderCalculator state ]
        , renderReplicas state
        ]
    , renderLog state
    ]

  renderResult state = HH.div
    [ HP.class_ (HH.ClassName "display")
    , HP.attr (HH.AttrName "role") "group"
    , HP.attr (HH.AttrName "aria-labelledby") "display-label"
    ]
    [ HH.p [ HP.id "display-label", HP.class_ (HH.ClassName "eyebrow") ] [ HH.text "DISPLAY / 表示中の結果" ]
    , HH.div [ HP.class_ (HH.ClassName "result") ]
        [ HH.text (formatNumber state.model.displayed.value) ]
    , HH.small_ [ HH.text (UI.replicaName state.readFrom <> "から読み取り / version " <> show state.model.displayed.version) ]
    ]

  renderCalculator state = HH.div [ HP.class_ (HH.ClassName "calculator-controls") ]
    [ HH.div [ HP.class_ (HH.ClassName "expression") ]
        [ HH.label_
            [ HH.text "左の数"
            , HH.input [ HP.type_ HP.InputNumber, HP.value state.left, HE.onValueInput (Dispatch <<< UI.SetLeft), HP.attr (HH.AttrName "step") "any" ]
            ]
        , HH.label_
            [ HH.text "演算"
            , HH.select [ HE.onValueChange (Dispatch <<< UI.SetOperation <<< parseOperation) ]
                [ option state "add" "+"
                , option state "subtract" "−"
                , option state "multiply" "×"
                , option state "divide" "÷"
                ]
            ]
        , HH.label_
            [ HH.text "右の数"
            , HH.input [ HP.type_ HP.InputNumber, HP.value state.right, HE.onValueInput (Dispatch <<< UI.SetRight), HP.attr (HH.AttrName "step") "any" ]
            ]
        ]
    , HH.div [ HP.class_ (HH.ClassName "calculator-actions") ]
        [ button "AC" UI.Clear, button "=" UI.Calculate ]
    , HH.p [ HP.class_ (HH.ClassName "message"), HP.attr (HH.AttrName "role") "status" ] [ HH.text state.message ]
    ]

  renderReplicas state = HH.section [ HP.class_ (HH.ClassName "monitor") ]
    [ HH.p [ HP.class_ (HH.ClassName "eyebrow") ] [ HH.text "REPLICATION MONITOR" ]
    , HH.h2_ [ HH.text "レプリカの状態" ]
    , HH.div [ HP.class_ (HH.ClassName "simulation-controls") ]
        [ HH.label_
            [ HH.text "モード"
            , HH.select [ HE.onValueChange (Dispatch <<< UI.SetMode <<< ifMode) ]
                [ HH.option [ HP.value "auto", HP.selected (state.mode == UI.Automatic) ] [ HH.text "自動" ]
                , HH.option [ HP.value "manual", HP.selected (state.mode == UI.Manual) ] [ HH.text "手動" ]
                ]
            ]
        , HH.label_
            [ HH.input [ HP.type_ HP.InputCheckbox, HP.checked state.replicationPaused, HE.onChecked (Dispatch <<< UI.SetReplicationPaused) ]
            , HH.text "レプリケーション停止"
            ]
        ]
    , HH.p [ HP.class_ (HH.ClassName "schedule") ] [ HH.text ("読み取り " <> Timing.secondsLabel Timing.timing.readTicks <> " / 東京 → 大阪 → 名古屋") ]
    , HH.p [ HP.class_ (HH.ClassName (if UI.isConverged state then "current" else "stale")) ]
        [ HH.text (if UI.isConverged state then "整合性: 全レプリカが一致" else "整合性: レプリカ間に差分あり") ]
    , HH.div [ HP.class_ (HH.ClassName "replicas") ]
        [ replica state M.Tokyo, replica state M.Osaka, replica state M.Nagoya ]
    ]

  replica state replicaId =
    let
      record = M.getReplica replicaId state.model.replicas
      stale = record.version < state.model.replicas.tokyo.version
      subtitle = case replicaId of
        M.Tokyo -> "PRIMARY / 書き込み先"
        M.Osaka -> "REPLICA / 同期 " <> Timing.secondsLabel Timing.timing.osakaSyncTicks
        M.Nagoya -> "REPLICA / 同期 " <> Timing.secondsLabel Timing.timing.nagoyaSyncTicks
      syncCount = case replicaId of
        M.Tokyo -> 0
        M.Osaka -> state.syncCount.osaka
        M.Nagoya -> state.syncCount.nagoya
      flashing = case replicaId of
        M.Tokyo -> false
        M.Osaka -> state.ticks - state.lastSync.osaka < Timing.timing.syncFlashTicks
        M.Nagoya -> state.ticks - state.lastSync.nagoya < Timing.timing.syncFlashTicks
    in
      HH.article [ HP.class_ (HH.ClassName (if flashing then "replica synced" <> (if mod syncCount 2 == 0 then " synced-even" else "") else "replica")) ]
        [ HH.div [ HP.class_ (HH.ClassName "replica-heading") ]
            [ HH.h3_ [ HH.text (UI.replicaName replicaId) ]
            , HH.span [ HP.class_ (HH.ClassName (if stale then "badge stale" else "badge current")) ] [ HH.text (if stale then "未同期" else "最新") ]
            ]
        , HH.small_ [ HH.text subtitle ]
        , HH.p [ HP.class_ (HH.ClassName "replica-value") ] [ HH.text (formatNumber record.value) ]
        , HH.small [ HP.class_ (HH.ClassName "version") ] [ HH.text ("v" <> show record.version) ]
        , if state.mode == UI.Manual then button "読み取る" (UI.Read replicaId) else HH.text ""
        , case replicaId, state.mode, state.replicationPaused of
            M.Tokyo, _, _ -> HH.text ""
            _, UI.Manual, false -> button "東京から同期" (UI.Sync replicaId)
            _, _, _ -> HH.text ""
        ]

  renderLog state = HH.details [ HP.class_ (HH.ClassName "log-panel") ]
    [ HH.summary_ [ HH.text "イベントログ", HH.span_ [ HH.text ("最新100件 / " <> show state.eventSequence <> " events") ] ]
    , HH.ol [ HP.class_ (HH.ClassName "event-log") ]
        (map (\event -> HH.li_ [ HH.text ("#" <> show event.sequence <> " [経過 " <> formatNumber (toNumber event.elapsedMs / 1000.0) <> "秒] " <> event.description) ]) state.events)
    ]

  button label action = HH.button
    [ HP.type_ HP.ButtonButton, HE.onClick (const (Dispatch action)) ]
    [ HH.text label ]

  option state value label = HH.option
    [ HP.value value, HP.selected (value == operationValue state.operation) ]
    [ HH.text label ]

operationValue :: A.Operation -> String
operationValue = case _ of
  A.Add -> "add"
  A.Subtract -> "subtract"
  A.Multiply -> "multiply"
  A.Divide -> "divide"

parseOperation :: String -> A.Operation
parseOperation = case _ of
  "subtract" -> A.Subtract
  "multiply" -> A.Multiply
  "divide" -> A.Divide
  _ -> A.Add

ifMode :: String -> UI.Mode
ifMode "manual" = UI.Manual
ifMode _ = UI.Automatic
