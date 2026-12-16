---- MODULE Recording ----
EXTENDS Naturals
VARIABLES phase, saved, ack, media, visible, region, cropped, started, current, review, approved, candidate, copied
selection == <<region, cropped, started, current, review, approved>>
archive == <<saved, ack, media, visible>>
handoff == <<candidate, copied>>
vars == <<phase, selection, archive, handoff>>
Init == /\ candidate = "none" /\ copied = "none"
        /\ region \in BOOLEAN /\ cropped = FALSE /\ started = FALSE /\ current = TRUE
        /\ review \in BOOLEAN /\ approved = FALSE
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
           /\ UNCHANGED <<region, started, current, review, approved>>
Resolve == /\ phase \in {"access","picker"}
           /\ phase' = IF review THEN "waiting" ELSE "prepared"
           /\ UNCHANGED selection
Approve == /\ phase = "waiting" /\ phase' = "prepared" /\ approved' = TRUE
           /\ UNCHANGED <<region, cropped, started, current, review>>
Change == /\ region /\ phase \in {"access","waiting","prepared"} /\ current
          /\ current' = FALSE /\ UNCHANGED <<phase, region, cropped, started, review, approved>>
Begin == /\ phase = "prepared" /\ current /\ phase' = "live" /\ started' = TRUE
         /\ UNCHANGED <<region, cropped, current, review, approved>>
Abort == /\ phase \in {"selecting","drag","access","picker","waiting","prepared"} /\ phase' = "failed"
         /\ UNCHANGED selection
Refresh == /\ candidate' \in (IF visible THEN {"previous","current"} ELSE {"previous"})
           /\ UNCHANGED copied
Copy == /\ phase \in {"failed","done"} /\ candidate = "current"
        /\ copied' = candidate /\ UNCHANGED candidate
Next == \/ ((Click \/ Confirm \/ Resolve \/ Approve \/ Change \/ Begin \/ Abort) /\ UNCHANGED <<archive, handoff>>)
        \/ ((Save \/ Reply \/ Stop \/ Finish \/ Publish \/ Crash) /\ UNCHANGED <<selection, handoff>>)
        \/ ((Refresh \/ Copy) /\ UNCHANGED <<phase, selection, archive>>)
Spec == Init /\ [][Next]_vars
Safe == /\ (copied # "none" => (visible /\ copied = "current"))
        /\ ack <= saved /\ (visible => (started /\ media /\ phase = "done"))
        /\ ((review /\ started) => approved)
        /\ (phase = "waiting" => (~started /\ ~approved /\ saved = 0 /\ ~media))
        /\ (region => phase # "picker")
        /\ (phase = "access" => (region /\ cropped))
        /\ ((started /\ region) => (cropped /\ current))
        /\ (~started => (saved = 0 /\ ~media))
====
