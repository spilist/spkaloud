---- MODULE Export ----
EXTENDS Naturals
VARIABLES revision, chosen, started, staged, published, receipt, copied
vars == <<revision, chosen, started, staged, published, receipt, copied>>
Versions == 1..3
Init == /\ revision = 1 /\ chosen = 0 /\ started = 0 /\ staged = 0
        /\ published = 0 /\ receipt = 0 /\ copied = FALSE
Replace == /\ revision < 3 /\ revision' = revision + 1
           /\ UNCHANGED <<chosen, started, staged, published, receipt, copied>>
Choose == /\ chosen = 0 /\ chosen' = revision
          /\ UNCHANGED <<revision, started, staged, published, receipt, copied>>
Begin == /\ started = 0 /\ chosen # 0 /\ revision = chosen /\ started' = revision
         /\ UNCHANGED <<revision, chosen, staged, published, receipt, copied>>
Read == /\ started # 0 /\ staged = 0 /\ staged' = revision
        /\ UNCHANGED <<revision, chosen, started, published, receipt, copied>>
Publish == /\ staged # 0 /\ published = 0 /\ revision = started /\ published' = revision
           /\ UNCHANGED <<revision, chosen, started, staged, receipt, copied>>
Receive == /\ published # 0 /\ receipt = 0 /\ receipt' \in Versions
           /\ UNCHANGED <<revision, chosen, started, staged, published, copied>>
Copy == /\ receipt # 0 /\ receipt = chosen /\ copied' = TRUE
        /\ UNCHANGED <<revision, chosen, started, staged, published, receipt>>
Next == Replace \/ Choose \/ Begin \/ Read \/ Publish \/ Receive \/ Copy
Spec == Init /\ [][Next]_vars
Safe == /\ (started # 0 => started = chosen)
        /\ (published # 0 => (published = chosen /\ staged = chosen))
        /\ (copied => (receipt = chosen /\ published = chosen))
====
