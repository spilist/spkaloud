---- MODULE Recording ----
EXTENDS Naturals
VARIABLES phase, saved, ack, media, visible, region, cropped, started, current
selection == <<region, cropped, started, current>>
archive == <<saved, ack, media, visible>>
vars == <<phase, selection, archive>>
Init == /\ region \in BOOLEAN /\ cropped = FALSE /\ started = FALSE /\ current = TRUE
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
Click == /\ phase = "selecting"
         /\ phase' = IF region THEN "drag" ELSE "picker"
         /\ UNCHANGED selection
Confirm == /\ phase = "drag" /\ phase' = "access" /\ cropped' = TRUE
           /\ UNCHANGED <<region, started, current>>
Resolve == /\ phase \in {"access","picker"} /\ phase' = "prepared"
           /\ UNCHANGED selection
Change == /\ region /\ phase \in {"access","prepared"} /\ current
          /\ current' = FALSE /\ UNCHANGED <<phase, region, cropped, started>>
Begin == /\ phase = "prepared" /\ current /\ phase' = "live" /\ started' = TRUE
         /\ UNCHANGED <<region, cropped, current>>
Abort == /\ phase \in {"selecting","drag","access","picker","prepared"} /\ phase' = "failed"
         /\ UNCHANGED selection
Next == \/ ((Click \/ Confirm \/ Resolve \/ Change \/ Begin \/ Abort) /\ UNCHANGED archive)
        \/ ((Save \/ Reply \/ Stop \/ Finish \/ Publish \/ Crash) /\ UNCHANGED selection)
Spec == Init /\ [][Next]_vars
Safe == /\ ack <= saved /\ (visible => (started /\ media /\ phase = "done"))
        /\ (region => phase # "picker")
        /\ (phase = "access" => (region /\ cropped))
        /\ ((started /\ region) => (cropped /\ current))
        /\ (~started => (saved = 0 /\ ~media))
====
