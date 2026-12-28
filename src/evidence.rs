use crate::{
    policy,
    review::{self, is_note},
    timeline::Occurrence,
};
use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use std::{collections::BTreeMap, fs, path::Path};

fn duration(summary: &Value) -> Result<u64> {
    summary["durationMs"]
        .as_u64()
        .filter(|n| *n > 0)
        .context("No readable duration")
}

fn actions(summary: &Value, lo: u64, hi: u64, mut accept: impl FnMut(&Value, u64)) -> Result<()> {
    if !summary["eventLog"].is_string() {
        return Ok(());
    }
    review::visit(summary, lo, hi, |row, ms| {
        if review::is_host(&row) || !matches!(row["kind"].as_str(), Some("move" | "release")) {
            accept(&row, ms)
        }
        Ok(())
    })
}

fn changes(summary: &Value, lo: u64, hi: u64) -> Result<Vec<[u64; 2]>> {
    let scanned;
    let source = if summary["changes"].is_array() {
        &summary["changes"]
    } else {
        scanned = review::analyze(
            "scan",
            summary["video"].as_str().context("Missing video")?,
            &[lo.to_string(), hi.to_string()],
        )?;
        &scanned
    };
    Ok(source
        .as_array()
        .context("Invalid screen index")?
        .iter()
        .filter_map(|c| {
            let ms = c[0].as_u64()?;
            policy::in_interval(ms, lo, hi).then_some([ms, c[1].as_u64()?])
        })
        .collect())
}

fn append_range(ranges: &mut Vec<[u64; 2]>, start: u64, end: u64) {
    match ranges.last_mut() {
        Some(prev) if prev[1] >= start => prev[1] = prev[1].max(end),
        _ => ranges.push([start, end]),
    }
}

fn uncovered(lo: u64, hi: u64, windows: impl IntoIterator<Item = (u64, u64)>) -> Vec<[u64; 2]> {
    let mut gaps = Vec::new();
    let mut cursor = lo;
    for (from, to) in windows {
        if from > cursor {
            gaps.push([cursor, from]);
        }
        cursor = cursor.max(to);
    }
    if cursor < hi {
        gaps.push([cursor, hi]);
    }
    gaps
}

fn reported_gap(s: &Value) -> bool {
    s["notes"]
        .as_array()
        .is_some_and(|notes| notes.iter().any(|v| v == "micGap"))
}

fn capture_gaps(s: &Value, lo: u64, hi: u64) -> Option<Vec<[u64; 2]>> {
    let raw = s["gapsMs"].as_array()?;
    if raw.is_empty() && reported_gap(s) {
        return None;
    }
    let mut gaps: Vec<_> = raw
        .iter()
        .filter_map(|gap| {
            let (a, b) = (gap[0].as_u64()?, gap[1].as_u64()?);
            (a < b).then_some([a, b])
        })
        .collect();
    if !raw.is_empty() && gaps.is_empty() {
        return None;
    }
    gaps.sort_unstable();
    let mut merged = Vec::new();
    for [a, b] in gaps {
        let (start, end) = (a.max(lo), b.min(hi));
        if start < end {
            append_range(&mut merged, start, end);
        }
    }
    Some(merged)
}

struct SoundMap {
    ranges: Option<Vec<[u64; 2]>>,
    gaps: Option<Vec<[u64; 2]>>,
}

fn sound_map(s: &Value, step: u64, lo: u64, hi: u64, onset: impl FnMut(u64)) -> Result<SoundMap> {
    duration(s)?;
    let gaps = capture_gaps(s, lo, hi);
    let ranges = sound_ranges(
        s,
        step,
        [lo, hi],
        gaps.as_deref().unwrap_or_default(),
        |_| true,
        onset,
    );
    Ok(SoundMap { ranges, gaps })
}

fn sound_ranges(
    s: &Value,
    step: u64,
    [lo, hi]: [u64; 2],
    gaps: &[[u64; 2]],
    include: impl Fn(u64) -> bool,
    mut onset: impl FnMut(u64),
) -> Option<Vec<[u64; 2]>> {
    let available = uncovered(lo, hi, gaps.iter().map(|&[a, b]| (a, b)));
    let mut ranges = Vec::new();
    let mut measured = false;
    for [from, to] in available {
        let first = lo.max(from / step * step);
        let mut strong = false;
        for (start, end, peak) in review::meter_bins(s, step, first, hi) {
            if start >= to {
                break;
            }
            measured |= peak.is_some();
            if peak.is_some_and(|db| db >= review::SIGNAL_DB) && include(start) {
                append_range(&mut ranges, start.max(from), end.min(to));
            }
            let audible = peak.is_some_and(|db| db >= -45);
            if audible && !strong {
                onset(start.max(from));
            }
            strong = audible;
        }
    }
    measured.then_some(ranges)
}

pub fn timeline(mut summary: Value, focus: Option<u64>) -> Result<Value> {
    let end = duration(&summary)?;
    if let Some(time) = focus {
        ensure!(time < end, "Time outside recording");
        summary["focusMs"] = json!(time);
    }
    let mut step = 1000;
    if summary["microphone"] == true
        && (end <= 180_000 || summary["levels"].is_null() && end <= 1_800_000)
    {
        let interval = end.div_ceil(1600).max(50);
        if let Ok(levels) = review::analyze(
            "levels",
            summary["video"].as_str().context("Missing movie")?,
            &[interval.to_string()],
        ) {
            summary["levels"] = levels;
            step = interval;
            summary["intervalMs"] = interval.into();
        }
    }
    let sound = sound_map(&summary, step, 0, end, |_| {})?;
    summary["soundMs"] = json!(sound.ranges);
    summary["gapsMs"] = json!(sound.gaps);
    let mut ticks = Vec::new();
    let mut drag = None;
    actions(&summary, 0, end, |row, ms| {
        let kind = if review::is_host(row) {
            "host"
        } else {
            row["kind"].as_str().unwrap_or("event")
        };
        if kind == "drag" {
            if drag.is_some_and(|t| ms < t + 150) {
                return;
            }
            drag = Some(ms);
        }
        ticks.push(if is_note(row) {
            row.clone()
        } else if review::is_host(row) {
            json!({"ms":ms,"kind":kind,"name":row["kind"]})
        } else {
            json!({"ms":ms,"kind":kind})
        });
    })?;
    ticks.sort_by_key(|v| v["ms"].as_u64());
    summary.as_object_mut().unwrap().remove("eventBlocks");
    summary["ticks"] = ticks.into();
    review::check_revision(&summary, "opening")?;
    Ok(summary)
}

fn bounds(args: &[&str], end: u64) -> Result<(u64, u64)> {
    let (lo, hi) = match args {
        [] => (0, end),
        [a, b] => (review::time(a)?, review::time(b)?),
        _ => anyhow::bail!("Expected START END or no bounds"),
    };
    ensure!(policy::valid_window(lo, hi, end), "Invalid interval");
    Ok((lo, hi))
}

