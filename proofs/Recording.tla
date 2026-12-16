---- MODULE Recording ----
EXTENDS Naturals
VARIABLES phase, saved, ack, media, visible
vars == <<phase, saved, ack, media, visible>>
Init == /\ phase = "live" /\ saved = 0 /\ ack = 0 /\ media = FALSE /\ visible = FALSE
Save == /\ phase = "live" /\ saved = ack /\ saved < 2
        /\ saved' = saved + 1 /\ UNCHANGED <<phase, ack, media, visible>>
Reply == /\ phase = "live" /\ ack < saved
         /\ ack' = ack + 1 /\ UNCHANGED <<phase, saved, media, visible>>
Stop == /\ phase = "live" /\ phase' = "closing"
        /\ UNCHANGED <<saved, ack, media, visible>>
Finish == /\ phase = "closing" /\ ~media /\ media' = TRUE
          /\ UNCHANGED <<phase, saved, ack, visible>>
Publish == /\ phase = "closing" /\ media
           /\ phase' = "done" /\ visible' = TRUE /\ UNCHANGED <<saved, ack, media>>
Crash == /\ phase \in {"live","closing"} /\ phase' = "failed"
         /\ UNCHANGED <<saved, ack, media, visible>>
Next == Save \/ Reply \/ Stop \/ Finish \/ Publish \/ Crash
Spec == Init /\ [][Next]_vars
Safe == /\ ack <= saved /\ (visible => (media /\ phase = "done"))
====
