module CollatzProgress.Main where

import Prelude

import CollatzProgress.Component (component)
import Effect (Effect)
import Halogen.Aff as HA
import Halogen.VDom.Driver (runUI)

main :: { logoUrl :: String } -> Effect Unit
main assets = HA.runHalogenAff do
  body <- HA.awaitBody
  void $ runUI (component assets.logoUrl) unit body
