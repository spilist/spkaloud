use crate::{archive, policy};
use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use std::{
    fs::{self, File},
    io::{BufRead, BufReader, BufWriter, Read, Seek, SeekFrom, Write},
    path::Path,
    process::{Child, Stdio},
    sync::atomic::{AtomicUsize, Ordering},
};

pub const SIGNAL_DB: i64 = -50;

#[derive(Default)]
pub struct Counts {
    pub pointer: u64,
    clicks: u64,
    drags: u64,
    commands: u64,
    host: u64,
    annotations: u64,
}

pub fn is_host(event: &Value) -> bool {
    event.get("data").is_some()
}

pub fn is_note(row: &Value) -> bool {
    policy::explicit_note(is_host(row), row["kind"] == "annotation")
}

impl Counts {
    pub fn record(&mut self, event: &Value) {
        if is_host(event) {
            self.host += 1;
        } else if event["kind"] == "annotation" {
            self.annotations += 1;
        } else if event.get("x").is_none() {
            self.commands += 1;
        } else {
            self.pointer += 1;
            match event["kind"].as_str() {
                Some("click" | "doubleClick" | "rightClick") => self.clicks += 1,
                Some("drag") => self.drags += 1,
                _ => (),
            }
        }
    }

    pub fn summary(&self) -> Value {
        json!({"count":self.pointer+self.commands+self.host+self.annotations,"annotations":self.annotations,"pointer":self.pointer,"clicks":self.clicks,
            "dragSamples":self.drags,"commandsOrTyping":self.commands,"host":self.host})
    }
}

pub fn interactions_measured(s: &Value) -> bool {
    s["eventLog"].is_string()
        && matches!(s["input"].as_str(), Some("pointer" | "commands"))
        && s["inputUnavailable"] != true
}

pub fn coverage(s: &Value) -> Value {
    let available = s["eventLog"].is_string();
    let input = if s["inputUnavailable"] == true {
        "unavailable"
    } else if s["input"] == "off" {
        "off"
    } else if !available {
        "unknown"
    } else {
        s["input"].as_str().unwrap_or("unknown")
    };
    json!({"log": if available { "present" } else if s["external"]==true { "absent" } else { "damaged" },
        "interactions":input, "audio":s["microphone"]})
}

pub fn check_revision(s: &Value, operation: &str) -> Result<()> {
    let movie = Path::new(s["video"].as_str().context("Missing movie")?);
    let manifest = (s["external"] != true).then(|| movie.with_file_name("manifest.json"));
    let events = s["eventLog"].as_str().map(Path::new);
    let current = archive::revision(
        std::iter::once(movie)
            .chain(manifest.as_deref())
            .chain(events),
    )?;
    ensure!(
        s["inputRevision"] == current,
        "Recording changed while {operation}. Reopen it before saving."
    );
    Ok(())
}

pub fn inspect(root: &Path, id: &str) -> Result<Value> {
    let mut result = read(root, id)?;
    if let Some(time) = archive::strongest_change(&result) {
        result["strongestChangeMs"] = time.into();
    }
    for field in ["levels", "changes", "eventBlocks"] {
        result.as_object_mut().unwrap().remove(field);
    }
    result["coverage"] = coverage(&result);
    result["next"] = command(&result, "moments", []);
    result["sequential"] = command(&result, "review", []);
    let input = result["id"]
        .as_str()
        .context("Missing recording identity")?;
    let path = if archive::valid_id(input) {
        root.join(input).canonicalize()?
    } else {
        Path::new(input).to_owned()
    };
    result["reviewCommand"] = json!([crate::runtime::executable()?, "review", path, "--all"]);
    Ok(result)
}

pub fn analyze(operation: &str, video: &str, args: &[String]) -> Result<Value> {
    let result = crate::native()?
        .args([operation, video])
        .args(args)
        .stderr(std::process::Stdio::inherit())
        .output()?;
    ensure!(result.status.success(), "Cannot {operation} this movie");
    Ok(serde_json::from_slice(&result.stdout)?)
}

