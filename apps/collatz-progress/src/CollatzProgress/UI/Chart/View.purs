-- | Stateless SVG rendering of the chart geometry.
module CollatzProgress.UI.Chart.View (render) where

import Prelude

import CollatzProgress.Run (Run)
import CollatzProgress.Run as Run
import CollatzProgress.UI.Chart as Chart
import CollatzProgress.UI.State (Scale)
import Data.Maybe (Maybe(..))
import Data.Tuple (Tuple(..))
import Halogen.HTML as HH
import Halogen.HTML.Properties as HP
import Halogen.Svg.Attributes as SA
import Halogen.Svg.Elements as SE

render :: forall w i. Maybe Run -> Scale -> HH.HTML w i
render run scale =
  let
    plot = case run of
      Just r -> Chart.plot scale (Run.logPercent r.peak) (Run.points r)
      Nothing -> Chart.plot scale 2.0 []
    f = Chart.frame
    baseline = f.height - f.bottom
  in
    SE.svg
      [ SA.viewBox 0.0 0.0 f.width f.height
      , HP.attr (HH.AttrName "role") "img"
      , HP.attr (HH.AttrName "aria-label") "横軸が経過時間、縦軸が進捗のグラフ"
      ]
      ( map
          ( \t -> SE.line
              [ SA.class_ (HH.ClassName "grid")
              , SA.x1 f.left
              , SA.x2 (f.width - f.right)
              , SA.y1 t.position
              , SA.y2 t.position
              ]
          )
          plot.yTicks
          <> map
            ( \t -> SE.text
                [ SA.class_ (HH.ClassName "y-label"), SA.x (f.left - 8.0), SA.y t.position ]
                [ HH.text t.label ]
            )
            plot.yTicks
          <> map
            ( \t -> SE.text
                [ SA.class_ (HH.ClassName "x-label"), SA.x t.position, SA.y (baseline + 20.0) ]
                [ HH.text (t.label <> "s") ]
            )
            plot.xTicks
          <>
            [ SE.line
                [ SA.class_ (HH.ClassName "axis")
                , SA.x1 f.left
                , SA.x2 (f.width - f.right)
                , SA.y1 baseline
                , SA.y2 baseline
                ]
            , SE.polyline
                [ SA.class_ (HH.ClassName "series")
                , SA.points (map (\p -> Tuple p.x p.y) plot.points)
                ]
            ]
      )
