pub fn outcome(single: bool, applied: bool, confirmed: bool) -> &'static str {
    if single {
        if applied {
            if confirmed { "confirmed" } else { "applied" }
        } else {
            "unverified"
        }
    } else {
        "ambiguous"
    }
}

pub fn project_time(ms: u64, origin: u64, stop: u64) -> u64 {
    ms.min(stop).saturating_sub(origin)
}

pub fn explicit_note(host: bool, marked: bool) -> bool {
    !host && marked
}

pub fn rewind_note(ms: u64) -> u64 {
    ms.saturating_sub(5000)
}

pub fn page(cursor: u64, lo: u64, hi: u64) -> (u64, u64, u64) {
    (
        lo.max(cursor.saturating_sub(2000)),
        hi.min(cursor.saturating_add(60000)),
        hi.min(hi.min(cursor.saturating_add(60000)).saturating_add(2000)),
    )
}

pub fn valid_window(from: u64, to: u64, duration: u64) -> bool {
    from < to && to <= duration
}

pub fn neighborhood(ms: u64, radius: u64, duration: u64, lo: u64, hi: u64) -> (u64, u64) {
    (
        lo.max(ms.saturating_sub(radius)),
        hi.min(ms + radius.min(duration.saturating_sub(ms))),
    )
}

pub const BEFORE: &str = "before-";
pub const AFTER: &str = "after-";

pub fn keep_event_field(field: &str) -> bool {
    field != "session"
}

pub fn offset(ms: u64, from: u64) -> u64 {
    ms.saturating_sub(from)
}

pub fn in_interval(ms: u64, from: u64, to: u64) -> bool {
    from <= ms && ms < to
}

pub fn allows_commands(scope: &str) -> bool {
    scope == "app" || scope == "window"
}

pub fn nonempty(duration: u64, bytes: u64) -> bool {
    duration > 0 && bytes > 0
}

pub fn complete(duration: u64, expected: u64, actual: u64) -> bool {
    duration > 0 && expected > 0 && expected == actual
}
