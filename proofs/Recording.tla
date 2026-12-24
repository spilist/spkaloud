---- MODULE Recording ----
EXTENDS Naturals
VARIABLES outcome, note, phase, saved, ack, media, visible, region, cropped, started, current, review, approved, candidate, chosen, exported, copied, explicit, focus, preview, editing, exposed
selection == <<region, cropped, started, current, review, approved>>
archive == <<saved, ack, media, visible>>
handoff == <<candidate, chosen, exported, copied, explicit>>
render == <<focus, preview>>
vars == <<outcome, note, phase, selection, archive, handoff, render, editing, exposed>>
Init == /\ note = "none" /\ outcome = "none"
        /\ editing = FALSE /\ exposed = FALSE
        /\ focus = 0 /\ preview = 0
        /\ explicit = FALSE /\ chosen = "none" /\ exported = "none"
        /\ candidate = "none" /\ copied = "none"
        /\ region \in BOOLEAN /\ cropped = FALSE /\ started = FALSE /\ current = TRUE
        /\ review \in BOOLEAN /\ approved = FALSE
        /\ phase = "selecting" /\ saved = 0 /\ ack = 0 /\ media = FALSE /\ visible = FALSE
Save == /\ phase = "live" /\ saved = ack /\ saved < 2
        /\ saved' = saved + 1 /\ UNCHANGED <<phase, ack, media, visible>>
Reply == /\ phase = "live" /\ ack < saved
         /\ ack' = ack + 1 /\ UNCHANGED <<phase, saved, media, visible>>
Stop == /\ phase = "live" /\ phase' = "closing"
        /\ UNCHANGED <<saved, ack, media, visible>>
Finish == /\ phase = "closing" /\ note # "pending" /\ ~media /\ media' = TRUE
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
Idle == phase \in {"failed","done"}
Available == IF visible THEN {"previous","current","file"} ELSE {"previous","file"}
Refresh == /\ candidate' \in Available
           /\ UNCHANGED <<chosen, exported, copied, explicit>>
Choose == /\ Idle /\ chosen = "none" /\ candidate \in Available
          /\ chosen' = candidate /\ explicit' = TRUE /\ UNCHANGED <<candidate, exported, copied>>
Export == /\ copied = "none" /\ chosen # "none" /\ exported = "none" /\ exported' \in Available
          /\ UNCHANGED <<candidate, chosen, copied, explicit>>
Copy == /\ Idle /\ chosen # "none" /\ exported = chosen
        /\ copied' = exported /\ UNCHANGED <<candidate, chosen, exported, explicit>>
Original == /\ Idle /\ visible /\ candidate = "current" /\ chosen = "none"
            /\ chosen' = candidate /\ copied' = candidate /\ UNCHANGED <<candidate, exported, explicit>>
Recent == /\ Idle /\ explicit /\ chosen \in {"previous","current"} /\ copied = "none" /\ exported = "none"
          /\ copied' = chosen /\ UNCHANGED <<candidate, chosen, exported, explicit>>
Hover == /\ explicit /\ focus' \in 0..2 /\ preview' = 0
Deliver == /\ explicit /\ \E result \in 1..2 :
              /\ result = focus /\ preview' = result /\ UNCHANGED focus
Transition == \/ ((Click \/ Confirm \/ Resolve \/ Approve \/ Change \/ Begin \/ Abort) /\ UNCHANGED <<archive, handoff>>)
        \/ ((Save \/ Reply \/ Stop \/ Finish \/ Publish \/ Crash) /\ UNCHANGED <<selection, handoff>>)
        \/ ((Refresh \/ Choose \/ Export \/ Copy \/ Original \/ Recent) /\ UNCHANGED <<phase, selection, archive>>)
Mark == /\ phase = "live" /\ note = "none" /\ ~editing /\ editing' = TRUE /\ UNCHANGED exposed
Cancel == /\ editing /\ note' = "discarded" /\ editing' = FALSE
          /\ UNCHANGED <<phase, selection, archive, handoff, render, exposed>>
Report == /\ outcome = "none" /\ note \in {"durable", "discarded"}
          /\ outcome' = IF note = "durable" THEN "saved" ELSE "cancelled"
          /\ UNCHANGED <<note, phase, selection, archive, handoff, render, editing, exposed>>
Sample == /\ phase = "live" /\ \E source \in {"mic","screen","action"} :
            /\ (~editing \/ source = "mic")
            /\ exposed' = (exposed \/ (editing /\ source # "mic"))
            /\ UNCHANGED editing
Submit == /\ phase = "live" /\ editing /\ note = "none"
          /\ note' = "pending" /\ editing' = FALSE
          /\ UNCHANGED <<phase, selection, archive, handoff, render, exposed>>
Sync == /\ phase \in {"live","closing"} /\ note = "pending"
        /\ note' = "durable"
        /\ UNCHANGED <<phase, selection, archive, handoff, render, editing, exposed>>
Step == \/ Submit \/ Sync \/ Cancel
        \/ (Transition /\ UNCHANGED note /\ UNCHANGED <<render, exposed>> /\ editing' = (editing /\ phase' = "live"))
        \/ ((Mark \/ Sample) /\ UNCHANGED <<note, phase, selection, archive, handoff, render>>)
        \/ ((Hover \/ Deliver) /\ UNCHANGED <<note, phase, selection, archive, handoff, editing, exposed>>)
Next == Report \/ (Step /\ UNCHANGED outcome)
Spec == Init /\ [][Next]_vars
NoteBeforePublication == media => note # "pending"
SavedNoteOnDisk == outcome = "saved" => note = "durable"
CancelledNoteDiscarded == outcome = "cancelled" => note = "discarded"
HeldPicture == ~exposed /\ (editing => phase = "live")
CurrentPreview == preview = 0 \/ preview = focus
ChosenCopy == copied # "none" => (copied = chosen /\ (copied = exported \/ (exported = "none" /\ (explicit \/ (copied = "current" /\ visible)))) /\ copied \in Available)
SavedBeforeReply == ack <= saved
CompleteOriginal == visible => (started /\ media /\ phase = "done")
ApprovedStart == /\ ((review /\ started) => approved)
                 /\ (phase = "waiting" => (~started /\ ~approved /\ saved = 0 /\ ~media))
DraggedRegion == /\ (region => phase # "picker")
                 /\ (phase = "access" => (region /\ cropped))
                 /\ ((started /\ region) => (cropped /\ current))
NothingBeforeStart == ~started => (saved = 0 /\ ~media)
Safe == /\ NoteBeforePublication
        /\ SavedNoteOnDisk
        /\ CancelledNoteDiscarded
        /\ HeldPicture
        /\ CurrentPreview
        /\ ChosenCopy
        /\ SavedBeforeReply
        /\ CompleteOriginal
        /\ ApprovedStart
        /\ DraggedRegion
        /\ NothingBeforeStart
====
