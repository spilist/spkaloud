pub fn elapsed(start: u64, now: u64) -> u64 {
    now.saturating_sub(start)
}
