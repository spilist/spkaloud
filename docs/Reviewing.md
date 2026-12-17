# Reviewing a recording

Use only the recording and time range the person authorized. Do not upload content or begin another capture without permission. Keep derived files private.

1. Pin the explicit recording ID, directory or local movie path from the request. For a saved excerpt, use just the selected file or folder. A selected folder can also contain a rebased events.jsonl. Do not search for the parent recording. Check `spka inspect "$ID"` for duration, paths, event counts and warnings. A quiet microphone, no pointer events and a damaged log mean different things.
2. If authorized to review the whole session, run `spka overview "$ID" sheet.png`. Compare the timestamps, image changes, actions and microphone activity. Also run `spka moments "$ID"` for short incidents. The overview samples the timeline. A low change score or a quiet window never rules out a problem.
3. `spka around "$ID" 0:01.958` gives argument lists for evidence within 1.5 seconds on either side. Add `--out NEW_FOLDER` for local images, available sound and the first 32 action summaries and any later explicit annotations. For a marked frame use its exact timestamp to include the crop in `region.png`. The picture holds while the person enters the note. Times refer to the original timeline. Use explicit bounds instead if this would exceed the authorized scope. Listen to the original when possible. Verify that the client actually supplies audio. If needed use `spka audio "$ID" 1:08 1:16 voice.wav` with a local audio-capable tool. Disclose missing audio. A transcript can help with search.
4. Inspect `spka events "$ID" 1:08 1:16` and full-resolution frames before and after the action, for example `spka frame "$ID" 1:10.250 before.png`. Compare the pointer visible in the video with the independent event log. Host timestamps are receipt times.
5. Report what the person said, what the screen showed and what you inferred, with timestamps. Check the same action after a fix with `spka compare "$BEFORE" "$AFTER" 0:01.958 0:02.4`. The times identify matching actions. Confirm the outcome in the frames. Remove temporary copies after review.

![The example shows a preview at 1.5 s and an editor at 2 s](media/overview.png)

In the [synthetic example](sample/2026-12-17-06-04-46-633/recording.mp4), the contact sheet narrows the transition to 1.5–2.0 seconds. Compare the source frames at 1.8 and 2.2 seconds with the two host events. Their receipt times alone cannot establish exactly when pixels changed. In the sample the 1.958 s frame still shows slide 18. The 2.000 s frame shows slide 1. A three-second audio excerpt cuts off the question. Listen through the end when the entire sample is in scope. See the [portable agent skill](../skills/spkaloud/SKILL.md).

For a narrower handoff, `spka clip "$ID" 1:08 1:16 excerpt` creates a new folder with an MP4 and rebased events. Inspect the log for host data and review the cut before sharing. The result can include audible and visible private information.

## When evidence is missing

For an authorized development run, `make run DEBUG=1` or `SPKA_DEBUG=1 spka start --pick display` enables local aggregate diagnostics. Check `diagnostics.jsonl` for readiness and publication. A missing pointer report differs from zero received events. Compare received, secure, missing, throttled, outside, invalid and merged counts with savedPointer. A visible cursor does not prove event delivery. Use an empty document for a short reproduction only if existing evidence is insufficient.