fn read(root: &Path, id: &str) -> Result<Value> {
    let summary = load(root, id)?;
    check_revision(&summary, "opening")?;
    Ok(summary)
}

fn load(root: &Path, id: &str) -> Result<Value> {
    let file = Path::new(id);
    if id == "latest" || archive::valid_id(id) {
        return recording(archive::open(root, id)?);
    }
    let path = file
        .canonicalize()
        .context("Recording or movie not found")?;
    if path.is_dir() {
        let mut summary = if path.join("manifest.json").try_exists()?
            || path
                .file_name()
                .and_then(|v| v.to_str())
                .is_some_and(archive::valid_id)
                && root.canonicalize().is_ok_and(|r| path.parent() == Some(&r))
        {
            recording(archive::manifest(path.clone())?)?
        } else {
            let events = path.join("events.jsonl");
            movie(
                &path.join("recording.mp4"),
                events.try_exists()?.then_some(events.as_path()),
            )?
        };
        summary["id"] = json!(path);
        return Ok(summary);
    }
    ensure!(
        path.extension()
            .and_then(|s| s.to_str())
            .is_some_and(|ext| ext.eq_ignore_ascii_case("mp4") || ext.eq_ignore_ascii_case("mov")),
        "Choose an MP4, MOV or recording folder"
    );
    movie(&path, None)
}

pub fn external_media(path: &Path) -> Result<Value> {
    let path = path
        .canonicalize()
        .context("Recording or media file not found")?;
    ensure!(path.is_file(), "Choose a media file");
    let name = path.to_str().context("Invalid file name")?;
    let mut summary = analyze("probe", name, &[])?;
    ensure!(
        summary["microphone"] == true,
        "Media has no audio track to transcribe"
    );
    summary["inputRevision"] = archive::revision(std::iter::once(path.as_path()))?.into();
    summary["id"] = json!(name);
    summary["video"] = json!(name);
    summary["external"] = json!(true);
    summary["notes"] = json!(["externalMedia"]);
    Ok(summary)
}

fn movie(file: &Path, events: Option<&Path>) -> Result<Value> {
    let revision = archive::revision(std::iter::once(file).chain(events))?;
    let name = file.to_str().context("Invalid file name")?;
    let mut summary = analyze("probe", name, &[])?;
    summary["inputRevision"] = revision.into();
    if let Some(log) = events {
        summary["eventLog"] = json!(log);
    }
    summary["id"] = json!(name);
    summary["video"] = json!(name);
    summary["external"] = json!(true);
    summary["notes"] = json!(["externalMovie"]);
    Ok(summary)
}

fn recording(input: archive::Recording) -> Result<Value> {
    let archive::Recording {
        dir,
        mut summary,
        has_events,
    } = input;
    let dir = dir.canonicalize()?;
    let fields = summary.as_object_mut().context("Invalid manifest")?;
    fields.remove("external");
    let mut sound = fields.remove("audio").unwrap_or_default();
    summary["reviewCrop"] = Value::Null;
    summary["eventLog"] = Value::Null;
    let mut notes = Vec::new();
    if summary["droppedVideo"].as_u64().unwrap_or(0) > 0 {
        notes.push("droppedVideo");
    }
    if summary["microphone"] == true {
        summary["gapsMs"] = sound["gapsMs"].take();
        if sound["gapMs"].as_u64().unwrap_or(0) >= 500 {
            notes.push("micGap");
        }
        if sound["hotMs"].as_u64().unwrap_or(0) >= 1000 {
            notes.push("highMic");
        }
        if let Some(levels) = sound["seconds"].as_array() {
            let quiet = levels
                .split(|v| v.as_i64().is_none_or(|db| db >= SIGNAL_DB))
                .map(<[_]>::len)
                .max()
                .unwrap_or(0);
            if quiet >= 30
                && summary["peakDbFS"]
                    .as_i64()
                    .is_some_and(|db| db >= SIGNAL_DB)
            {
                notes.push("quietStretch");
            }
            summary["levels"] = sound["seconds"].take();
            summary["longestQuietSeconds"] = json!(quiet);
            summary["micGapMs"] = sound["gapMs"].clone();
            summary["highMicMs"] = sound["hotMs"].clone();
        }
        match summary["peakDbFS"].as_i64() {
            Some(db) if db < SIGNAL_DB => notes.push("quietMic"),
            None => notes.push("unmeasuredMic"),
            _ => (),
        }
    }
    if summary["inputUnavailable"] == true {
        notes.push("inputUnavailable");
    }
    if has_events {
        summary["eventLog"] = json!(dir.join("events.jsonl"));
        if interactions_measured(&summary) && summary["events"]["pointer"] == 0 {
            notes.push("noPointerEvents");
        }
    } else {
        notes.push("checkEventLog");
    }
    summary["video"] = json!(dir.join("recording.mp4"));
    summary["notes"] = json!(notes);
    Ok(summary)
}

