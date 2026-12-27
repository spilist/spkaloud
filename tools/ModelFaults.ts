type Fault = [guard: string, replacement: string];

export const faults: Record<string, Record<string, Fault>> = {
  Recording: {
    NoteBeforePublication: ['/\\ note # "pending" /\\ ~media', "/\\ ~media"],
    SavedNoteOnDisk: ['IF note = "durable" THEN "saved" ELSE "cancelled"', '"saved"'],
    CancelledNoteDiscarded: ['IF note = "durable" THEN "saved" ELSE "cancelled"', '"cancelled"'],
    HeldPicture: ['(~editing \\/ source = "mic")', "TRUE"],
    CurrentPreview: ["result = focus /\\ preview' = result", "preview' = result"],
    ChosenCopy: ['chosen # "none" /\\ exported = chosen', 'chosen # "none" /\\ exported # "none"'],
    SavedBeforeReply: ["ack < saved\n", "ack < 2\n"],
    CompleteOriginal: ['phase = "closing" /\\ media\n', 'phase = "closing"\n'],
    ApprovedStart: ['IF review THEN "waiting" ELSE "prepared"', '"prepared"'],
    DraggedRegion: ['IF region THEN "drag" ELSE "picker"', '"picker"'],
    NothingBeforeStart: ['Save == /\\ phase = "live"', 'Save == /\\ phase \\in {"prepared","live"}'],
  },
  Playback: {
    SoundRequiresPlay: ["wanted' = (wanted /\\ muted')", "wanted' = wanted"],
    NoEarlyResume: ["~wanted /\\ ~needsSeek", "~wanted"],
    PlaysOnIntent: ["wanted' = TRUE /\\ started' = ~seeking", "wanted' = TRUE /\\ started' = TRUE"],
    FailureStops: ["failed' = TRUE /\\ wanted' = FALSE", "failed' = TRUE /\\ wanted' = wanted"],
    NoCreditWhileSilent: ["muted' = ~muted /\\ previous' = None", "muted' = ~muted /\\ previous' = previous"],
    HeardSound: ["played \\cup {i \\in Sound \\cap Available :", "played \\cup {i \\in Sound :"],
  },
  Export: {
    ReviewedInput: ["chosen = None /\\ revision = observed", "chosen = None"],
    StartedInput: ["revision = chosen", "revision[1] = chosen[1]"],
    UnchangedExcerpt: ["published = None /\\ revision = started", "published = None /\\ revision[2] = started[2]"],
    MatchingReceipt: ["receipt # None /\\ receipt = chosen", "receipt # None"],
  },
};