pub fn moments(s: Value, args: &[&str]) -> Result<()> {
    let end = duration(&s)?;
    let (lo, hi) = bounds(args, end)?;
    let mut cues = Vec::new();
    for [ms, score] in changes(&s, lo, hi)? {
        cues.push((ms, "visual", score.min(2000)));
    }
    let mut explicit = Vec::new();
    let mut click = None;
    actions(&s, lo, hi, |row, ms| {
        if is_note(row) {
            explicit.push((ms, json!({"ms":ms,"signals":["annotation"],"samples":1})));
            return;
        }
        let (kind, score) = match row["kind"].as_str() {
            _ if review::is_host(row) => ("host", 3500),
            Some("click" | "doubleClick" | "rightClick") => {
                let rapid = click.is_some_and(|t| ms < t + 600);
                click = Some(ms);
                if rapid {
                    ("rapidClicks", 5000)
                } else {
                    ("click", 2200)
                }
            }
            Some("drag") => ("drag", 2100),
            Some("command") if row["action"] == "undo" => ("undo", 5500),
            Some("typing" | "scroll") => ("input", 400),
            _ => ("action", 1800),
        };
        cues.push((ms, kind, score))
    })?;
    let sound = sound_map(&s, 1000, lo, hi, |ms| cues.push((ms, "audioOnset", 800)))?;
    cues.sort_by_key(|cue| cue.0);
    let mut rows = Vec::new();
    let mut rest = &cues[..];
    while let Some(&(start, _, _)) = rest.first() {
        let length =
            rest.partition_point(|cue| cue.0 < start + if args.is_empty() { 650 } else { 160 });
        let (burst, next) = rest.split_at(length);
        rest = next;
        let mut reasons = BTreeMap::new();
        for &(_, kind, score) in burst {
            let best = reasons.entry(kind).or_insert(0);
            *best = score.max(*best);
        }
        let &(_, strongest, peak) = burst.iter().max_by_key(|cue| cue.2).unwrap();
        let ms = burst
            .iter()
            .find(|cue| cue.1 == strongest && policy::near_peak(cue.2, peak))
            .unwrap()
            .0;
        let rank: u64 = reasons.values().sum();
        rows.push((
            rank,
            ms,
            0usize,
            json!({"ms":ms,"signals":reasons.keys().collect::<Vec<_>>(),"samples":burst.len()}),
        ));
    }
    let total = rows.len() + explicit.len();
    if rows.len() > 24 {
        let width = (hi - lo).div_ceil(12);
        let mut count = [0usize; 12];
        rows.sort_by_key(|r| std::cmp::Reverse(r.0));
        for row in &mut rows {
            let bucket = &mut count[((row.1 - lo) / width) as usize];
            row.2 = *bucket;
            *bucket += 1;
        }
        rows.sort_by_key(|r| (r.2 != 0, std::cmp::Reverse(r.0), r.2));
        rows.truncate(24);
    }
    let annotations = explicit.len();
    rows.extend(
        explicit
            .into_iter()
            .map(|(ms, item)| (u64::MAX, ms, 0, item)),
    );
    let best = rows.iter().max_by_key(|r| r.0).map(|r| r.1);
    rows.sort_by_key(|r| r.1);
    let gaps = uncovered(
        lo,
        hi,
        rows.iter()
            .map(|row| policy::neighborhood(row.1, 1500, end, lo, hi)),
    );
    let mut result = json!({"sampled":true,"annotations":annotations, "outsideDefaultWindowsMs":gaps,"soundMs":sound.ranges,"captureGapsMs":sound.gaps,
        "sequential":review::command(&s,"review",[lo.to_string(),hi.to_string()]),
        "id":s["id"],"fromMs":lo,"toMs":hi,"candidates":total,
        "moments":rows.into_iter().map(|r|r.3).collect::<Vec<_>>(),"source":if s["changes"].is_array(){"index"}else{"decoded"},
        "coverage":review::coverage(&s),
        "next":best.map(|ms|review::command(&s,"around",[ms.to_string(),lo.to_string(),hi.to_string()]))});
    if sound.gaps.is_none() && reported_gap(&s) {
        result["recordingGapLocationUnknown"] = true.into();
    }
    review::check_revision(&s, "finding moments")?;
    println!("{result}");
    Ok(())
}

fn parallel<A: Send, B>(
    first: impl FnOnce() -> Result<A> + Send,
    second: impl FnOnce() -> Result<B>,
) -> Result<(A, B)> {
    std::thread::scope(|scope| {
        let worker = std::thread::Builder::new().spawn_scoped(scope, first)?;
        let second = second();
        let first = worker
            .join()
            .map_err(|_| anyhow::anyhow!("Evidence worker stopped"))??;
        Ok((first, second?))
    })
}

fn user_note(row: &Value, ms: u64, stop: u64) -> Value {
    let mut item = json!({"ms":ms,"kind":"annotation","source":"userNote"});
    for key in ["text", "rect", "markedMs", "untilMs", "truncated"] {
        if let Some(field) = row.get(key) {
            item[key] = field.clone();
        }
    }
    review::project_note(&mut item, 0, stop);
    item
}

struct ContextPlan<'a> {
    source: &'a Value,
    at: u64,
    lo: u64,
    hi: u64,
    times: Vec<u64>,
    evidence: Value,
    links: Vec<Value>,
    active: Option<usize>,
}

