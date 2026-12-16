---- MODULE Recording ----
EXTENDS Naturals
VARIABLES phase, saved, ack, media, visible, region, cropped, started
selection == <<region, cropped, started>>
archive == <<saved, ack, media, visible>>
vars == <<phase, selection, archive>>
Init == /\ region \in BOOLEAN /\ cropped = FALSE /\ started = FALSE
        /\ phase = "selecting" /\ saved = 0 /\ ack = 0 /\ media = FALSE /\ visible = FALSE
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
Pick == /\ phase = "selecting"
        /\ phase' = IF region THEN "cropping" ELSE "prepared"
        /\ UNCHANGED selection
Confirm == /\ phase = "cropping" /\ phase' = "prepared" /\ cropped' = TRUE
           /\ UNCHANGED <<region, started>>
Begin == /\ phase = "prepared" /\ phase' = "live" /\ started' = TRUE
         /\ UNCHANGED <<region, cropped>>
Abort == /\ phase \in {"selecting","cropping","prepared"} /\ phase' = "failed"
         /\ UNCHANGED selection
Next == \/ ((Pick \/ Confirm \/ Begin \/ Abort) /\ UNCHANGED archive)
        \/ ((Save \/ Reply \/ Stop \/ Finish \/ Publish \/ Crash) /\ UNCHANGED selection)
Spec == Init /\ [][Next]_vars
Safe == /\ ack <= saved /\ (visible => (started /\ media /\ phase = "done"))
        /\ ((started /\ region) => cropped)
        /\ (~started => (saved = 0 /\ ~media))
====
