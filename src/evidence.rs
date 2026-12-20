use crate::{policy, review};
use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use std::{collections::BTreeMap, fs, os::unix::fs::MetadataExt, path::Path};

fn duration(summary: &Value) -> Result<u64> {
    summary["durationMs"]
        .as_u64()
        .filter(|n| *n > 0)
        .context("No readable duration")
}

fn note(row: &Value) -> bool {
    policy::explicit_note(review::is_host(row), row["kind"] == "annotation")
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

pub fn timeline(root: &Path, id: &str, focus: Option<u64>) -> Result<Value> {
    let mut summary = review::read(root, id)?;
    let end = duration(&summary)?;
    if let Some(time) = focus {
        ensure!(time < end, "Time outside recording");
        summary["focusMs"] = json!(time);
    }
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
            summary["intervalMs"] = interval.into();
        }
    }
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
        ticks.push(if note(row) {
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

pub fn moments(root: &Path, id: &str, args: &[&str]) -> Result<()> {
    let s = review::read(root, id)?;
    let end = duration(&s)?;
    let (lo, hi) = bounds(args, end)?;
    let mut cues = Vec::new();
    for [ms, score] in changes(&s, lo, hi)? {
        cues.push((ms, "visual", score.min(2000)));
    }
    let mut explicit = Vec::new();
    let mut click = None;
    actions(&s, lo, hi, |row, ms| {
        if note(row) {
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
    let mut signal = false;
    for (i, level) in s["levels"].as_array().into_iter().flatten().enumerate() {
        let ms = i as u64 * 1000;
        let audible = level.as_i64().is_some_and(|db| db >= -45);
        if audible && !signal && policy::in_interval(ms, lo, hi) {
            cues.push((ms, "audioOnset", 800))
        }
        signal = audible;
    }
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
    let mut gaps = Vec::new();
    let mut cursor = lo;
    for row in &rows {
        let (from, to) = policy::neighborhood(row.1, 1500, end, lo, hi);
        if from > cursor {
            gaps.push([cursor, from]);
        }
        cursor = cursor.max(to);
    }
    if cursor < hi {
        gaps.push([cursor, hi]);
    }
    println!(
        "{}",
        json!({"sampled":true,"annotations":annotations, "outsideDefaultWindowsMs":gaps,"sequential":["review",s["id"],lo.to_string(),hi.to_string()],
        "id":s["id"],"fromMs":lo,"toMs":hi,"candidates":total,
        "moments":rows.into_iter().map(|r|r.3).collect::<Vec<_>>(),"source":if s["changes"].is_array(){"index"}else{"decoded"},
        "coverage":review::coverage(&s),
        "next":best.map(|ms|json!(["around",s["id"],ms.to_string(),lo.to_string(),hi.to_string()]))})
    );
    Ok(())
}

fn with_voice<T>(
    s: &Value,
    dir: &Path,
    from: u64,
    to: u64,
    picture: impl FnOnce() -> Result<T>,
) -> Result<T> {
    if s["microphone"] != true {
        return picture();
    }
    std::thread::scope(|scope| {
        let sound = std::thread::Builder::new().spawn_scoped(scope, || {
            review::write_media(s, "audio", from, to, &dir.join("voice.wav"))
        })?;
        let result = picture();
        sound
            .join()
            .map_err(|_| anyhow::anyhow!("Audio worker stopped"))??;
        result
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

fn context(
    s: &Value,
    at: u64,
    range: &[&str],
    prefix: &str,
    output: Option<&Path>,
) -> Result<Value> {
    let end = duration(s)?;
    let (start, stop) = bounds(range, end)?;
    ensure!(
        policy::in_interval(at, start, stop),
        "Time outside selected interval"
    );
    let (mut lo, mut hi) = policy::neighborhood(at, 1500, end, start, stop);
    let mut held = None;
    if s["eventLog"].is_string() && s["events"]["annotations"].as_u64() != Some(0) {
        actions(s, at, at + 1, |row, _| {
            if note(row) {
                lo = policy::rewind_note(at).max(start);
                let until = row["untilMs"].as_u64().unwrap_or(at).max(at);
                held = Some(held.unwrap_or(0).max(until.min(stop - 1)));
                hi = hi.max(until.saturating_add(1500).min(stop));
            }
        })?;
    }
    let changes = changes(s, lo, hi)?;
    let mut ticks = Vec::new();
    let mut notes = BTreeMap::<u64, u64>::new();
    let mut count = 0;
    let mut automatic = 0;
    actions(s, lo, hi, |row, ms| {
        count += 1;
        let item = if review::is_host(row) {
            json!({"ms":ms,"kind":row["kind"],"host":true})
        } else if note(row) {
            let until = row["untilMs"].as_u64().unwrap_or(ms).max(ms).min(stop);
            notes
                .entry(ms)
                .and_modify(|last| *last = (*last).max(until))
                .or_insert(until);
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
    let links = notes
        .into_iter()
        .map(|(ms, until)| {
            let (a, _) = policy::neighborhood(ms, 60000, end, start, stop);
            let (_, b) = policy::neighborhood(until, 60000, end, start, stop);
            let exact = review::visual(
                s,
                "around",
                json!([ms.to_string(), start.to_string(), stop.to_string()]),
            );
            let context = review::visual(
                s,
                "review",
                json!([a.to_string(), b.to_string(), "--all", "--out", "NEW_DIR"]),
            );
            json!({"ms":ms,"untilMs":until,"exact":exact,"context":context})
        })
        .collect::<Vec<_>>();
    evidence["crop"] = s["reviewCrop"].clone();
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
            with_voice(s, dir, lo, hi, || {
                review::frames(s, &targets, (n > 0).then_some((at, rects.as_slice())))
            })?;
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
            }
            std::fs::write(
                dir.join("evidence.json"),
                serde_json::to_vec_pretty(&evidence)?,
            )?;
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
        .map(|ms| {
            review::visual(
                s,
                "frame",
                json!([ms.to_string(), format!("{prefix}{ms}.png")]),
            )
        })
        .collect::<Vec<_>>();
    evidence["id"] = id.clone();
    evidence["frames"] = json!(frames);
    evidence["audio"] = json!((s["microphone"] == true).then(|| json!([
        "audio",
        id,
        lo.to_string(),
        hi.to_string(),
        format!("{prefix}voice.wav")
    ])));
    evidence["next"] = if links.len() == 1 && links[0]["ms"] != at {
        links[0]["exact"].clone()
    } else if links.len() == 1 {
        links[0]["context"].clone()
    } else if s["reviewCrop"].is_array() {
        review::visual(s, "review", json!([lo.to_string(), hi.to_string()]))
    } else {
        json!(["moments", id, lo.to_string(), hi.to_string()])
    };
    Ok(evidence)
}

pub fn around(root: &Path, id: &str, at: u64, args: &[&str], crop: Option<&str>) -> Result<()> {
    let (range, dest) = match args {
        [bounds @ .., "--out", dir] => (bounds, Some(Path::new(dir))),
        _ => (args, None),
    };
    let mut s = review::read(root, id)?;
    let (start, stop) = bounds(range, duration(&s)?)?;
    ensure!(
        policy::in_interval(at, start, stop),
        "Time outside selected interval"
    );
    review::select(&mut s, at, crop)?;
    println!("{}", context(&s, at, range, "", dest)?);
    Ok(())
}

pub fn requests(root: &Path, id: &str, range: &[&str]) -> Result<()> {
    let s = review::read(root, id)?;
    let (lo, hi) = bounds(range, duration(&s)?)?;
    ensure!(s["eventLog"].is_string(), "No event log for this input");
    let mut log = Requests::default();
    review::visit(&s, lo, hi, |row, ms| {
        log.record(&row, ms);
        Ok(())
    })?;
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

fn anchors(s: &Value, requested: Option<&str>) -> Result<BTreeMap<(String, String), Vec<u64>>> {
    let mut result = BTreeMap::<(String, String), Vec<u64>>::new();
    actions(s, 0, duration(s)?, |row, ms| {
        if review::is_host(row)
            && let Some(kind) = row["kind"].as_str()
            && requested.is_none_or(|name| name == kind)
        {
            result
                .entry((kind.to_owned(), row["data"].to_string()))
                .or_default()
                .push(ms)
        }
    })?;
    Ok(result)
}

fn comparison_page(before: &Value, after: &Value) -> Result<String> {
    let side = |dir: &str, label: &str, evidence: &Value| -> Result<String> {
        let at = evidence["ms"].as_u64().context("Missing comparison time")?;
        let from = evidence["fromMs"]
            .as_u64()
            .context("Missing comparison start")?;
        let to = evidence["toMs"]
            .as_u64()
            .context("Missing comparison end")?;
        let picture = |name: &str, caption: &str, alt: &str| {
            format!(
                r#"<figure><a href="{dir}/{name}"><img src="{dir}/{name}" alt="{alt}"></a><figcaption>{caption}</figcaption></figure>"#
            )
        };
        let frame_picture = |ms: u64, caption: &str| {
            picture(
                &format!("{ms}.png"),
                caption,
                &format!("{label} at {ms} ms"),
            )
        };
        let mut frame_times = Vec::new();
        for frame in evidence["frames"]
            .as_array()
            .context("Missing comparison frames")?
        {
            let ms: u64 = frame
                .as_str()
                .and_then(|s| s.strip_suffix(".png"))
                .context("Invalid comparison frame name")?
                .parse()?;
            frame_times.push(ms);
        }
        let outcome = frame_times.iter().copied().filter(|&ms| ms > at).max();
        let outcome_html = outcome
            .map(|ms| frame_picture(ms, &format!("After action: {ms} ms")))
            .unwrap_or_default();
        let mut context = String::new();
        let mut nearby_count = 0usize;
        for ms in frame_times {
            if ms != at && Some(ms) != outcome {
                nearby_count += 1;
                context.push_str(&frame_picture(ms, &format!("{ms} ms")));
            }
        }
        let mut regions = String::new();
        let mut region_count = 0usize;
        if let Some(items) = evidence["regions"].as_array() {
            for region in items {
                let index: usize = region
                    .as_str()
                    .and_then(|s| s.strip_prefix("region-")?.strip_suffix(".png"))
                    .context("Invalid comparison region name")?
                    .parse()?;
                region_count += 1;
                regions.push_str(&picture(
                    &format!("region-{index}.png"),
                    &format!("Region {index}"),
                    &format!("{label} marked region {index}"),
                ));
            }
        }
        let marked = if region_count > 0 {
            format!(
                r#"<details><summary>Marked regions ({region_count})</summary>{regions}</details>"#
            )
        } else {
            String::new()
        };
        let nearby = if nearby_count > 0 {
            format!(
                r#"<details><summary>Other sampled frames ({nearby_count})</summary>{context}</details>"#
            )
        } else {
            String::new()
        };
        let audio = if evidence["audio"].is_string() {
            format!(
                r#"<p>Excerpt window: {from}–{to} ms</p><audio controls preload="metadata" src="{dir}/voice.wav"></audio>"#
            )
        } else {
            format!("<p>Excerpt window: {from}–{to} ms. No audio excerpt available.</p>")
        };
        Ok(format!(
            r#"<section><h2>{label}</h2>{}{outcome_html}{audio}<p><a href="{dir}/evidence.json">Notes, events and coverage</a></p>{marked}{nearby}</section>"#,
            frame_picture(at, &format!("Selected time: {at} ms")),
        ))
    };
    let before = side("before", "Before", before)?;
    let after = side("after", "After", after)?;
    Ok(format!(
        r#"<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src 'self'; media-src 'self'; style-src 'unsafe-inline'">
<title>Compare recordings</title>
<style>
body {{ color-scheme: light dark; font: 1rem system-ui; max-width: 80rem; margin: auto; padding: 1rem; }}
main {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 22rem), 1fr)); gap: 1rem; }}
figure {{ margin: 0 0 1rem; }}
img {{ width: 100%; height: auto; border: 1px solid #8884; box-sizing: border-box; }}
audio {{ max-width: 100%; }}
details {{ margin-top: 0.75rem; }}
</style>
<h1>Compare recordings</h1>
<p>Check the same action and the frame after it in both recordings. These are sampled frames, not a verdict.</p>
<main>{before}{after}</main>
</html>
"#
    ))
}

pub fn compare(root: &Path, a: &str, b: &str, args: &[&str]) -> Result<()> {
    let (args, output) = match args {
        [rest @ .., "--out", dir] => (rest, Some(Path::new(dir))),
        _ => (args, None),
    };
    ensure!(
        matches!(args, [] | [_, _]),
        "Expected --event KIND or TIME_BEFORE TIME_AFTER"
    );
    let before = review::read(root, a)?;
    let after = review::read(root, b)?;
    let (first, second, alignment) = if let [x, y] = args
        && *x != "--event"
    {
        (
            review::time(x)?,
            review::time(y)?,
            "explicit times".to_string(),
        )
    } else {
        let requested = args.get(1).copied();
        let other = anchors(&after, requested)?;
        let original = anchors(&before, requested)?;
        let candidates = |map: &BTreeMap<_, Vec<u64>>| {
            let mut times = map.values().flatten().copied().collect::<Vec<_>>();
            times.sort_unstable();
            times.truncate(8);
            times
        };
        let matches = original
            .iter()
            .filter_map(|(kind, times)| {
                let ([x], [y]) = (times.as_slice(), other.get(kind)?.as_slice()) else {
                    return None;
                };
                Some((*x, *y, &kind.0))
            })
            .take(2)
            .collect::<Vec<_>>();
        ensure!(
            matches.len() == 1,
            "Need one shared unique event and payload. First candidate times (ms) before {:?}, after {:?}. Inspect and pass TIME_BEFORE TIME_AFTER or narrow with --event KIND",
            candidates(&original),
            candidates(&other)
        );
        let (x, y, kind) = matches[0];
        (x, y, kind.clone())
    };
    if let Some(dest) = output {
        let report = json!({"alignment":alignment,"beforeMs":first,"afterMs":second,
            "before":"before/evidence.json","after":"after/evidence.json"});
        review::stage(dest, |tmp| {
            let before = context(
                &before,
                first,
                &[],
                policy::BEFORE,
                Some(&tmp.join("before")),
            )?;
            let after = context(&after, second, &[], policy::AFTER, Some(&tmp.join("after")))?;
            fs::write(
                tmp.join("comparison.html"),
                comparison_page(&before, &after)?,
            )?;
            fs::write(
                tmp.join("comparison.json"),
                serde_json::to_vec_pretty(&report)?,
            )?;
            Ok(tmp.to_owned())
        })?;
        println!(
            "{}",
            json!({"alignment":alignment,"beforeMs":first,"afterMs":second,"manifest":dest.join("comparison.json"),"page":dest.join("comparison.html")})
        );
    } else {
        println!(
            "{}",
            json!({"alignment":alignment,"before":context(&before,first,&[],policy::BEFORE,None)?,"after":context(&after,second,&[],policy::AFTER,None)?})
        );
    }
    Ok(())
}

fn source(s: &Value) -> Result<Value> {
    let video = Path::new(s["video"].as_str().context("Missing video")?);
    let m = video.symlink_metadata()?;
    ensure!(m.is_file(), "Expected a regular movie");
    let stamp = [
        m.dev(),
        m.ino(),
        m.len(),
        m.ctime() as u64,
        m.ctime_nsec() as u64,
        m.mtime() as u64,
        m.mtime_nsec() as u64,
    ];
    let key = Sha256::digest(stamp.map(u64::to_be_bytes).as_flattened());
    let mut result = json!({"revision":format!("{key:x}"),"crop":s["reviewCrop"]});
    if s["id"].as_str().is_some_and(crate::archive::valid_id) {
        result["id"] = s["id"].clone();
    }
    Ok(result)
}

fn bind(dir: &Path, source: &Value) -> Result<()> {
    fs::create_dir_all(dir)?;
    let path = dir.join("source.json");
    if !path.try_exists()? {
        ensure!(
            fs::read_dir(dir)?.next().is_none(),
            "Choose an empty review directory"
        );
        review::stage(&path, |tmp| {
            let file = tmp.join("source.json");
            fs::write(&file, serde_json::to_vec_pretty(source)?)?;
            Ok(file)
        })?;
    }
    ensure!(
        path.symlink_metadata()?.is_file()
            && serde_json::from_slice::<Value>(&fs::read(path)?)? == *source,
        "This folder belongs to another recording or revision. Check source.json and use the original input or a new directory"
    );
    Ok(())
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

fn mark_padding(page: &mut Value, padded: Value) {
    if padded
        .as_array()
        .is_some_and(|ranges| ranges.len() == 1 && ranges[0] == page["contextMs"])
    {
        page["audio"] = Value::Null;
    }
    page["paddedMs"] = padded;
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
    mark_padding(page, saved["paddedMs"].clone());
    page["sha256"] = seal(dest, page)?;
    ensure!(saved == *page, "Page damaged or inputs changed");
    Ok(())
}

fn guide(page: &mut Value, compact: bool, batch: bool) {
    let windows = page["windows"].as_array().unwrap();
    let mut listen = Vec::<[u64; 2]>::new();
    for window in windows {
        if window["audioWithoutIndexedChange"] == true {
            let start = window["fromMs"].as_u64().unwrap();
            let end = window["toMs"].as_u64().unwrap();
            match listen.last_mut() {
                Some(prev) if prev[1] == start => prev[1] = end,
                _ => listen.push([start, end]),
            }
        }
    }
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
    if !listen.is_empty() {
        page["audioWithoutIndexedChangeMs"] = json!(listen);
    }
    if host && !batch {
        page["requests"] = json!([
            "events",
            page["id"],
            page["rangeMs"][0].to_string(),
            page["rangeMs"][1].to_string(),
            "--requests"
        ]);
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
                review::add_event(bins, &row, ms);
                if all && note(&row) && policy::in_interval(ms, cursor, next) {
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

pub fn page(root: &Path, id: &str, args: &[&str], crop: Option<&str>) -> Result<()> {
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
    let mut s = review::read(root, id)?;
    let end = duration(&s)?;
    let (lo, hi) = bounds(range, end)?;
    let mut cursor = at.unwrap_or(lo);
    ensure!(
        policy::in_interval(cursor, lo, hi),
        "Page outside selected interval"
    );
    review::select(&mut s, cursor, crop)?;
    let mut plan = Plan::read(&s, cursor, lo, hi, all)?;
    let mut renderer = review::Renderer::default();
    let pinned = source(&s)?;
    if let Some(dir) = output {
        bind(dir, &pinned)?;
    }
    loop {
        let (from, next, to) = policy::page(cursor, lo, hi);
        let mut command = vec![
            json!(lo.to_string()),
            json!(hi.to_string()),
            json!("--at"),
            json!(next.to_string()),
        ];
        if all {
            command.push(json!("--all"));
        }
        let mut page = json!({"crop":s["reviewCrop"],"coverage":review::coverage(&s),"rangeMs":[lo,hi],"pageMs":[cursor,next],"contextMs":[from,to],"remainingMs":hi-next,"nextAtMs":(next<hi).then_some(next)});
        if let Some(gaps) = s["gapsMs"].as_array() {
            let missing: Vec<_> = gaps
                .iter()
                .filter_map(|gap| {
                    let a = gap[0].as_u64()?.max(from);
                    let b = gap[1].as_u64()?.min(to);
                    (a < b).then_some([a, b])
                })
                .collect();
            page["captureGapsMs"] = json!(missing);
        } else if s["notes"]
            .as_array()
            .is_some_and(|notes| notes.contains(&json!("micGap")))
        {
            page["recordingGapLocationUnknown"] = true.into();
        }
        let bins = match plan.bins.remove(&cursor) {
            Some(bins) => bins,
            None => review::windows(&s, from, to)?,
        };
        if let Some(dir) = output {
            page["source"] = pinned.clone();
            page["format"] = "review-16k-4".into();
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
                ensure!(source(&s)? == page["source"], "Movie changed during review");
            } else {
                review::stage(&dest, |tmp| {
                    let mut bins = bins;
                    let voice = page["audio"].as_str().map(|name| tmp.join(name));
                    let padded = renderer.render(
                        &s,
                        &mut bins,
                        Some(&tmp.join("sheet.png")),
                        voice.as_deref(),
                    )?;
                    mark_padding(&mut page, padded);
                    if let Some(file) = voice
                        && page["audio"].is_null()
                    {
                        fs::remove_file(file)?;
                    }
                    page["windows"] = bins.into();
                    ensure!(
                        source(&s)? == page["source"],
                        "Movie changed during extraction"
                    );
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
                command.push(json!("--flac"));
            }
            command.extend([json!("--out"), json!(dir)]);
        } else {
            page["windows"] = bins.into();
            page["export"] = review::visual(
                &s,
                "review",
                json!([
                    lo.to_string(),
                    hi.to_string(),
                    "--at",
                    cursor.to_string(),
                    "--out",
                    "NEW_DIR"
                ]),
            );
        }
        if s["eventLog"].is_string() {
            page["events"] = json!(["events", s["id"], from.to_string(), to.to_string()]);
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
                .map(|ms| review::visual(
                    &s,
                    "around",
                    json!([ms.to_string(), lo.to_string(), hi.to_string()])
                ))
                .collect::<Vec<_>>()
        );
        page["id"] = s["id"].clone();
        page["next"] =
            json!((next < hi).then(|| review::visual(&s, "review", Value::Array(command))));
        guide(&mut page, all && output.is_some(), all);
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