pub fn time(text: &str) -> Result<u64> {
    let Some((minutes, rest)) = text.split_once(':') else {
        return Ok(text.parse()?);
    };
    let (seconds, fraction) = rest.split_once('.').unwrap_or((rest, ""));
    ensure!(
        fraction.len() <= 3 && fraction.bytes().all(|x| x.is_ascii_digit()),
        "Use M:SS.mmm"
    );
    let seconds = seconds.parse::<u64>()?;
    ensure!(seconds < 60, "Seconds must be below 60");
    let ms = format!("{fraction:0<3}").parse::<u64>()?;
    minutes
        .parse::<u64>()?
        .checked_mul(60000)
        .and_then(|t| t.checked_add(seconds * 1000 + ms))
        .context("Time overflow")
}

pub fn project_note(row: &mut Value, origin: u64, stop: u64) {
    if !is_note(row) {
        return;
    }
    for key in ["markedMs", "untilMs"] {
        if let Some(ms) = row[key].as_u64() {
            if ms > stop {
                row["truncated"] = true.into();
            }
            row[key] = policy::project_time(ms, origin, stop).into();
        }
    }
}

pub fn events(summary: &Value, from: u64, to: u64) -> Result<()> {
    let mut out = BufWriter::new(std::io::stdout().lock());
    visit(summary, from, to, |mut row, _| {
        project_note(&mut row, 0, to);
        Ok(writeln!(out, "{row}")?)
    })?;
    out.flush()?;
    check_revision(summary, "reading events")
}

pub fn index_event(blocks: &mut Vec<[u64; 4]>, offset: u64, ms: u64, row: &Value) {
    let end = if is_note(row) {
        row["untilMs"].as_u64().unwrap_or(0)
    } else {
        0
    };
    match blocks.last_mut() {
        Some([begin, low, high, last_end]) if offset - *begin < 65536 => {
            *low = (*low).min(ms);
            *high = (*high).max(ms);
            *last_end = (*last_end).max(end);
        }
        _ => blocks.push([offset, ms, ms, end]),
    }
}

pub fn visit(
    summary: &Value,
    from: u64,
    to: u64,
    accept: impl FnMut(Value, u64) -> Result<()>,
) -> Result<()> {
    scan(summary, from, to, false, accept)
}

pub fn active_notes(
    summary: &Value,
    start: u64,
    at: u64,
    mut accept: impl FnMut(u64, u64),
) -> Result<()> {
    if !summary["eventLog"].is_string() || summary["events"]["annotations"].as_u64() == Some(0) {
        return Ok(());
    }
    scan(summary, start, at + 1, true, |row, ms| {
        if is_note(&row) {
            let until = row["untilMs"].as_u64().unwrap_or(ms).max(ms);
            if policy::note_visible(ms, until, at) {
                accept(ms, until);
            }
        }
        Ok(())
    })
}

fn matches_block(block: &Value, from: u64, to: u64, notes: bool) -> bool {
    let first = if notes {
        policy::note_scan(from, block[3].as_u64().unwrap_or(u64::MAX), to - 1)
    } else {
        from
    };
    block[1].as_u64().unwrap_or(0) < to && block[2].as_u64().unwrap_or(u64::MAX) >= first
}

