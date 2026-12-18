---------- MODULE Calculator ----------

EXTENDS Naturals

CONSTANTS ReplicaCount, MaxRequests

Replicas == 1..ReplicaCount

Primary == 1

InitialResult == 0

Results == {0, 2, 3, 5}

InitialRecord == [version |-> 0, value |-> InitialResult]

VARIABLES replicas, displayed

Init ==
    /\ replicas = [r \in Replicas |-> InitialRecord]
    /\ displayed = InitialRecord

Calculate(value) ==
    /\ value \in Results
    /\ replicas[Primary].version < MaxRequests
    /\ replicas' = [replicas EXCEPT ![Primary] = [version |-> @.version + 1, value |-> value]]
    /\ UNCHANGED displayed

Sync(r) ==
    /\ r \in Replicas \ {Primary}
    /\ replicas[r].version < replicas[Primary].version
    /\ replicas' = [replicas EXCEPT ![r] = replicas[Primary]]
    /\ UNCHANGED displayed

Read(r) ==
    /\ r \in Replicas
    /\ displayed' = replicas[r]
    /\ UNCHANGED replicas

Next ==
    \/ \E v \in Results : Calculate(v)
    \/ \E r \in Replicas : Sync(r)
    \/ \E r \in Replicas : Read(r)

vars == <<replicas, displayed>>

Spec == Init /\ [][Next]_vars

Fairness == \A r \in Replicas \ {Primary} : WF_vars(Sync(r))

FairSpec == Spec /\ Fairness

Records == [version : 0..MaxRequests, value : Results]

TypeOK ==
    /\ replicas \in [Replicas -> Records]
    /\ displayed \in Records

Converged ==
    \A r \in Replicas : replicas[r] = replicas[Primary]

EventuallyConverged == <>[]Converged

MonotonicRead ==
    [][displayed'.version >= displayed.version]_vars

================================
