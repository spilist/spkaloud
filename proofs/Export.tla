---- MODULE Export ----
EXTENDS Naturals
VARIABLES revision, observed, chosen, started, staged, published, receipt, copied
vars == <<revision, observed, chosen, started, staged, published, receipt, copied>>
Inputs == 1..2
Versions == [Inputs -> 1..3]
None == [i \in Inputs |-> 0]
Init == /\ revision = [i \in Inputs |-> 1] /\ observed = None /\ chosen = None
        /\ started = None /\ staged = None /\ published = None /\ receipt = None /\ copied = FALSE
Replace(i) == /\ revision[i] < 3 /\ revision' = [revision EXCEPT ![i] = @ + 1]
              /\ UNCHANGED <<observed, chosen, started, staged, published, receipt, copied>>
Probe(i) == /\ observed[i] = 0 /\ observed' = [observed EXCEPT ![i] = revision[i]]
            /\ UNCHANGED <<revision, chosen, started, staged, published, receipt, copied>>
Choose == /\ observed \in Versions /\ chosen = None /\ revision = observed /\ chosen' = revision
          /\ UNCHANGED <<revision, observed, started, staged, published, receipt, copied>>
Begin == /\ started = None /\ chosen # None /\ revision = chosen /\ started' = revision
         /\ UNCHANGED <<revision, observed, chosen, staged, published, receipt, copied>>
Read(i) == /\ started # None /\ staged[i] = 0
           /\ staged' = [staged EXCEPT ![i] = revision[i]]
           /\ UNCHANGED <<revision, observed, chosen, started, published, receipt, copied>>
Publish == /\ staged \in Versions /\ published = None /\ revision = started /\ published' = revision
           /\ UNCHANGED <<revision, observed, chosen, started, staged, receipt, copied>>
Receive == /\ published # None /\ receipt = None /\ receipt' \in Versions
           /\ UNCHANGED <<revision, observed, chosen, started, staged, published, copied>>
Copy == /\ receipt # None /\ receipt = chosen /\ copied' = TRUE
        /\ UNCHANGED <<revision, observed, chosen, started, staged, published, receipt>>
Next == (\E i \in Inputs : Replace(i) \/ Probe(i) \/ Read(i)) \/ Choose \/ Begin \/ Publish \/ Receive \/ Copy
Spec == Init /\ [][Next]_vars
ReviewedInput == /\ (chosen # None => chosen = observed)
                 /\ (started # None => started = chosen)
UnchangedExcerpt == published # None => (published = chosen /\ staged = chosen)
MatchingReceipt == copied => (receipt = chosen /\ published = chosen)
====
