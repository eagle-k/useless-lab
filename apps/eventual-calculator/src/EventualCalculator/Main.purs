module EventualCalculator.Main where

import Prelude

import Effect (Effect)
import Halogen.Aff as HA
import Halogen.VDom.Driver (runUI)
import EventualCalculator.Component (component)

main :: { logoUrl :: String } -> Effect Unit
main assets = HA.runHalogenAff do
  body <- HA.awaitBody
  void $ runUI (component assets.logoUrl) unit body