fn scan(
    summary: &Value,
    from: u64,
    to: u64,
    notes: bool,
    mut accept: impl FnMut(Value, u64) -> Result<()>,
) -> Result<()> {
    ensure!(from < to, "Expected START < END");
    let path = summary["eventLog"]
        .as_str()
        .context("Event log missing or changed")?;
    let file = File::open(path)?;
    let len = file.metadata()?.len();
    let mut input = BufReader::new(file);
    let mut offset = 0;
    let mut line = String::new();
    let mut read = |first: u64, last: u64| -> Result<()> {
        if offset != first {
            input.seek(SeekFrom::Start(first))?;
        }
        let mut chunk = (&mut input).take(last - first);
        loop {
            line.clear();
            if chunk.read_line(&mut line)? == 0 {
                break;
            }
            let row: Value = serde_json::from_str(&line)?;
            let ms = row["ms"].as_u64().context("Invalid event time")?;
            if policy::in_interval(ms, from, to) {
                accept(row, ms)?;
            }
        }
        offset = last;
        Ok(())
    };
    let Some(blocks) = summary["eventBlocks"].as_array().filter(|b| b.len() > 1) else {
        return read(0, len);
    };
    let offset_of = |block: &Value| block[0].as_u64().context("Missing event offset");
    for (i, block) in blocks.iter().enumerate() {
        if matches_block(block, from, to, notes) {
            let first = offset_of(block)?;
            let last = blocks.get(i + 1).map(offset_of).transpose()?.unwrap_or(len);
            ensure!(first < last && last <= len, "Invalid event index");
            read(first, last)?;
        }
    }
    Ok(())
}

pub fn select(s: &mut Value, at: u64, choice: Option<&str>) -> Result<()> {
    let Some(choice) = choice else { return Ok(()) };
    ensure!(
        at < s["durationMs"].as_u64().context("Missing duration")?,
        "Outside recording"
    );
    let rect: [u64; 4] = if choice == "pick" {
        serde_json::from_value(analyze(
            "select",
            s["video"].as_str().context("Missing movie")?,
            &[at.to_string()],
        )?)?
    } else {
        serde_json::from_str(&format!("[{choice}]"))
            .context("Expected --crop X,Y,W,H in units of 10000")?
    };
    let [x, y, w, h] = rect;
    ensure!(
        policy::valid_window(x, x.saturating_add(w), 10000)
            && policy::valid_window(y, y.saturating_add(h), 10000),
        "Crop outside image"
    );
    s["reviewCrop"] = json!(rect);
    Ok(())
}

pub fn after_destination(kind: &str) -> bool {
    matches!(kind, "frame" | "audio" | "clip" | "video" | "silent")
}

pub fn command(s: &Value, kind: &str, tail: impl IntoIterator<Item = String>) -> Value {
    let mut args = vec![json!(kind), s["id"].clone()];
    if matches!(kind, "around" | "frame" | "review")
        && let Some(rect) = s["reviewCrop"].as_array()
    {
        args.extend([
            json!("--crop"),
            json!(
                rect.iter()
                    .map(Value::to_string)
                    .collect::<Vec<_>>()
                    .join(",")
            ),
        ]);
    }
    let guard = [json!("--if-revision"), s["inputRevision"].clone()];
    let tail = tail.into_iter().map(Value::String);
    if after_destination(kind) {
        args.extend(tail);
        args.extend(guard);
    } else {
        args.extend(guard);
        args.extend(tail);
    }
    Value::Array(args)
}

pub fn image(summary: &Value, dest: &str, render: impl FnOnce(&Path) -> Result<()>) -> Result<()> {
    stage(Path::new(dest), |dir| {
        let file = dir.join("image.png");
        render(&file)?;
        File::open(&file)?.sync_all()?;
        check_revision(summary, "saving an image")?;
        Ok(file)
    })
}