fn context<'a>(s: &'a Value, at: u64, range: &[&str]) -> Result<ContextPlan<'a>> {
    let end = duration(s)?;
    let (start, stop) = bounds(range, end)?;
    ensure!(
        policy::in_interval(at, start, stop),
        "Time outside selected interval"
    );
    let (mut lo, mut hi) = policy::neighborhood(at, 1500, end, start, stop);
    let mut held = None;
    let mut notes = BTreeMap::<u64, u64>::new();
    let mut remember = |ms: u64, until: u64| {
        notes
            .entry(ms)
            .and_modify(|last| *last = (*last).max(until))
            .or_insert(until);
    };
    review::active_notes(s, start, at, |ms, until| {
        if ms == at {
            lo = policy::rewind_note(at).max(start);
            held = Some(held.unwrap_or(0).max(until.min(stop - 1)));
            hi = hi.max(until.saturating_add(1500).min(stop));
        } else {
            remember(ms, until.min(stop));
        }
    })?;
    let changes = changes(s, lo, hi)?;
    let mut ticks = Vec::new();
    let mut count = 0;
    let mut automatic = 0;
    actions(s, lo, hi, |row, ms| {
        count += 1;
        let item = if review::is_host(row) {
            json!({"ms":ms,"kind":row["kind"],"host":true})
        } else if is_note(row) {
            let until = row["untilMs"].as_u64().unwrap_or(ms).max(ms).min(stop);
            remember(ms, until);
            user_note(row, ms, stop)
        } else {
            automatic += 1;
            if automatic > 32 {
                return;
            }
            let mut item = json!({"ms":ms,"kind":row["kind"],"source":"interaction"});
            for key in ["action", "x", "y"] {
                if let Some(field) = row.get(key) {
                    item[key] = field.clone();
                }
            }
            item
        };
        ticks.push(item)
    })?;
    ticks.sort_by_key(|v| v["ms"].as_u64());
    let result = changes
        .iter()
        .find(|c| c[0] > at && c[0] <= at + 600)
        .map_or(at, |v| v[0]);
    let mut times = vec![
        at.saturating_sub(250).max(lo),
        at,
        result,
        (result + 300).min(hi - 1),
    ];
    if let Some(until) = held {
        let prior = changes
            .iter()
            .rev()
            .find(|p| p[0] < at)
            .map_or(lo, |p| p[0].saturating_sub(150).max(lo));
        times = vec![lo, prior, at, (until + 300).min(hi - 1)];
    }
    times.dedup();
    let available = s["eventLog"].is_string();
    let observed = review::interactions_measured(s) || automatic > 0;
    let mut evidence = json!({"omittedActions":count-ticks.len(),"ms":at,"fromMs":lo,"toMs":hi,
        "actions":available.then_some(ticks),"eventCount":available.then_some(count),"actionCount":observed.then_some(automatic),
        "coverage":review::coverage(s),"changes":changes});
    let active = notes
        .iter()
        .rposition(|(&ms, &until)| ms <= at && policy::note_visible(ms, until, at));
    let links = notes
        .into_iter()
        .map(|(ms, until)| {
            let (a, _) = policy::neighborhood(ms, 60000, end, start, stop);
            let (_, b) = policy::neighborhood(until, 60000, end, start, stop);
            let exact = review::command(
                s,
                "around",
                [ms.to_string(), start.to_string(), stop.to_string()],
            );
            let context = review::command(
                s,
                "review",
                [
                    a.to_string(),
                    b.to_string(),
                    "--all".into(),
                    "--out".into(),
                    "NEW_DIR".into(),
                ],
            );
            json!({"ms":ms,"untilMs":until,"exact":exact,"context":context})
        })
        .collect::<Vec<_>>();
    evidence["crop"] = s["reviewCrop"].clone();
    if s["microphone"] == true {
        if let Some(gaps) = capture_gaps(s, lo, hi) {
            evidence["captureGapsMs"] = json!(gaps);
        } else if reported_gap(s) {
            evidence["recordingGapLocationUnknown"] = true.into();
        }
    }
    Ok(ContextPlan {
        source: s,
        at,
        lo,
        hi,
        times,
        evidence,
        links,
        active,
    })
}

impl ContextPlan<'_> {
    fn delays(&self) -> (u64, u64) {
        (
            self.times.last().copied().unwrap_or(self.at) - self.at,
            self.hi - 1 - self.at,
        )
    }

    fn include(&mut self, delay: u64) {
        let time = self.at + delay;
        if let Err(index) = self.times.binary_search(&time) {
            self.times.insert(index, time);
        }
    }
}

fn deliver(plan: ContextPlan<'_>, prefix: &str, output: Option<&Path>) -> Result<Value> {
    let ContextPlan {
        source: s,
        at,
        lo,
        hi,
        times,
        mut evidence,
        links,
        active,
    } = plan;
    if let Some(dest) = output {
        review::stage(dest, |dir| {
            let targets = times
                .iter()
                .map(|&ms| (ms, dir.join(format!("{ms}.png"))))
                .collect::<Vec<_>>();
            let rects: Vec<_> = evidence["actions"]
                .as_array()
                .into_iter()
                .flatten()
                .filter(|r| r["ms"] == at && r["kind"] == "annotation" && r["host"] != true)
                .filter_map(|r| r.get("rect"))
                .collect();
            let n = if s["reviewCrop"].is_array() {
                0
            } else {
                rects.len()
            };
            let voice = dir.join("voice.wav");
            let audio = review::frames(
                s,
                &targets,
                (n > 0).then_some((at, rects.as_slice())),
                (s["microphone"] == true).then_some((lo, hi, voice.as_path())),
            )?;
            if n > 0 {
                evidence["regions"] = json!(
                    (1..=n)
                        .map(|i| format!("region-{i}.png"))
                        .collect::<Vec<_>>()
                );
            }
            evidence["frames"] = json!(
                times
                    .iter()
                    .map(|ms| format!("{ms}.png"))
                    .collect::<Vec<_>>()
            );
            if s["microphone"] == true {
                evidence["audio"] = json!("voice.wav");
                audio_coverage(&mut evidence, &audio, Some(&voice))?;
            }
            std::fs::write(
                dir.join("evidence.json"),
                serde_json::to_vec_pretty(&evidence)?,
            )?;
            review::check_revision(s, "saving context")?;
            Ok(dir.to_owned())
        })?;
        evidence["annotations"] = json!(links);
        evidence["output"] = json!(dest);
        return Ok(evidence);
    }
    evidence["annotations"] = json!(links);
    let id = &s["id"];
    let frames = times
        .iter()
        .map(|ms| review::command(s, "frame", [ms.to_string(), format!("{prefix}{ms}.png")]))
        .collect::<Vec<_>>();
    evidence["id"] = id.clone();
    evidence["frames"] = json!(frames);
    evidence["audio"] = json!((s["microphone"] == true).then(|| review::command(
        s,
        "audio",
        [lo.to_string(), hi.to_string(), format!("{prefix}voice.wav")]
    )));
    evidence["next"] = if let Some(i) = active.or((links.len() == 1).then_some(0)) {
        let link = &links[i];
        link[if link["ms"] == at { "context" } else { "exact" }].clone()
    } else if s["reviewCrop"].is_array() {
        review::command(s, "review", [lo.to_string(), hi.to_string()])
    } else {
        review::command(s, "moments", [lo.to_string(), hi.to_string()])
    };
    review::check_revision(s, "reading context")?;
    Ok(evidence)
}

pub fn around(mut s: Value, at: u64, args: &[&str], crop: Option<&str>) -> Result<()> {
    let (range, dest) = match args {
        [bounds @ .., "--out", dir] => (bounds, Some(Path::new(dir))),
        _ => (args, None),
    };
    let (start, stop) = bounds(range, duration(&s)?)?;
    ensure!(
        policy::in_interval(at, start, stop),
        "Time outside selected interval"
    );
    review::select(&mut s, at, crop)?;
    println!("{}", deliver(context(&s, at, range)?, "", dest)?);
    Ok(())
}

