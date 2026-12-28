#[derive(Clone, Copy)]
pub enum Progress {
    Missing,
    Pending,
    Applied,
    Confirmed,
    Duplicate,
}

#[derive(Clone, Copy)]
pub enum Fact {
    Sent,
    Apply,
    Match,
    Clear,
    Other,
}

pub fn advance(state: Progress, fact: Fact) -> Progress {
    use Fact::*;
    use Progress::*;
    match (state, fact) {
        (Missing, Sent) => Pending,
        (Pending | Applied | Confirmed, Sent) => Duplicate,
        (Pending | Confirmed, Apply) => Applied,
        (Applied, Match) => Confirmed,
        (Applied | Confirmed, Clear) => Pending,
        _ => state,
    }
}

pub fn include_audio(declared: bool, silent: bool) -> bool {
    declared && !silent
}

pub fn project_time(ms: u64, origin: u64, stop: u64) -> u64 {
    ms.min(stop).saturating_sub(origin)
}

pub fn explicit_note(host: bool, marked: bool) -> bool {
    !host && marked
}

pub fn note_visible(start: u64, stop: u64, cursor: u64) -> bool {
    start == cursor || cursor < stop
}

pub fn note_scan(first: u64, last_end: u64, cursor: u64) -> u64 {
    if cursor < last_end { first } else { cursor }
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

pub fn contexts(start: u64, hi: u64, ms: u64) -> (u64, u64) {
    let slot = |t: u64| start + t.saturating_sub(start) / 60000 * 60000;
    (
        slot(ms.saturating_sub(2000)),
        slot(ms.saturating_add(2000).min(hi.saturating_sub(1))),
    )
}

pub fn slot_index(start: u64, width: u64, ms: u64) -> u64 {
    ms.saturating_sub(start) / width
}

pub fn near_peak(score: u64, peak: u64) -> bool {
    score >= peak - peak / 5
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
