use crate::{policy, review};
use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use std::{collections::BTreeMap, path::Path};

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

pub fn timeline(root: &Path, id: &str) -> Result<()> {
    let mut summary = review::read(root, id)?;
    let end = duration(&summary)?;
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
        ticks.push(json!({"ms":ms,"kind":kind}));
    })?;
    summary["ticks"] = json!(ticks);
    println!("{summary}");
    Ok(())
}

pub fn moments(root: &Path, id: &str, args: &[&str]) -> Result<()> {
    let s = review::read(root, id)?;
    let end = duration(&s)?;
    let (lo, hi) = if let [a, b] = args {
        (review::time(a)?, review::time(b)?)
    } else {
        (0, end)
    };
    ensure!(policy::valid_window(lo, hi, end), "Invalid interval");
    let mut cues = Vec::new();
    for [ms, score] in changes(&s, lo, hi)? {
        cues.push((ms, "visual", score.min(2000)));
    }
    let mut click = None;
    actions(&s, lo, hi, |row, ms| {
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
            .find(|cue| cue.1 == strongest && cue.2 * 5 >= peak * 4)
            .unwrap()
            .0;
        let rank: u64 = reasons.values().sum();
        rows.push((
            rank,
            ms,
            json!({"ms":ms,"signals":reasons.keys().collect::<Vec<_>>(),"samples":burst.len()}),
        ));
    }
    let total = rows.len();
    rows.sort_by_key(|r| std::cmp::Reverse(r.0));
    rows.truncate(24);
    rows.sort_by_key(|r| r.1);
    println!(
        "{}",
        json!({"id":s["id"],"fromMs":lo,"toMs":hi,"candidates":total,
        "moments":rows.into_iter().map(|r|r.2).collect::<Vec<_>>(),"source":if s["changes"].is_array(){"index"}else{"decoded"},
        "next":["around",s["id"],"TIME"]})
    );
    Ok(())
}

fn context(s: &Value, at: u64, output: Option<&Path>) -> Result<Value> {
    let end = duration(s)?;
    ensure!(at < end, "Time outside recording");
    let (lo, hi) = policy::neighborhood(at, 1500, end);
    let changes = changes(s, lo, hi)?;
    let mut ticks = Vec::new();
    let mut count = 0;
    actions(s, lo, hi, |row, ms| {
        count += 1;
        if ticks.len() < 32 {
            let mut item = json!({"ms":ms,"kind":row["kind"]});
            if review::is_host(row) {
                item["host"] = true.into();
            }
            for key in ["action", "x", "y"] {
                if let Some(field) = row.get(key) {
                    item[key] = field.clone()
                }
            }
            ticks.push(item)
        }
    })?;
    let result = changes
        .iter()
        .find(|c| c[0] > at && c[0] <= at + 600)
        .map_or(at, |v| v[0]);
    let mut times = vec![
        at.saturating_sub(250),
        at,
        result,
        (result + 300).min(hi - 1),
    ];
    times.dedup();
    let mut evidence = json!({"ms":at,"fromMs":lo,"toMs":hi,"actions":ticks,"actionCount":count,
        "eventLogAvailable":s["eventLog"].is_string(),"changes":changes});
    if let Some(dest) = output {
        review::stage(dest, |dir| {
            let mut names = Vec::new();
            for ms in &times {
                let file = format!("{ms}.png");
                review::frame(s, *ms, &dir.join(&file))?;
                names.push(file);
            }
            evidence["frames"] = json!(names);
            if s["microphone"] == true {
                review::write_media(s, "audio", lo, hi, &dir.join("voice.wav"))?;
                evidence["audio"] = json!("voice.wav");
            }
            std::fs::write(
                dir.join("evidence.json"),
                serde_json::to_vec_pretty(&evidence)?,
            )?;
            Ok(dir.to_owned())
        })?;
        evidence["output"] = json!(dest);
        return Ok(evidence);
    }
    let id = &s["id"];
    let frames = times
        .iter()
        .map(|ms| json!(["frame", id, ms.to_string(), format!("{ms}.png")]))
        .collect::<Vec<_>>();
    evidence["id"] = id.clone();
    evidence["frames"] = json!(frames);
    evidence["audio"] = json!((s["microphone"] == true).then(|| json!([
        "audio",
        id,
        lo.to_string(),
        hi.to_string(),
        "voice.wav"
    ])));
    evidence["next"] = json!(["moments", id, lo.to_string(), hi.to_string()]);
    Ok(evidence)
}

pub fn around(root: &Path, id: &str, at: u64, dest: Option<&Path>) -> Result<()> {
    println!("{}", context(&review::read(root, id)?, at, dest)?);
    Ok(())
}

fn anchors(s: &Value) -> Result<BTreeMap<String, Vec<u64>>> {
    let mut result = BTreeMap::<String, Vec<u64>>::new();
    actions(s, 0, duration(s)?, |row, ms| {
        if review::is_host(row)
            && let Some(kind) = row["kind"].as_str()
        {
            result.entry(kind.to_owned()).or_default().push(ms)
        }
    })?;
    Ok(result)
}

pub fn compare(root: &Path, a: &str, b: &str, args: &[&str]) -> Result<()> {
    let before = review::read(root, a)?;
    let after = review::read(root, b)?;
    let (first, second, alignment) = if let [x, y] = args {
        (
            review::time(x)?,
            review::time(y)?,
            "explicit times".to_string(),
        )
    } else {
        let other = anchors(&after)?;
        let matches = anchors(&before)?
            .into_iter()
            .filter_map(|(kind, times)| {
                let ([x], [y]) = (times.as_slice(), other.get(&kind)?.as_slice()) else {
                    return None;
                };
                Some((*x, *y, kind))
            })
            .collect::<Vec<_>>();
        ensure!(
            matches.len() == 1,
            "Need one unambiguous shared host event. Pass TIME_BEFORE TIME_AFTER"
        );
        matches.into_iter().next().unwrap()
    };
    println!(
        "{}",
        json!({"alignment":alignment,"before":context(&before,first,None)?,"after":context(&after,second,None)?})
    );
    Ok(())
}