pub fn events(s: Value, args: &[&str]) -> Result<()> {
    let range = match args {
        [range @ .., "--requests"] => range,
        [] => return review::events(&s, 0, u64::MAX),
        [from, to] => return review::events(&s, review::time(from)?, review::time(to)?),
        _ => anyhow::bail!("Expected START END or no bounds"),
    };
    let (lo, hi) = bounds(range, duration(&s)?)?;
    ensure!(s["eventLog"].is_string(), "No event log for this input");
    let mut log = Requests::default();
    review::visit(&s, lo, hi, |row, ms| {
        log.record(&row, ms);
        Ok(())
    })?;
    review::check_revision(&s, "reading requests")?;
    println!("{}", log.report(lo, hi));
    Ok(())
}

#[derive(Default)]
struct Requests {
    groups: BTreeMap<String, Vec<Value>>,
    unlinked: usize,
}

impl Requests {
    fn record(&mut self, row: &Value, ms: u64) {
        if !review::is_host(row) {
            return;
        }
        let Some(
            kind @ ("request.sent" | "reply.received" | "proposal.ready" | "change.applied"
            | "change.confirmed" | "change.failed"),
        ) = row["kind"].as_str()
        else {
            return;
        };
        let token = |key: &str| {
            row["data"][key].as_str().filter(|v| {
                !v.is_empty()
                    && v.len() <= 64
                    && v.bytes()
                        .all(|b| b.is_ascii_alphanumeric() || b"._-".contains(&b))
            })
        };
        let Some(request) = token("request") else {
            self.unlinked += 1;
            return;
        };
        let mut fact = json!({"kind":kind,"ms":ms});
        if kind == "change.applied" || kind == "change.confirmed" {
            if let Some(revision) = token("revision") {
                fact["revision"] = revision.into();
            } else {
                self.unlinked += 1;
            }
        }
        self.groups
            .entry(request.to_owned())
            .or_default()
            .push(fact);
    }

    fn report(self, lo: u64, hi: u64) -> Value {
        let Self { groups, unlinked } = self;
        let mut requests = Vec::new();
        for (request, events) in groups {
            use policy::{Fact, Progress};
            let mut state = Progress::Missing;
            let mut revision = None;
            for event in &events {
                let fact = match event["kind"].as_str() {
                    Some("request.sent") => Fact::Sent,
                    Some("change.applied") => {
                        revision = event.get("revision");
                        if revision.is_some() {
                            Fact::Apply
                        } else {
                            Fact::Clear
                        }
                    }
                    Some("change.confirmed") if revision == Some(&event["revision"]) => Fact::Match,
                    Some("change.failed") => Fact::Clear,
                    _ => Fact::Other,
                };
                state = policy::advance(state, fact);
            }
            let status = match state {
                Progress::Missing | Progress::Duplicate => "ambiguous",
                Progress::Pending => "unverified",
                Progress::Applied => "applied",
                Progress::Confirmed => "confirmed",
            };
            requests.push(json!({"request":request,"status":status,"events":events}));
        }
        requests.sort_by_key(|r| r["events"][0]["ms"].as_u64());
        json!({"rangeMs":[lo,hi],"unlinked":unlinked,"requests":requests})
    }
}

const MAX_CANDIDATE_KINDS: usize = 12;
const MAX_CANDIDATE_TIMES: usize = 6;
const MAX_CANDIDATE_SUMMARY_BYTES: usize = 1600;

#[derive(Default)]
struct EventTimes {
    count: usize,
    earliest: Vec<u64>,
}

impl EventTimes {
    fn add(&mut self, ms: u64) {
        self.count += 1;
        if let Err(i) = self.earliest.binary_search(&ms)
            && i < MAX_CANDIDATE_TIMES
        {
            self.earliest.insert(i, ms);
            self.earliest.truncate(MAX_CANDIDATE_TIMES);
        }
    }

    fn summary(&self) -> String {
        let mut samples = self.earliest.iter().map(u64::to_string).collect::<Vec<_>>();
        if self.count > samples.len() {
            samples.push(format!("+{} more", self.count - samples.len()));
        }
        format!("{} at [{}]", self.count, samples.join(", "))
    }
}

#[derive(Default)]
struct CandidateKind {
    times: [EventTimes; 2],
    payloads: BTreeMap<String, [Occurrence; 2]>,
    exact_payload_groups: usize,
}

impl CandidateKind {
    fn observe(&mut self, side: usize, index: usize, payload: String, ms: u64) {
        self.times[side].add(ms);
        if side == index {
            self.payloads.entry(payload).or_default()[side].observe(ms);
        } else if let Some(pair) = self.payloads.get_mut(&payload) {
            if matches!(pair[side], Occurrence::Missing) {
                self.exact_payload_groups += 1;
            }
            pair[side].observe(ms);
        }
    }
}

type Anchors = BTreeMap<String, CandidateKind>;

fn anchors(sources: [&Value; 2], requested: Option<&str>) -> Result<Anchors> {
    let mut result = Anchors::new();
    let sizes = sources.map(|s| s["eventBytes"].as_u64());
    let index = usize::from(sizes[0] > sizes[1]);
    for side in [index, 1 - index] {
        let s = sources[side];
        actions(s, 0, duration(s)?, |row, ms| {
            if review::is_host(row)
                && let Some(kind) = row["kind"].as_str()
                && requested.is_none_or(|name| name == kind)
            {
                result.entry(kind.to_owned()).or_default().observe(
                    side,
                    index,
                    row["data"].to_string(),
                    ms,
                );
            }
        })?;
    }
    Ok(result)
}

fn unique_anchor(anchors: &Anchors) -> Option<(u64, u64, &str)> {
    let mut matches = anchors.iter().flat_map(|(kind, group)| {
        group.payloads.values().filter_map(move |pair| match *pair {
            [Occurrence::Once(x), Occurrence::Once(y)] => Some((x, y, kind.as_str())),
            _ => None,
        })
    });
    let first = matches.next()?;
    matches.next().is_none().then_some(first)
}

fn candidate_summary(anchors: &Anchors) -> String {
    let mut kinds = anchors.iter().collect::<Vec<_>>();
    kinds.sort_by(|(left_kind, left), (right_kind, right)| {
        right
            .exact_payload_groups
            .cmp(&left.exact_payload_groups)
            .then_with(|| left_kind.cmp(right_kind))
    });
    let mut parts = Vec::new();
    for (kind, candidate) in kinds.iter().take(MAX_CANDIDATE_KINDS) {
        parts.push(format!(
            "{} (ms) · before {} · after {} · matching payloads {}",
            kind.escape_debug(),
            candidate.times[0].summary(),
            candidate.times[1].summary(),
            candidate.exact_payload_groups
        ));
    }
    if kinds.len() > MAX_CANDIDATE_KINDS {
        parts.push(format!(
            "+{} more event kinds",
            kinds.len() - MAX_CANDIDATE_KINDS
        ));
    }
    let mut summary = if parts.is_empty() {
        "none".to_owned()
    } else {
        parts.join(" | ")
    };
    if summary.len() > MAX_CANDIDATE_SUMMARY_BYTES {
        let mut boundary = MAX_CANDIDATE_SUMMARY_BYTES - 3;
        while !summary.is_char_boundary(boundary) {
            boundary -= 1;
        }
        summary.truncate(boundary);
        summary.push_str("...");
    }
    summary
}

