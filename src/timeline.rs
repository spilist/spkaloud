pub fn elapsed(start: u64, now: u64) -> u64 {
    now.saturating_sub(start)
}

#[derive(Clone, Copy, Default)]
pub enum Occurrence {
    #[default]
    Missing,
    Once(u64),
    Repeated,
}

impl Occurrence {
    pub fn observe(&mut self, ms: u64) {
        *self = match *self {
            Self::Missing => Self::Once(ms),
            Self::Once(_) => Self::Repeated,
            Self::Repeated => Self::Repeated,
        };
    }
}