pub fn overview(mut summary: Value, sheet: Option<&str>, crop: Option<&str>) -> Result<()> {
    select(&mut summary, 0, crop)?;
    let duration = summary["durationMs"].as_u64().context("Duration missing")?;
    let mut bins = windows(&summary, 0, duration)?;
    if summary["eventLog"].is_string() {
        visit(&summary, 0, duration, |row, ms| {
            add_event(&mut bins, [0, duration], &row, ms);
            Ok(())
        })?;
    }
    let samples = sheet_samples(&bins);
    let mut renderer = Renderer::default();
    if let Some(dest) = sheet {
        image(&summary, dest, |file| {
            renderer.render(&summary, &mut bins, &samples, Some(file), None)?;
            Ok(())
        })?;
    } else {
        renderer.render(&summary, &mut bins, &samples, None, None)?;
        check_revision(&summary, "sampling")?;
    }
    println!(
        "{}",
        json!({"id":summary["id"],"crop":summary["reviewCrop"],"coverage":coverage(&summary),"durationMs":duration,"notes":summary["notes"],"windows":bins,"sheet":sheet})
    );
    Ok(())
}

fn window_width(from: u64, to: u64) -> u64 {
    (to - from).div_ceil(12).max(1000)
}

fn peak_time(changes: &[Value], start: u64, end: u64) -> Option<u64> {
    let first = changes.partition_point(|p| p[0].as_u64().unwrap_or(0) < start);
    let mut candidates = changes[first..]
        .iter()
        .map_while(|p| Some((p[0].as_u64()?, p[1].as_u64()?)))
        .take_while(|&(ms, _)| ms < end);
    let peak = candidates.clone().map(|(_, score)| score).max()?;
    candidates
        .find(|&(_, score)| policy::near_peak(score, peak))
        .map(|(ms, _)| ms)
}

pub fn meter_bins(
    summary: &Value,
    step: u64,
    from: u64,
    to: u64,
) -> impl Iterator<Item = (u64, u64, Option<i64>)> {
    let duration = summary["durationMs"].as_u64().unwrap_or(0);
    let samples = summary["levels"].as_array().map_or(&[][..], Vec::as_slice);
    samples
        .iter()
        .enumerate()
        .skip(from.div_ceil(step) as usize)
        .map_while(move |(i, sample)| {
            let start = i as u64 * step;
            let end = start.saturating_add(step).min(duration);
            policy::valid_window(start, end, to).then(|| (start, end, sample.as_i64()))
        })
}

pub fn windows(summary: &Value, from: u64, to: u64) -> Result<Vec<Value>> {
    let width = window_width(from, to);
    let log = summary["eventLog"].is_string();
    let initial = interactions_measured(summary).then_some(0);
    let bins: Vec<_> = (from..to)
        .step_by(width.try_into()?)
        .map(|start| {
            let end = start.saturating_add(width).min(to);
            let mut row =
                json!({"fromMs":start,"toMs":end,"actions":initial,"hostEvents":log.then_some(0),"annotationMs":[],"dragSamples":initial,"peakDbFS":null});
            let readings = meter_bins(summary, 1000, start, to)
                .take_while(|&(ms, _, _)| ms < end)
                .filter_map(|(_, _, db)| db);
            let (peak, signals) = readings.fold((None, 0), |(peak, count), db| {
                (peak.max(Some(db)), count + u64::from(db >= SIGNAL_DB))
            });
            if let Some(peak) = peak {
                row["peakDbFS"] = json!(peak);
                row["signalSeconds"] = json!(signals);
            }
            if let Some(changes) = summary["changes"].as_array() {
                let best = peak_time(changes, start, end);
                if best.is_none() && row["signalSeconds"].as_u64().is_some_and(|n| n > 0) {
                    row["audioWithoutIndexedChange"] = true.into();
                }
                row["sampleMs"] = best.map_or(start + (end-start)/2, |ms| (ms+1).min(end-1)).into();
            }
            row
        })
        .collect();
    Ok(bins)
}

pub fn window_index([from, to]: [u64; 2], ms: u64) -> usize {
    policy::slot_index(from, window_width(from, to), ms) as usize
}