pub fn compare(root: &Path, a: &str, b: &str, args: &[&str]) -> Result<()> {
    let (args, output) = match args {
        [rest @ .., "--out", dir] => (rest, Some(Path::new(dir))),
        _ => (args, None),
    };
    let (expected_a, expected_b, args) = match args {
        ["--if-revision", first, second, rest @ ..] => (Some(*first), Some(*second), rest),
        ["--if-revision", ..] => anyhow::bail!("Expected --if-revision BEFORE_REV AFTER_REV"),
        _ => (None, None, args),
    };
    ensure!(
        matches!(args, [] | [_, _]),
        "Expected --event KIND or TIME_BEFORE TIME_AFTER"
    );
    let (before, after) = parallel(
        || review::read_expected(root, a, expected_a).context("Before"),
        || review::read_expected(root, b, expected_b).context("After"),
    )?;
    let (first, second, alignment, alignment_mode) = if let [x, y] = args
        && *x != "--event"
    {
        (
            review::time(x)?,
            review::time(y)?,
            crate::comparison::EXPLICIT_TIMES.to_owned(),
            crate::comparison::ALIGNMENT_EXPLICIT_TIMES,
        )
    } else {
        let candidates = anchors([&before, &after], args.get(1).copied())?;
        let Some((x, y, kind)) = unique_anchor(&candidates) else {
            anyhow::bail!(
                "Choose one event with the same kind and payload occurring once in each recording. Use --event KIND or pass TIME_BEFORE TIME_AFTER. Review each timeline independently. {}",
                candidate_summary(&candidates)
            )
        };
        (x, y, kind.to_owned(), crate::comparison::ALIGNMENT_EVENT)
    };
    let check_pair = || {
        review::check_revision(&before, "comparing")?;
        review::check_revision(&after, "comparing")
    };
    let (mut before_plan, mut after_plan) = parallel(
        || context(&before, first, &[]),
        || context(&after, second, &[]),
    )?;
    let delay = crate::timeline::common_delay(before_plan.delays(), after_plan.delays());
    before_plan.include(delay);
    after_plan.include(delay);
    let contexts = |dir: Option<&Path>| {
        let left = dir.map(|p| p.join("before"));
        let right = dir.map(|p| p.join("after"));
        parallel(
            || deliver(before_plan, policy::BEFORE, left.as_deref()),
            || deliver(after_plan, policy::AFTER, right.as_deref()),
        )
    };
    let mut result = json!({"alignment":alignment,"alignmentMode":alignment_mode,"beforeMs":first,"afterMs":second,
        "laterOffsetMs":(delay > 0).then_some(delay),
        "beforeRevision":before["inputRevision"],"afterRevision":after["inputRevision"]});
    if let Some(dest) = output {
        let mut report = result.clone();
        report["before"] = "before/evidence.json".into();
        report["after"] = "after/evidence.json".into();
        review::stage(dest, |tmp| {
            let (before, after) = contexts(Some(tmp))?;
            fs::write(
                tmp.join("comparison.html"),
                crate::comparison::page(&before, &after, &report)?,
            )?;
            fs::write(
                tmp.join("comparison.json"),
                serde_json::to_vec_pretty(&report)?,
            )?;
            check_pair()?;
            Ok(tmp.to_owned())
        })?;
        result["manifest"] = json!(dest.join("comparison.json"));
        result["page"] = json!(dest.join("comparison.html"));
    } else {
        let (left, right) = contexts(None)?;
        result["before"] = left;
        result["after"] = right;
        let mut next = vec![
            json!("compare"),
            before["id"].clone(),
            after["id"].clone(),
            json!("--if-revision"),
            before["inputRevision"].clone(),
            after["inputRevision"].clone(),
        ];
        next.extend(args.iter().map(|arg| json!(arg)));
        next.extend([json!("--out"), json!("NEW_DIR")]);
        result["next"] = Value::Array(next);
        check_pair()?;
    }
    println!("{result}");
    Ok(())
}

fn source(s: &Value, named: bool) -> Value {
    let mut result = json!({"inputRevision":s["inputRevision"],"crop":s["reviewCrop"]});
    if named
        && s["external"] != true
        && let Some(id) = s["id"]
            .as_str()
            .and_then(|path| Path::new(path).file_name()?.to_str())
            .filter(|name| crate::archive::valid_id(name))
    {
        result["id"] = id.into();
    }
    result
}

fn bind(dir: &Path, s: &Value) -> Result<Value> {
    fs::create_dir_all(dir)?;
    let path = dir.join("source.json");
    if !path.try_exists()? {
        ensure!(
            fs::read_dir(dir)?.next().is_none(),
            "Choose an empty review directory"
        );
        let identity = source(s, s["id"].as_str().is_some_and(crate::archive::valid_id));
        review::stage(&path, |tmp| {
            let file = tmp.join("source.json");
            fs::write(&file, serde_json::to_vec_pretty(&identity)?)?;
            Ok(file)
        })?;
    }
    ensure!(path.symlink_metadata()?.is_file(), "Invalid review source");
    let saved: Value = serde_json::from_slice(&fs::read(path)?)?;
    ensure!(
        saved == source(s, saved.get("id").is_some()),
        "This folder belongs to another recording or revision. Check source.json and use the original input or a new directory"
    );
    Ok(saved)
}

fn seal(dir: &Path, page: &Value) -> Result<Value> {
    let mut hash = Sha256::new();
    hash.update(serde_json::to_vec(page)?);
    for name in std::iter::once("sheet.png").chain(page["audio"].as_str()) {
        let path = dir.join(name);
        let m = path.symlink_metadata()?;
        ensure!(m.is_file() && m.len() > 0, "Missing review media");
        hash.update(m.len().to_be_bytes());
        std::io::copy(&mut fs::File::open(path)?, &mut hash)?;
    }
    Ok(json!(format!("{:x}", hash.finalize())))
}

