Ask before connecting. A host adds context to an existing local recording.
It does not need to start recording, read the archive or monitor input.

1. Bind once to the ready response's id, or ask the user to select the active
   recording reported by spka status. Keep that exact ID for this connection.
2. After the host commits a transition, spawn spka with separate arguments.
   Do not construct a shell command. An example argument vector follows.

    ["event", "SESSION_ID", "change.applied", "{\"request\":\"r7\",\"item\":\"i3\",\"revision\":\"v2\"}"]

3. Use short opaque IDs scoped to the session. Allowlist fields. Omit paths,
   titles, typed content, replies, URLs, tokens and personal identifiers.
   A clip can contain the payload. The recorder does not sanitize host JSON.
4. Use distinct facts. For example, item.shown, request.sent, reply.received,
   proposal.ready and change.applied can share a request or item ID.
   A reply alone says nothing about application. Report failures separately.
5. Keep a bounded queue away from the UI thread. A successful command
   returns one JSON row after the event log syncs. ms is recorder receipt
   time. The complete request including its envelope must fit in 16 KiB.
   If a reply is lost, the row may already exist. Avoid automatic retries.
   On mismatch or stop, disconnect. Never switch to a new session silently.

Verify with synthetic data. Send one event, stop the test recording, then
check spka events ID. A host row has a data field even when its value is null.
Confirm that a stale ID fails and the host stays usable without spka.
For spka compare, use one unique shared kind and JSON data pair across
authorized test runs, or pass explicit times. Never send content for matching.

## Pin one installation

Run `spka --version --json` on the user's chosen executable once at connection.
This reads the local CLI and helper, checks a packaged app's signature, and
does not open the menu, request device access or create the recording home.
Keep the returned `executable` and pass `home` as an absolute `SPKA_HOME`
on each call. Require the capabilities you use. A matching version string
alone is insufficient. Compare `build` again after reconnecting or upgrading.
It fingerprints the CLI and helper bytes together. It cannot authenticate
the publisher or prevent replacement during a call.

After publication, run `inspect SESSION_ID` on that executable. Match the
ID, byte count, duration and `inputRevision` against the final receipt.
Both the recording process and `stop` report that same local revision. Older
receipts can lack it. In that case, save the first inspected revision for
future checks. If the revision changes, the earlier inspection no longer
applies. A copy can have a different revision even when its bytes are identical.
Give the local reviewer
the returned `reviewCommand` argument array plus `["--out", PRIVATE_DIRECTORY]`.
When the executable reports `review-if-revision`, insert
`["--if-revision", inputRevision]` before `--all` using the inspected value.
For the full event log use `events INPUT --if-revision VALUE` with the same value.
Discard partial output on failure. Execute the array directly. It names the absolute executable and input even
if the next shell has a different PATH or home. A movie alone stays a movie.
Keep these paths private. If the executable changed, recheck the capabilities
and the pinned input before proceeding. Never retry with `latest`.

For an interactive review, wait for the user to choose Open. With
`open-if-revision`, run `open INPUT --if-revision VALUE [TIME]` using the
inspected path and revision. A changed input stops before the window opens.
The command waits for the window to close. Keep the host responsive while it runs.

When exporting an approved excerpt later, check for `export-if-revision` and retain
the original `inputRevision` from `inspect`. Append `["--if-revision", inputRevision]`
after the destination argument to `frame`, `clip`, `video`, `silent` or `audio`. Match
the receipt's ID, revision and output path. A changed recording needs a fresh
review. A movie and a folder with attached events can have different revisions.

## Bind a recording to the host lifetime

Require `stop-on-stdin-eof` in `capabilities` when host exit must stop capture.
Do not retry without it. Spawn `spka start --window ID --stop-on-stdin-eof`
with a dedicated pipe for stdin. Keep its only writer in the host, write
nothing and prevent inheritance by other processes. Drain stdout and stderr
asynchronously. A closed stdout alone does not request a stop.

Keep the writer open during normal `spka stop SESSION_ID` until the receipt
arrives. Do not terminate the process group. EOF before readiness cancels
startup. Once ready, EOF requests the same finalization as stop, even when
the host can no longer receive the receipt. On restart use `spka inspect SESSION_ID`
to confirm publication. A retained writer delays EOF. A frozen host can
still hold it. Independent recording ignores stdin.

