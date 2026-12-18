module EventualCalculator.Model where

import Prelude

data ReplicaId
  = Tokyo
  | Osaka
  | Nagoya

type ResultRecord =
  { version :: Int
  , value :: Number
  }

type Replicas =
  { tokyo :: ResultRecord
  , osaka :: ResultRecord
  , nagoya :: ResultRecord
  }

type State =
  { replicas :: Replicas
  , displayed :: ResultRecord
  }

initialRecord :: ResultRecord
initialRecord =
  { version: 0
  , value: 0.0
  }

initialState :: State
initialState =
  { replicas:
      { tokyo: initialRecord
      , osaka: initialRecord
      , nagoya: initialRecord
      }
  , displayed: initialRecord
  }

getReplica :: ReplicaId -> Replicas -> ResultRecord
getReplica Tokyo = _.tokyo
getReplica Osaka = _.osaka
getReplica Nagoya = _.nagoya

setReplica :: ReplicaId -> ResultRecord -> Replicas -> Replicas
setReplica Tokyo value replicas = replicas { tokyo = value }
setReplica Osaka value replicas = replicas { osaka = value }
setReplica Nagoya value replicas = replicas { nagoya = value }

calculate :: Number -> State -> State
calculate value state =
  let
    primary = state.replicas.tokyo
    next =
      { version: primary.version + 1
      , value: value
      }
  in
    state { replicas = setReplica Tokyo next state.replicas }

sync :: ReplicaId -> State -> State
sync replicaId state =
  let
    primary = state.replicas.tokyo
    target = getReplica replicaId state.replicas
  in
    if target.version < primary.version then
      state { replicas = setReplica replicaId primary state.replicas }
    else
      state

read :: ReplicaId -> State -> State
read replicaId state =
  -- IMPORTANT: Stale reads are intentionally allowed
  -- to preserve the uselessness of this application.
  state { displayed = getReplica replicaId state.replicas }