fn audio_coverage(record: &mut Value, report: &Value, staged: Option<&Path>) -> Result<()> {
    if !record["audio"].is_string() {
        record["paddedMs"] = json!([]);
        return Ok(());
    }
    let [from, to]: [u64; 2] = if let Some(times) = record.get("contextMs") {
        serde_json::from_value(times.clone())?
    } else {
        [
            record["fromMs"]
                .as_u64()
                .context("Missing incident start")?,
            record["toMs"].as_u64().context("Missing incident end")?,
        ]
    };
    let count = report["sourceSamples"]
        .as_u64()
        .context("Missing sample count")?;
    let gaps: Vec<[u64; 2]> =
        serde_json::from_value(report["paddedMs"].clone()).context("Missing audio coverage")?;
    let mut left = from;
    for &[a, b] in &gaps {
        ensure!(left <= a && a < b && b <= to, "Invalid audio coverage");
        left = b.saturating_add(1);
    }
    if count == 0 {
        ensure!(gaps == [[from, to]], "Incomplete audio coverage");
        record["audio"] = Value::Null;
        if let Some(file) = staged {
            fs::remove_file(file)?;
        }
    }
    record["sourceSamples"] = count.into();
    record["paddedMs"] = json!(gaps);
    Ok(())
}

fn restore(dest: &Path, page: &mut Value, mut bins: Vec<Value>) -> Result<()> {
    let path = dest.join("page.json");
    ensure!(
        dest.symlink_metadata()?.is_dir() && path.symlink_metadata()?.is_file(),
        "Invalid page"
    );
    let saved: Value = serde_json::from_slice(&fs::read(path)?)?;
    let windows = saved["windows"].as_array().context("Missing windows")?;
    ensure!(bins.len() == windows.len(), "Incomplete page");
    for (bin, window) in bins.iter_mut().zip(windows) {
        bin["frame"] = window["frame"].clone();
    }
    page["windows"] = bins.into();
    audio_coverage(page, &saved, None)?;
    page["sha256"] = seal(dest, page)?;
    ensure!(saved == *page, "Page damaged or inputs changed");
    Ok(())
}

fn sound_over_still_windows(
    s: &Value,
    windows: &[Value],
    gaps: &[[u64; 2]],
) -> Option<Vec<[u64; 2]>> {
    let flagged = |window: &Value| window["audioWithoutIndexedChange"] == true;
    if !windows.iter().any(flagged) {
        return None;
    }
    let bounds = [
        windows.first()?["fromMs"].as_u64()?,
        windows.last()?["toMs"].as_u64()?,
    ];
    sound_ranges(
        s,
        1000,
        bounds,
        gaps,
        |ms| flagged(&windows[review::window_index(bounds, ms)]),
        |_| {},
    )
    .filter(|ranges| !ranges.is_empty())
}

fn guide(page: &mut Value, s: &Value, gaps: &[[u64; 2]], compact: bool, batch: bool) {
    let windows = page["windows"].as_array().unwrap();
    let listen = sound_over_still_windows(s, windows, gaps);
    let host = windows
        .iter()
        .any(|w| w["hostEvents"].as_u64().is_some_and(|n| n > 0));
    if compact {
        let mut timeline = json!({});
        for key in [
            "fromMs",
            "actions",
            "dragSamples",
            "hostEvents",
            "signalSeconds",
            "peakDbFS",
            "cell",
            "ms",
            "change",
        ] {
            let column: Vec<_> = windows
                .iter()
                .map(|w| w.get(key).unwrap_or(&w["frame"][key]).clone())
                .collect();
            if column.iter().any(Value::is_number) {
                timeline[key] = column.into();
            }
        }
        page.as_object_mut().unwrap().remove("windows");
        page["timeline"] = timeline;
    }
    if let Some(listen) = listen {
        page["audioWithoutIndexedChangeMs"] = json!(listen);
    }
    if host && !batch {
        page["requests"] = review::command(
            s,
            "events",
            [
                page["rangeMs"][0].to_string(),
                page["rangeMs"][1].to_string(),
                "--requests".into(),
            ],
        );
    }
}

#[derive(Default)]
struct Plan {
    bins: BTreeMap<u64, Vec<Value>>,
    notes: BTreeMap<u64, Vec<Value>>,
    requests: Requests,
}

impl Plan {
    fn read(s: &Value, start: u64, lo: u64, hi: u64, all: bool) -> Result<Self> {
        let mut plan = Self::default();
        if !s["eventLog"].is_string() {
            return Ok(plan);
        }
        let (from, _, to) = policy::page(start, lo, hi);
        let range = if all { (lo, hi) } else { (from, to) };
        review::visit(s, range.0, range.1, |row, ms| {
            if all {
                plan.requests.record(&row, ms);
            }
            if ms < from
                || (!review::is_host(&row)
                    && matches!(row["kind"].as_str(), Some("move" | "release")))
            {
                return Ok(());
            }
            let (first, last) = policy::contexts(start, hi, ms);
            for cursor in [first, last]
                .into_iter()
                .take(if first == last || !all { 1 } else { 2 })
            {
                let (left, next, right) = policy::page(cursor, lo, hi);
                let bins = match plan.bins.entry(cursor) {
                    std::collections::btree_map::Entry::Occupied(e) => e.into_mut(),
                    std::collections::btree_map::Entry::Vacant(e) => {
                        e.insert(review::windows(s, left, right)?)
                    }
                };
                review::add_event(bins, [left, right], &row, ms);
                if all && is_note(&row) && policy::in_interval(ms, cursor, next) {
                    plan.notes
                        .entry(cursor)
                        .or_default()
                        .push(user_note(&row, ms, hi));
                }
            }
            Ok(())
        })?;
        Ok(plan)
    }
}

