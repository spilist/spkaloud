# Connect a host to spkaloud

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
