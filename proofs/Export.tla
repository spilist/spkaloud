---- MODULE Export ----
EXTENDS Naturals
VARIABLES revision, observed, chosen, started, staged, published, receipt, copied
vars == <<revision, observed, chosen, started, staged, published, receipt, copied>>
Versions == 1..3
Init == /\ revision = 1 /\ observed = 0 /\ chosen = 0 /\ started = 0 /\ staged = 0
        /\ published = 0 /\ receipt = 0 /\ copied = FALSE
Replace == /\ revision < 3 /\ revision' = revision + 1
           /\ UNCHANGED <<observed, chosen, started, staged, published, receipt, copied>>
Probe == /\ observed = 0 /\ observed' = revision
         /\ UNCHANGED <<revision, chosen, started, staged, published, receipt, copied>>
Choose == /\ chosen = 0 /\ revision = observed /\ chosen' = revision
          /\ UNCHANGED <<revision, observed, started, staged, published, receipt, copied>>
Begin == /\ started = 0 /\ chosen # 0 /\ revision = chosen /\ started' = revision
         /\ UNCHANGED <<revision, observed, chosen, staged, published, receipt, copied>>
Read == /\ started # 0 /\ staged = 0 /\ staged' = revision
        /\ UNCHANGED <<revision, observed, chosen, started, published, receipt, copied>>
Publish == /\ staged # 0 /\ published = 0 /\ revision = started /\ published' = revision
           /\ UNCHANGED <<revision, observed, chosen, started, staged, receipt, copied>>
Receive == /\ published # 0 /\ receipt = 0 /\ receipt' \in Versions
           /\ UNCHANGED <<revision, observed, chosen, started, staged, published, copied>>
Copy == /\ receipt # 0 /\ receipt = chosen /\ copied' = TRUE
        /\ UNCHANGED <<revision, observed, chosen, started, staged, published, receipt>>
Next == Replace \/ Probe \/ Choose \/ Begin \/ Read \/ Publish \/ Receive \/ Copy
Spec == Init /\ [][Next]_vars
ReviewedInput == /\ (chosen # 0 => chosen = observed)
                 /\ (started # 0 => started = chosen)
UnchangedExcerpt == published # 0 => (published = chosen /\ staged = chosen)
MatchingReceipt == copied => (receipt = chosen /\ published = chosen)
Safe == /\ ReviewedInput
        /\ UnchangedExcerpt
        /\ MatchingReceipt
====