pub fn add_event(bins: &mut [Value], bounds: [u64; 2], row: &Value, ms: u64) {
    let key = match row["kind"].as_str() {
        _ if is_host(row) => "hostEvents",
        Some("annotation") => "annotationMs",
        Some("move" | "release") => return,
        Some("drag") => "dragSamples",
        _ => "actions",
    };
    let index = window_index(bounds, ms);
    let bin = &mut bins[index];
    if is_note(row) {
        bin["sampleMs"] = ms.into();
        bin[key].as_array_mut().unwrap().push(ms.into());
    } else {
        bin[key] = json!(bin[key].as_u64().unwrap_or(0) + 1);
        if bin["firstEventMs"].as_u64().is_none_or(|first| ms < first) {
            bin["firstEventMs"] = ms.into();
        }
    }
}

pub fn sheet_samples(bins: &[Value]) -> Vec<Value> {
    let korean = crate::runtime::korean();
    bins.iter()
        .map(|bin| {
            let label = match bin["annotationMs"].as_array().unwrap().len() {
                0 => None,
                n if korean => Some(format!("메모 {n}개")),
                1 => Some("1 note".into()),
                n => Some(format!("{n} notes")),
            };
            json!({"ms":bin["sampleMs"],"noteLabel":label,"acted":bin["firstEventMs"].is_number()})
        })
        .collect()
}

#[derive(Default)]
pub struct Renderer(Option<Child>);

impl Drop for Renderer {
    fn drop(&mut self) {
        if let Some(child) = self.0.as_mut() {
            drop(child.stdin.take());
            let _ = child.wait();
        }
    }
}

impl Renderer {
    pub fn render(
        &mut self,
        summary: &Value,
        bins: &mut [Value],
        samples: &[Value],
        sheet: Option<&Path>,
        voice: Option<&Path>,
    ) -> Result<Value> {
        let from = bins.first().context("Empty review")?["fromMs"]
            .as_u64()
            .unwrap();
        let to = bins.last().unwrap()["toMs"].as_u64().unwrap();
        let plan = json!({"width":window_width(from,to),"from":from,"to":to,"sheet":sheet,"voice":voice,"samples":samples,"crop":summary["reviewCrop"]});
        if self.0.is_none() {
            self.0 = Some(
                crate::native()?
                    .arg("review")
                    .arg(summary["video"].as_str().context("Missing movie")?)
                    .stdin(Stdio::piped())
                    .stdout(Stdio::piped())
                    .spawn()?,
            );
        }
        let child = self.0.as_mut().unwrap();
        writeln!(child.stdin.as_mut().unwrap(), "{plan}")?;
        let mut line = String::new();
        BufReader::new(child.stdout.as_mut().unwrap()).read_line(&mut line)?;
        let result: Value =
            serde_json::from_str(&line).context("Media helper could not render this interval")?;
        let frames = result["frames"].as_array().context("Missing frames")?;
        ensure!(bins.len() == frames.len(), "Incomplete overview");
        for (bin, frame) in bins.iter_mut().zip(frames) {
            bin["frame"] = frame.clone();
        }
        Ok(result)
    }
}

pub fn recover(root: &Path, id: &str, output: &Path) -> Result<()> {
    let lock = File::open(root)?;
    lock.try_lock()
        .context("Finish recording before recovery")?;
    let file = archive::interrupted(root, id)?.canonicalize()?;
    let input = file.to_str().context("Unreadable path")?;
    let summary = read(root, input)?;
    let duration = summary["durationMs"]
        .as_u64()
        .context("No playable fragment")?;
    export(&summary, "video", 0, duration, output)
}

pub fn read_expected(root: &Path, id: &str, expected: Option<&str>) -> Result<Value> {
    let summary = read(root, id)?;
    ensure!(
        expected.is_none_or(|key| summary["inputRevision"] == key),
        "Recording changed. Reopen it before continuing."
    );
    Ok(summary)
}

