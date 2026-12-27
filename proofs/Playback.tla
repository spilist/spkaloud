---- MODULE Playback ----
EXTENDS Naturals
VARIABLES now, previous, wanted, started, seeking, needsSeek, late, muted, requestedSound, traversed, played, failed
vars == <<now, previous, wanted, started, seeking, needsSeek, late, muted, requestedSound, traversed, played, failed>>
Times == 0..4
Sound == {0, 1, 2}
Available == {0, 2, 3}
None == 5
Anchor(t) == IF muted THEN None ELSE t
Init == /\ previous = None /\ wanted = FALSE /\ started = FALSE /\ seeking = FALSE /\ late = FALSE
        /\ muted = FALSE /\ now = 0 /\ traversed = {} /\ played = {} /\ failed = FALSE
        /\ needsSeek = FALSE /\ requestedSound = FALSE
Play == /\ ~wanted /\ ~needsSeek /\ wanted' = TRUE /\ started' = ~seeking
        /\ previous' = IF seeking THEN None ELSE Anchor(now)
        /\ UNCHANGED <<now, seeking, needsSeek, late, muted, traversed, played>>
Pause == /\ wanted /\ wanted' = FALSE /\ started' = FALSE /\ previous' = None
         /\ needsSeek' \in (IF seeking THEN {TRUE} ELSE BOOLEAN)
         /\ UNCHANGED <<now, seeking, late, muted, traversed, played>>
Seek == /\ seeking' = TRUE /\ late' = (late \/ seeking)
        /\ needsSeek' = FALSE
        /\ wanted' = FALSE /\ started' = FALSE /\ previous' = None
        /\ UNCHANGED <<now, muted, traversed, played>>
Finish == /\ seeking /\ seeking' = FALSE /\ now' \in Times /\ started' = wanted
          /\ needsSeek' = FALSE
          /\ previous' = IF wanted THEN Anchor(now') ELSE None
          /\ UNCHANGED <<wanted, late, muted, traversed, played>>
Interrupted == /\ seeking /\ seeking' = FALSE /\ needsSeek' = TRUE
               /\ wanted' = FALSE /\ started' = FALSE /\ previous' = None
               /\ UNCHANGED <<now, late, muted, traversed, played>>
Stale == /\ late /\ late' = FALSE /\ started' = started /\ UNCHANGED needsSeek
         /\ UNCHANGED <<now, previous, wanted, seeking, muted, traversed, played, failed>>
Mute == /\ muted' = ~muted /\ previous' = None
        /\ wanted' = (wanted /\ muted') /\ started' = (started /\ muted')
        /\ UNCHANGED <<now, seeking, needsSeek, late, traversed, played>>
Advance == /\ started /\ now < 4 /\ now' = now + 1
           /\ traversed' = IF muted THEN traversed ELSE traversed \cup {now}
           /\ UNCHANGED <<previous, wanted, started, seeking, needsSeek, late, muted, played>>
Sample == /\ started /\ previous' = Anchor(now)
          /\ played' = IF ~muted /\ previous < now /\ now <= previous + 2
                       THEN played \cup {i \in Sound \cap Available : previous <= i /\ i < now}
                       ELSE played
          /\ UNCHANGED <<now, wanted, started, seeking, needsSeek, late, muted, traversed>>
Fail == /\ ~failed /\ failed' = TRUE /\ wanted' = FALSE /\ started' = FALSE
        /\ UNCHANGED needsSeek
        /\ previous' = None /\ seeking' = FALSE /\ late' = (late \/ seeking)
        /\ UNCHANGED <<now, muted, traversed, played>>
Reopen == \E same \in BOOLEAN :
            /\ needsSeek' = FALSE
            /\ previous' = None /\ wanted' = FALSE /\ started' = FALSE /\ failed' = FALSE
            /\ seeking' = FALSE /\ late' = FALSE /\ muted' = (same /\ muted)
            /\ now' = IF same THEN now ELSE 0
            /\ traversed' = IF same THEN traversed ELSE {}
            /\ played' = IF same THEN played ELSE {}
Ready == /\ ~failed /\ UNCHANGED failed
         /\ Play \/ Pause \/ Seek \/ Finish \/ Interrupted \/ Mute \/ Advance \/ Sample
Next == /\ Ready \/ Stale \/ Fail \/ Reopen
        /\ requestedSound' = (wanted' /\ ~muted' /\ (requestedSound \/ Play))
Spec == Init /\ [][Next]_vars
PlaysOnIntent == started = (wanted /\ ~seeking)
SoundRequiresPlay == (wanted /\ ~muted) => requestedSound
NoEarlyResume == needsSeek => ~wanted
FailureStops == failed => (~wanted /\ ~seeking)
NoCreditWhileSilent == (~started \/ muted) => previous = None
HeardSound == played \subseteq (traversed \cap Sound \cap Available)
====