## Follow a note

Check for `annotation-outcomes` before using this protocol. A successful
`spka annotate SESSION_ID` returns one row on that command's stdout.

```json
{"id":"SESSION_ID","annotation":"accepted","request":1}
```

The request was forwarded. A second request while one is pending fails.
The long-running **start** process reports the outcome. Match both `id`
and `request`. Buffer early outcomes because these are separate pipes.

```json
{"id":"SESSION_ID","annotation":"saved","request":1,"savedAnnotationMs":0}
```

| Outcome | Meaning |
|---|---|
| saved | The note reached the synced event log. Zero is a valid scene time. |
| cancelled | The overlay closed without a note, including dismissal after a display change. |
| failed | The overlay could not be opened or the note could not be encoded or validated. |
| interrupted | Capture ended with an outstanding request. |

Only a saved note belongs in the timeline. Request numbers start over for
each recording. A process crash or lost pipe can leave no outcome. Treat
that as unknown and check the event log before retrying. On older builds,
`savedAnnotationMs` still confirms a save but missing feedback is ambiguous.

## Check outcomes

Read `hostReport` on the last line of `spka review ID --all` when request facts are present. For just that report use `spka events ID --requests` or `spka events ID START END --requests`. The projection uses only the selected interval in log order. Send one `request.sent` per unique request. Follow it with `reply.received` or `proposal.ready` when applicable. Send `change.applied` only after commit. Send `change.confirmed` only for explicit confirmation of that revision. `change.failed` clears the previous application.

Include `data.request` on each fact and `data.revision` on application and confirmation. Use 1–64 ASCII letters, digits, dots, underscores or hyphens. Assign separate request IDs to independent changes. The command reports unlinked facts separately.

| Status | Evidence in this interval |
|---|---|
| ambiguous | Missing or repeated request start |
| unverified | No current recorded application, even if a reply arrived |
| applied | Application reported, matching confirmation absent |
| confirmed | Host reported confirmation after applying the same revision |

A host report cannot demonstrate that the UI changed as intended. Compare the frames. An empty result does not establish that no requests occurred.

## Try alignment offline

From the repository root, use the synthetic sample twice to test matching.
No recording or connection to a running app is required.

```sh
SPKA_HOME="$PWD/docs/sample" spka compare latest latest --event closePreview
```

The action occurs at `00:01.958` on both sides. For real runs pass the two
resolved IDs. If the event data differs or repeats, pass two observed times.
Matching identifies a time only.

The preview and saved report give one `laterOffsetMs` for both recordings. Add it to `beforeMs` and `afterMs` to locate the second pair. A short clip can limit this delay. A null offset means one selection is already at the last available millisecond. Older versions without this field may show two different delays.

If automatic matching is ambiguous, `compare` prints bounded event-kind counts and the first six distinct times on each side. Two events at the same time still count twice for the matching decision. It does not print event payloads, pair times by position or treat a changed payload as a match. Inspect the recordings and pass explicit times when the action is known.

With `compare-if-revision`, put `--if-revision BEFORE_REV AFTER_REV` after
the two inputs using each inspection’s `inputRevision`. To save a preview,
run its `next` arguments with a new directory in place of `NEW_DIR`.
Check `beforeRevision`, `afterRevision`, `beforeMs` and `afterMs` in the
receipt against the preview. The directory holds `comparison.html` and
`comparison.json` with relative links. Local revisions stay in stdout.

A host can invoke the same executable directly from Rust. Run this on the
host's bounded worker after the user has agreed to the connection. Build the
payload from allowlisted values with a JSON encoder for variable data.

```rust
fn applied(cli: &std::path::Path, session: &str) -> std::io::Result<std::process::Output> {
    std::process::Command::new(cli)
        .args(["event", session, "change.applied", r#"{"request":"r7","item":"i3","revision":"v2"}"#])
        .output()
}
```

Check both the process result and exit status. Parse stdout only on success.
Keep the app usable if the recorder has closed.