pub fn export(summary: &Value, kind: &str, from: u64, to: u64, destination: &Path) -> Result<()> {
    let duration = summary["durationMs"].as_u64().context("Duration missing")?;
    ensure!(
        policy::valid_window(from, to, duration),
        "Expected START < END <= {duration} ms"
    );
    let includes_audio = policy::include_audio(summary["microphone"] == true, kind == "silent");
    let tracks = match kind {
        "audio" if !includes_audio => anyhow::bail!("Recording has no microphone"),
        "audio" => "audio",
        _ if includes_audio => "video",
        _ => "silent",
    };
    stage(destination, |staging| {
        let media = staging.join(if tracks == "audio" {
            "audio.wav"
        } else {
            "recording.mp4"
        });
        if kind == "clip" && (summary["eventLog"].is_string() || summary["external"] != true) {
            let mut log = BufWriter::new(File::create_new(staging.join("events.jsonl"))?);
            visit(summary, from, to, |mut row, ms| {
                project_note(&mut row, from, to);
                row["ms"] = policy::offset(ms, from).into();
                row.as_object_mut()
                    .unwrap()
                    .retain(|field, _| policy::keep_event_field(field));
                Ok(writeln!(log, "{row}")?)
            })?;
            log.into_inner()?.sync_all()?;
        }
        write_media(summary, tracks, from, to, &media)?;
        check_revision(summary, "saving")?;
        Ok(if kind == "clip" {
            staging.to_owned()
        } else {
            media
        })
    })?;
    println!(
        "{}",
        json!({"id":summary["id"],"inputRevision":summary["inputRevision"],"output":destination,"durationMs":to-from,"includesAudio":includes_audio})
    );
    Ok(())
}

pub fn stage(
    destination: &Path,
    prepare: impl FnOnce(&Path) -> Result<std::path::PathBuf>,
) -> Result<()> {
    ensure!(!destination.try_exists()?, "Choose a new destination");
    static NEXT_STAGE: AtomicUsize = AtomicUsize::new(0);
    let id = NEXT_STAGE.fetch_add(1, Ordering::Relaxed);
    let staging = destination
        .parent()
        .context("Invalid destination")?
        .join(format!(".spka-{}-{id}", std::process::id()));
    fs::create_dir(&staging)?;
    let result = prepare(&staging).and_then(|p| archive::publish_new(&p, destination));
    if staging.exists() {
        let _ = fs::remove_dir_all(staging);
    }
    result
}

pub fn write_media(summary: &Value, kind: &str, from: u64, to: u64, media: &Path) -> Result<()> {
    ensure!(
        crate::native()?
            .arg(kind)
            .arg(summary["video"].as_str().unwrap())
            .args([from.to_string(), to.to_string()])
            .arg(media)
            .status()?
            .success(),
        "Export failed"
    );
    sync_export(media)
}

fn sync_export(media: &Path) -> Result<()> {
    let file = File::open(media)?;
    ensure!(file.metadata()?.len() > 0, "Empty export");
    file.sync_all()?;
    Ok(())
}