pub fn page(mut s: Value, args: &[&str], crop: Option<&str>) -> Result<()> {
    let (args, output, flac) = match args {
        [rest @ .., "--flac", "--out", dir] => (rest, Some(Path::new(dir)), true),
        [rest @ .., "--out", dir] => (rest, Some(Path::new(dir)), false),
        [.., "--flac"] => anyhow::bail!("Use --flac immediately before --out DIR"),
        _ => (args, None, false),
    };
    let (args, all) = match args {
        [rest @ .., "--all"] => (rest, true),
        _ => (args, false),
    };
    let (range, at) = match args {
        [rest @ .., "--at", ms] => (rest, Some(review::time(ms)?)),
        _ => (args, None),
    };
    let end = duration(&s)?;
    let (lo, hi) = bounds(range, end)?;
    let mut cursor = at.unwrap_or(lo);
    ensure!(
        policy::in_interval(cursor, lo, hi),
        "Page outside selected interval"
    );
    review::select(&mut s, cursor, crop)?;
    let mut plan = Plan::read(&s, cursor, lo, hi, all)?;
    let gaps = capture_gaps(&s, lo, hi);
    let mut renderer = review::Renderer::default();
    let output = if let Some(dir) = output {
        let build = crate::runtime::Build::current()?;
        Some((dir, build, bind(dir, &s)?))
    } else {
        None
    };
    loop {
        let (from, next, to) = policy::page(cursor, lo, hi);
        let mut command = vec![
            lo.to_string(),
            hi.to_string(),
            "--at".into(),
            next.to_string(),
        ];
        if all {
            command.push("--all".into());
        }
        let mut page = json!({"crop":s["reviewCrop"],"coverage":review::coverage(&s),"rangeMs":[lo,hi],"pageMs":[cursor,next],"contextMs":[from,to],"remainingMs":hi-next,"nextAtMs":(next<hi).then_some(next)});
        let mut missing = Vec::new();
        if let Some(gaps) = &gaps {
            let first = gaps.partition_point(|gap| gap[1] <= from);
            missing = gaps[first..]
                .iter()
                .take_while(|gap| gap[0] < to)
                .map(|&[a, b]| [a.max(from), b.min(to)])
                .collect();
            page["captureGapsMs"] = json!(missing);
        } else if reported_gap(&s) {
            page["recordingGapLocationUnknown"] = true.into();
        }
        let bins = match plan.bins.remove(&cursor) {
            Some(bins) => bins,
            None => review::windows(&s, from, to)?,
        };
        if let Some((dir, build, pinned)) = &output {
            page["rendererBuild"] = json!(build.id);
            page["source"] = pinned.clone();
            page["format"] = "review-16k-5".into();
            page["sheet"] = "sheet.png".into();
            if s["microphone"] == true {
                const MIN_FLAC_MS_AT_1_KHZ: u64 = 4608;
                page["audio"] = if flac && to - from >= MIN_FLAC_MS_AT_1_KHZ {
                    "voice.flac"
                } else {
                    "voice.wav"
                }
                .into();
            }
            let digest = Sha256::digest(serde_json::to_vec(&(&page, &bins))?);
            let key = format!("{digest:x}");
            let dest = dir.join(format!("{cursor}-{next}-{}", &key[..16]));
            let reused = dest.try_exists()?;
            if reused {
                restore(&dest, &mut page, bins)
                    .context("Cannot reuse this page. Preserve it and choose a new directory")?;
                build.check()?;
                review::check_revision(&s, "reusing a page")?;
            } else {
                review::stage(&dest, |tmp| {
                    let mut bins = bins;
                    let voice = page["audio"].as_str().map(|name| tmp.join(name));
                    let audio = renderer.render(
                        &s,
                        &mut bins,
                        Some(&tmp.join("sheet.png")),
                        voice.as_deref(),
                    )?;
                    audio_coverage(&mut page, &audio, voice.as_deref())?;
                    page["windows"] = bins.into();
                    build.check()?;
                    review::check_revision(&s, "extracting a page")?;
                    page["sha256"] = seal(tmp, &page)?;
                    fs::write(tmp.join("page.json"), serde_json::to_vec_pretty(&page)?)?;
                    Ok(tmp.to_owned())
                })?;
            }
            page["reused"] = reused.into();
            for key in ["sheet", "audio"] {
                if let Some(file) = page[key].as_str() {
                    page[key] = json!(dest.join(file));
                }
            }
            page["manifest"] = json!(dest.join("page.json"));
            if flac {
                command.push("--flac".into());
            }
            command.extend(["--out".into(), dir.display().to_string()]);
        } else {
            review::check_revision(&s, "reviewing")?;
            page["windows"] = bins.into();
            page["export"] = review::command(
                &s,
                "review",
                [
                    lo.to_string(),
                    hi.to_string(),
                    "--at".into(),
                    cursor.to_string(),
                    "--out".into(),
                    "NEW_DIR".into(),
                ],
            );
        }
        if s["eventLog"].is_string() {
            page["events"] = review::command(&s, "events", [from.to_string(), to.to_string()]);
        }
        let mut stamps: Vec<_> = page["windows"]
            .as_array()
            .unwrap()
            .iter()
            .flat_map(|w| w["annotationMs"].as_array().unwrap())
            .filter_map(Value::as_u64)
            .filter(|ms| policy::in_interval(*ms, cursor, next))
            .collect();
        stamps.sort_unstable();
        stamps.dedup();
        page["annotations"] = json!(
            stamps
                .into_iter()
                .map(|ms| review::command(
                    &s,
                    "around",
                    [ms.to_string(), lo.to_string(), hi.to_string()]
                ))
                .collect::<Vec<_>>()
        );
        page["id"] = s["id"].clone();
        page["next"] = json!((next < hi).then(|| review::command(&s, "review", command)));
        guide(&mut page, &s, &missing, all && output.is_some(), all);
        if let Some(notes) = plan.notes.remove(&cursor) {
            page["userNotes"] = notes.into();
        }
        if all && next == hi && (!plan.requests.groups.is_empty() || plan.requests.unlinked > 0) {
            page["hostReport"] = std::mem::take(&mut plan.requests).report(lo, hi);
        }
        use std::io::Write;
        writeln!(std::io::stdout().lock(), "{page}")?;
        if !all || next == hi {
            return Ok(());
        }
        cursor = next;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn repeated_timestamps_never_authorize_a_pair_and_samples_ignore_payload_order() {
        let mut anchors = Anchors::new();
        let slide = anchors.entry("slide".to_owned()).or_default();
        for ms in (7..10007).rev() {
            slide.observe(0, 0, "a".into(), ms);
        }
        for ms in [5, 1, 3, 2, 4, 6] {
            slide.observe(0, 0, "z".into(), ms);
        }
        assert_eq!(
            candidate_summary(&anchors),
            "slide (ms) · before 10006 at [1, 2, 3, 4, 5, 6, +10000 more] · after 0 at [] · matching payloads 0"
        );
        for index in 0..2 {
            let mut anchors = Anchors::new();
            let group = anchors.entry("same".into()).or_default();
            group.observe(index, index, "a".into(), 11);
            group.observe(1 - index, index, "a".into(), 19);
            assert_eq!(
                unique_anchor(&anchors),
                Some(if index == 0 {
                    (11, 19, "same")
                } else {
                    (19, 11, "same")
                })
            );
            anchors
                .get_mut("same")
                .unwrap()
                .observe(1 - index, index, "a".into(), 19);
            assert_eq!(unique_anchor(&anchors), None);
            assert_eq!(
                anchors["same"].times[1 - index].summary(),
                "2 at [19, +1 more]"
            );
        }
    }

    #[test]
    fn candidate_summary_is_bounded_and_does_not_expose_payloads() {
        let mut kinds = Anchors::new();
        for index in 0..13 {
            let group = kinds.entry(format!("slide-{index}")).or_default();
            group.observe(0, 0, format!("private-before-{index}"), index * 100);
            group.observe(1, 0, format!("private-after-{index}"), index * 200);
            assert_eq!(group.payloads.len(), 1);
        }
        let summary = candidate_summary(&kinds);
        assert!(summary.len() <= MAX_CANDIDATE_SUMMARY_BYTES);
        assert!(!summary.contains("private"));
        assert!(summary.contains("matching payloads 0"));
        assert!(summary.contains("more event kinds"));
    }

    #[test]
    fn candidate_summary_counts_repeated_and_changed_payloads_separately() {
        for index in 0..2 {
            let mut kinds = Anchors::new();
            let slide = kinds.entry("slide".into()).or_default();
            for side in [index, 1 - index] {
                for ms in [10, 20] {
                    slide.observe(side, index, "same".into(), ms + side as u64)
                }
                slide.observe(side, index, side.to_string(), 30 + side as u64);
            }
            assert_eq!(unique_anchor(&kinds), None);
            assert!(candidate_summary(&kinds).contains(
                "slide (ms) · before 3 at [10, 20, 30] · after 3 at [11, 21, 31] · matching payloads 1"
            ));
        }
    }

    #[test]
    fn page_audio_points_to_measured_time_across_windows_and_at_the_end() {
        let mut levels = vec![json!(-112); 63];
        levels[2] = Value::Null;
        levels[5] = json!(-18);
        levels[62] = json!(-50);
        let s = json!({"durationMs":62200,"levels":levels,"changes":[],"gapsMs":[[5200,5400]]});
        let page = |from, to| {
            let mut page =
                json!({"contextMs":[from,to],"windows":review::windows(&s,from,to).unwrap()});
            let gaps = capture_gaps(&s, from, to).unwrap();
            guide(&mut page, &s, &gaps, false, false);
            page
        };
        assert_eq!(
            page(0, 62000)["audioWithoutIndexedChangeMs"],
            json!([[5000, 5200], [5400, 6000]])
        );
        assert_eq!(
            page(58000, 62200)["audioWithoutIndexedChangeMs"],
            json!([[62000, 62200]])
        );
        for (lo, hi) in [(5001, 6000), (5000, 5999), (62000, 62199), (62001, 62200)] {
            let partial = page(lo, hi);
            assert!(partial["audioWithoutIndexedChangeMs"].is_null());
            assert!(partial["windows"][0]["signalSeconds"].is_null());
        }
        let first = page(0, 6000);
        assert_eq!(first["windows"][1]["signalSeconds"], 0);
        assert!(first["windows"][2]["signalSeconds"].is_null());
        assert_eq!(first["windows"][5]["signalSeconds"], 1);
    }

    #[test]
    fn sound_uses_only_whole_authorized_bins_and_stops_at_unknown_samples() {
        let s = json!({"durationMs":6200,"levels":[-3,-50,-49,null,-1,-51,-3]});
        let ranges = |lo, hi| sound_map(&s, 1000, lo, hi, |_| {}).unwrap().ranges;
        assert_eq!(
            ranges(1, 6200),
            Some(vec![[1000, 3000], [4000, 5000], [6000, 6200]])
        );
        assert_eq!(ranges(1000, 2999), Some(vec![[1000, 2000]]));
        assert_eq!(ranges(3000, 4000), None);
        assert_eq!(ranges(5000, 6000), Some(vec![]));
        assert_eq!(ranges(6000, 6199), None);
    }

    #[test]
    fn sound_and_onsets_exclude_gaps_and_partial_edge_bins() {
        let s = json!({"durationMs":5000,"levels":[-5,-5,-5,-5,-5],
            "gapsMs":[[2950,4100],[0,1250],[2800,3000],[1250,1500],[1660,1700]]});
        let mut onsets = Vec::new();
        let sound = sound_map(&s, 1000, 100, 4999, |ms| onsets.push(ms)).unwrap();
        assert_eq!(sound.ranges, Some(vec![[1500, 1660], [1700, 2800]]));
        assert_eq!(
            sound.gaps,
            Some(vec![[100, 1500], [1660, 1700], [2800, 4100]])
        );
        assert_eq!(onsets, [1500, 1700]);
        assert_eq!(
            sound_map(&s, 1000, 0, 1000, |_| panic!()).unwrap().ranges,
            None
        );
    }

    #[test]
    fn unlocated_gaps_are_distinct_from_an_empty_interval() {
        assert_eq!(capture_gaps(&json!({"gapsMs":[]}), 0, 1000), Some(vec![]));
        for gaps in [json!(null), json!([]), json!([[20, 10]])] {
            let s = json!({"gapsMs":gaps,"notes":["micGap"]});
            assert_eq!(capture_gaps(&s, 0, 1000), None);
        }
        let s = json!({"gapsMs":[[1000,1600]],"notes":["micGap"]});
        assert_eq!(capture_gaps(&s, 0, 1000), Some(vec![]));
    }

    #[test]
    fn a_range_is_nonempty_and_ends_inside_the_recording() {
        assert_eq!(bounds(&[], 5000).unwrap(), (0, 5000));
        assert_eq!(bounds(&["4999", "0:05"], 5000).unwrap(), (4999, 5000));
        for range in [
            ["0", "5001"],
            ["5000", "5000"],
            ["2", "1"],
            ["5000", "5001"],
        ] {
            assert!(bounds(&range, 5000).is_err(), "{range:?}");
        }
        assert!(bounds(&["0"], 5000).is_err());
    }

    #[test]
    fn a_request_is_confirmed_only_by_its_applied_revision() {
        let long = "r".repeat(65);
        let read = |events: &[(&str, Option<&str>)]| {
            let mut log = Requests::default();
            for (ms, (kind, revision)) in events.iter().enumerate() {
                let data = json!({"request":"r7","revision":revision});
                log.record(&json!({"kind":kind,"data":data}), ms as u64);
            }
            let report = log.report(0, 10);
            (
                report["requests"][0]["status"].as_str().unwrap().to_owned(),
                report["unlinked"].as_u64().unwrap(),
            )
        };
        let sent = ("request.sent", None);
        let applied = ("change.applied", Some("v1"));
        let confirmed = ("change.confirmed", Some("v1"));
        let failed = ("change.failed", None);
        for (events, status, unlinked) in [
            (vec![sent, applied, confirmed], "confirmed", 0),
            (vec![sent, applied, confirmed, failed], "unverified", 0),
            (
                vec![sent, applied, ("change.confirmed", Some("v2"))],
                "applied",
                0,
            ),
            (
                vec![sent, applied, ("change.confirmed", None)],
                "applied",
                1,
            ),
            (
                vec![sent, ("change.applied", None), confirmed],
                "unverified",
                1,
            ),
            (vec![sent, ("change.applied", Some(&long))], "unverified", 1),
            (vec![sent, ("change.applied", Some("v 1"))], "unverified", 1),
            (vec![sent, sent, applied, confirmed], "ambiguous", 0),
        ] {
            assert_eq!(read(&events), (status.to_owned(), unlinked), "{events:?}");
        }
        let mut log = Requests::default();
        log.record(&json!({"kind":"request.sent","request":"r7"}), 0);
        log.record(&json!({"kind":"request.sent","data":{"request":""}}), 0);
        log.record(&json!({"kind":"request.sent","data":null}), 0);
        let report = log.report(0, 1);
        assert_eq!(
            (&report["unlinked"], &report["requests"]),
            (&json!(2), &json!([]))
        );
    }
}
