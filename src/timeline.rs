pub fn elapsed(start: u64, now: u64) -> u64 {
    now.saturating_sub(start)
}

pub fn common_delay((a, last_a): (u64, u64), (b, last_b): (u64, u64)) -> u64 {
    a.max(b).min(last_a.min(last_b))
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