pub fn frames(
    summary: &Value,
    targets: &[(u64, std::path::PathBuf)],
    crop: Option<(u64, &[&Value])>,
    audio: Option<(u64, u64, &Path)>,
) -> Result<Value> {
    let duration = summary["durationMs"].as_u64().context("Invalid duration")?;
    let mut cmd = crate::native()?;
    cmd.arg("frame")
        .arg(summary["video"].as_str().context("Missing video")?);
    if let Some((from, to, file)) = audio {
        cmd.arg("--audio")
            .args([from.to_string(), to.to_string()])
            .arg(file);
    }
    if summary["reviewCrop"].is_array() {
        cmd.arg("--focus").arg(summary["reviewCrop"].to_string());
    } else if let Some((ms, rect)) = crop {
        cmd.arg("--crop")
            .arg(ms.to_string())
            .arg(serde_json::to_string(rect)?);
    }
    for (ms, file) in targets {
        ensure!(*ms < duration, "Outside recording");
        cmd.arg(ms.to_string()).arg(file);
    }
    let result = cmd.stderr(Stdio::inherit()).output()?;
    ensure!(result.status.success(), "Frame extraction failed");
    if let Some((_, _, file)) = audio {
        sync_export(file)?;
        return serde_json::from_slice(&result.stdout).context("Missing audio coverage");
    }
    Ok(Value::Null)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn direct_window_lookup_matches_the_rendered_intervals() {
        for bounds @ [from, to] in [
            [0, 1],
            [733, 1733],
            [1, 62001],
            [58000, 122000],
            [118000, 122200],
            [9, u64::MAX],
        ] {
            let windows = windows(&json!({"durationMs":to}), from, to).unwrap();
            for (i, bin) in windows.iter().enumerate() {
                for ms in [
                    bin["fromMs"].as_u64().unwrap(),
                    bin["toMs"].as_u64().unwrap() - 1,
                ] {
                    assert_eq!(window_index(bounds, ms), i);
                }
            }
        }
    }

    #[test]
    fn typed_times_stop_at_the_minute_the_millisecond_and_overflow() {
        for (text, ms) in [("119999", 119_999), ("1:59.999", 119_999), ("0:01.5", 1500)] {
            assert_eq!(time(text).unwrap(), ms);
        }
        for text in [
            "",
            "-1",
            "1.5",
            ":",
            "1:",
            "1:60",
            "0:01.1234",
            "0:01.-1",
            "307445734561826:00",
        ] {
            assert!(time(text).is_err(), "{text}");
        }
    }

    #[test]
    fn a_typed_crop_stays_inside_the_image_and_the_recording() {
        let accepted = |at, crop| select(&mut json!({"durationMs":1000}), at, Some(crop)).is_ok();
        assert!(accepted(999, "0,0,10000,10000") && accepted(0, "9999,9999,1,1"));
        assert!(!accepted(1000, "0,0,10000,10000"));
        for crop in [
            "0,0,0,1",
            "0,0,1,0",
            "1,0,10000,1",
            "0,1,1,10000",
            "18446744073709551615,0,2,1",
            "-1,0,1,1",
            "0,0,1",
            "0,0,1,1,1",
            "",
        ] {
            assert!(!accepted(0, crop), "{crop}");
        }
    }

    #[test]
    fn delayed_notes_keep_their_block_visible_until_the_last_end() {
        let mut blocks = Vec::new();
        let host = json!({"kind":"annotation","data":null,"untilMs":9000});
        index_event(&mut blocks, 0, 200, &host);
        index_event(&mut blocks, 65536, 4000, &host);
        index_event(
            &mut blocks,
            66000,
            1000,
            &json!({"kind":"annotation","untilMs":6000}),
        );
        index_event(
            &mut blocks,
            66200,
            2000,
            &json!({"kind":"annotation","untilMs":3500}),
        );
        index_event(&mut blocks, 131072, 7000, &host);
        let index = json!(blocks);
        assert!(!matches_block(&index[0], 0, 6000, true));
        assert!(matches_block(&index[1], 0, 6000, true));
        assert!(!matches_block(&index[1], 0, 6001, true));
        assert!(!matches_block(&index[1], 4100, 6000, true));
        assert!(matches_block(&json!([65536, 1000, 4000]), 0, 6000, true));
    }

    #[test]
    fn only_a_persons_note_is_moved_and_marked_as_cut_short() {
        let row = json!({"kind":"annotation","ms":1200,"markedMs":2000,"untilMs":2001});
        let mut note = row.clone();
        project_note(&mut note, 1000, 2000);
        assert_eq!(
            note,
            json!({"kind":"annotation","ms":1200,"markedMs":1000,"untilMs":1000,"truncated":true})
        );
        let mut whole = row.clone();
        project_note(&mut whole, 0, 2001);
        assert_eq!(whole, row);
        for data in [Value::Null, json!({})] {
            let mut host = row.clone();
            host["data"] = data;
            let sent = host.clone();
            project_note(&mut host, 1000, 2000);
            assert_eq!(host, sent);
        }
    }
}
