use crate::{archive, policy, review};
use anyhow::{Context, Result, bail, ensure};
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use std::{
    collections::HashSet,
    env, fs,
    io::{self, BufRead, BufReader, Read, Write},
    os::unix::fs::{DirBuilderExt, PermissionsExt},
    path::{Path, PathBuf},
    process::{Child, Command, ExitStatus, Stdio},
    sync::{
        Arc, Mutex,
        atomic::{AtomicBool, AtomicUsize, Ordering},
    },
    time::{Duration, Instant},
};

static INTERRUPTED: AtomicBool = AtomicBool::new(false);
static CHILD_PID: Mutex<Option<u32>> = Mutex::new(None);
static TEMP_DIR: Mutex<Option<PathBuf>> = Mutex::new(None);

extern "C" fn interrupted(_: i32) {
    INTERRUPTED.store(true, Ordering::SeqCst);
}

struct Cleanup {
    active: Arc<AtomicBool>,
}

impl Cleanup {
    fn arm() -> Self {
        INTERRUPTED.store(false, Ordering::SeqCst);
        for signal in [libc::SIGINT, libc::SIGTERM, libc::SIGHUP] {
            unsafe { libc::signal(signal, interrupted as *const () as libc::sighandler_t) };
        }
        let active = Arc::new(AtomicBool::new(true));
        let running = active.clone();
        std::thread::spawn(move || {
            while running.load(Ordering::SeqCst) {
                if INTERRUPTED.load(Ordering::SeqCst) {
                    if let Some(pid) = *CHILD_PID.lock().unwrap() {
                        unsafe {
                            libc::kill(pid as i32, libc::SIGTERM);
                            libc::kill(pid as i32, libc::SIGKILL);
                        }
                    }
                    if let Some(path) = TEMP_DIR.lock().unwrap().take() {
                        let _ = fs::remove_dir_all(path);
                    }
                    std::process::exit(130);
                }
                std::thread::sleep(Duration::from_millis(20));
            }
        });
        Self { active }
    }
}

impl Drop for Cleanup {
    fn drop(&mut self) {
        self.active.store(false, Ordering::SeqCst);
        *CHILD_PID.lock().unwrap() = None;
        *TEMP_DIR.lock().unwrap() = None;
    }
}

fn track_child(child: &Child) {
    *CHILD_PID.lock().unwrap() = Some(child.id());
}

fn clear_child() {
    *CHILD_PID.lock().unwrap() = None;
}

pub const ENV_ADAPTER: &str = "SPKA_ASR";
pub const CAPABILITY: &str = "transcribe-adapter-v2";

pub fn help() -> &'static str {
    "spka transcribe [--adapter PATH] --status | --prepare
spka transcribe INPUT [START END] [--if-revision VALUE] [--adapter PATH] [--job-stdin]
INPUT may be a recording, clip, MP4, MOV, WAV, M4A, MP3, FLAC, AAC, AIFF or CAF.
Select a local executable with --adapter or SPKA_ASR. A relative path is rejected.
The adapter receives status, prepare or run. status exits 0 when ready and 42 when the model is missing.
prepare may fetch the model and is never run implicitly. run receives a 16 kHz mono PCM16 WAV path and one JSON object on stdin:
{\"boundaries\":[],\"cached\":[]}
Boundaries are relative to START and sorted. Cached values are adapter digests from an earlier run.
It prints one JSON object per line with ms, until, text and an optional digest relative to the WAV.
Text may be null only when its digest was supplied in cached. Empty lines and empty text are skipped.
Segments must be ordered, non-overlapping and inside the requested interval and answer boundaries.
With --job-stdin, read the same JSON job from stdin and stream validated segment lines, then one complete line.
Each segment has a stable digest. Without an adapter digest, spka derives one from the input, adapter, interval and text.
The recording is checked again before and after transcription. The original recording is never changed.
Output is one JSON object on stdout unless --job-stdin is used. Speech recognition and model choice stay outside recording."
}

#[derive(Debug)]
pub struct MissingModel;

impl std::fmt::Display for MissingModel {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("Transcription model is missing. Run `spka transcribe --prepare` first.")
    }
}

impl std::error::Error for MissingModel {}

struct Adapter {
    path: PathBuf,
    identity: String,
}

fn adapter_path(flag: Option<&str>) -> Result<Adapter> {
    let raw = match flag {
        Some(path) => path.to_owned(),
        None => env::var(ENV_ADAPTER).unwrap_or_default(),
    };
    ensure!(
        !raw.trim().is_empty(),
        "Choose a local transcription adapter with --adapter PATH or {ENV_ADAPTER}"
    );
    let path = PathBuf::from(&raw);
    ensure!(path.is_absolute(), "Adapter path must be absolute");
    let meta = path
        .metadata()
        .with_context(|| format!("Adapter not found: {}", path.display()))?;
    ensure!(
        meta.is_file() && meta.permissions().mode() & 0o111 != 0,
        "Adapter must be an executable file: {}",
        path.display()
    );
    let canonical = path.canonicalize()?;
    let identity = archive::revision(std::iter::once(canonical.as_path()))?;
    Ok(Adapter { path, identity })
}

fn adapter_command(adapter: &Adapter) -> Command {
    let mut command = Command::new(&adapter.path);
    command.current_dir("/").env_clear();
    for name in [
        "HOME",
        "HF_HOME",
        "TMPDIR",
        "PATH",
        "LANG",
        "LC_ALL",
        "LC_MESSAGES",
    ] {
        if let Some(value) = env::var_os(name) {
            command.env(name, value);
        }
    }
    command
}

fn wait_status(mut child: std::process::Child, timeout: Duration) -> Result<ExitStatus> {
    let start = Instant::now();
    loop {
        if let Some(status) = child.try_wait()? {
            return Ok(status);
        }
        if start.elapsed() >= timeout {
            let _ = child.kill();
            let _ = child.wait();
            bail!("Adapter status timed out");
        }
        std::thread::sleep(Duration::from_millis(20));
    }
}

fn adapter_status(adapter: &Adapter) -> Result<&'static str> {
    let child = adapter_command(adapter)
        .arg("status")
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .with_context(|| format!("Cannot run adapter: {}", adapter.path.display()))?;
    track_child(&child);
    let status = wait_status(child, Duration::from_secs(10));
    clear_child();
    match status?.code() {
        Some(0) => Ok("ready"),
        Some(42) => Ok("missing"),
        _ => bail!("Adapter status failed"),
    }
}

fn status_report(adapter: &Adapter, status: &str) -> Value {
    json!({"adapter":adapter.path,"status":status,"cacheIdentity":adapter.identity,"capability":CAPABILITY})
}

fn prepare(adapter: &Adapter) -> Result<Value> {
    let mut child = adapter_command(adapter)
        .arg("prepare")
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::inherit())
        .spawn()
        .with_context(|| format!("Cannot run adapter: {}", adapter.path.display()))?;
    track_child(&child);
    let status = child.wait();
    clear_child();
    ensure!(status?.success(), "Adapter could not prepare its model");
    let state = adapter_status(adapter)?;
    ensure!(state == "ready", "Adapter model is still missing");
    Ok(status_report(adapter, state))
}

#[derive(Default)]
struct Job {
    boundaries: Vec<u64>,
    cached: Vec<String>,
}

fn parse_job(data: &str) -> Result<Job> {
    let value: Value = serde_json::from_str(data).context("Invalid transcription job")?;
    let list = |field: &str| -> Result<Vec<String>> {
        value[field]
            .as_array()
            .map(|items| {
                items
                    .iter()
                    .map(|item| {
                        item.as_str()
                            .map(str::to_owned)
                            .context("Invalid job value")
                    })
                    .collect()
            })
            .unwrap_or_else(|| Ok(Vec::new()))
    };
    let boundaries = value["boundaries"]
        .as_array()
        .map(|items| {
            items
                .iter()
                .map(|item| item.as_u64().context("Invalid boundary"))
                .collect()
        })
        .unwrap_or_else(|| Ok(Vec::new()))?;
    Ok(Job {
        boundaries,
        cached: list("cached")?,
    })
}

impl Job {
    fn validate(&mut self, span: u64) -> Result<()> {
        self.boundaries.sort_unstable();
        self.boundaries.dedup();
        ensure!(
            self.boundaries.iter().all(|&at| at <= span),
            "Adapter boundary outside the requested interval"
        );
        self.cached.sort();
        self.cached.dedup();
        ensure!(
            self.cached.iter().all(|digest| is_digest(digest)),
            "Invalid cached segment digest"
        );
        Ok(())
    }
}

#[derive(Clone)]
struct Segment {
    ms: u64,
    until: u64,
    digest: String,
    text: Option<String>,
}

fn is_digest(value: &str) -> bool {
    value.len() == 64 && value.bytes().all(|byte| byte.is_ascii_hexdigit())
}

fn derived_digest(
    input_revision: &str,
    cache_identity: &str,
    from: u64,
    to: u64,
    ms: u64,
    until: u64,
    text: &str,
) -> String {
    let mut hash = Sha256::new();
    hash.update(b"spka-transcribe-v2\0");
    hash.update(
        serde_json::to_vec(&(input_revision, cache_identity, from, to, ms, until, text))
            .unwrap_or_default(),
    );
    format!("{:x}", hash.finalize())
}

struct SegmentRules<'a> {
    span: u64,
    boundaries: &'a [u64],
    cached: &'a HashSet<String>,
    input_revision: &'a str,
    cache_identity: &'a str,
    from: u64,
    to: u64,
}

fn parse_line(line: &str, rules: &SegmentRules<'_>, previous: &mut u64) -> Result<Option<Segment>> {
    let value: Value = serde_json::from_str(line).context("Invalid adapter output")?;
    let ms = value["ms"].as_u64().context("Missing ms")?;
    let until = value["until"].as_u64().context("Missing until")?;
    let supplied = value["digest"].as_str();
    if let Some(digest) = supplied {
        ensure!(is_digest(digest), "Invalid adapter digest");
    }
    ensure!(
        ms < until && until <= rules.span,
        "Adapter segment outside the requested interval"
    );
    ensure!(*previous <= ms, "Adapter segments overlap or go backwards");
    ensure!(
        !rules.boundaries.iter().any(|&at| ms < at && at < until),
        "Adapter segment crosses an answer boundary"
    );
    let text = if value["text"].is_null() {
        None
    } else {
        Some(value["text"].as_str().context("Missing text")?.to_owned())
    };
    *previous = until;
    if text.as_deref() == Some("") {
        return Ok(None);
    }
    if let Some(text) = &text {
        ensure!(!text.contains(['\r', '\n', '\0']), "Invalid caption text");
    }
    let digest = match supplied {
        Some(digest) => digest.to_owned(),
        None if text.is_none() => bail!("Cached segment is missing its digest"),
        None => derived_digest(
            rules.input_revision,
            rules.cache_identity,
            rules.from,
            rules.to,
            ms,
            until,
            text.as_deref().unwrap_or_default(),
        ),
    };
    if text.is_none() {
        ensure!(
            rules.cached.contains(&digest),
            "Adapter returned text for a segment that was not cached"
        );
    }
    Ok(Some(Segment {
        ms,
        until,
        digest,
        text,
    }))
}

struct Temporary(PathBuf);

impl Drop for Temporary {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn temporary() -> Result<Temporary> {
    static NEXT: AtomicUsize = AtomicUsize::new(0);
    for _ in 0..100 {
        let id = NEXT.fetch_add(1, Ordering::Relaxed);
        let path = env::temp_dir().join(format!("spka-transcribe-{}-{id}", std::process::id()));
        if fs::DirBuilder::new().mode(0o700).create(&path).is_ok() {
            return Ok(Temporary(path));
        }
    }
    bail!("Cannot create a private temporary folder")
}

fn segment_json(segment: &Segment, from: u64) -> Value {
    json!({
        "ms":from + segment.ms,
        "until":from + segment.until,
        "digest":segment.digest,
        "text":segment.text,
    })
}

fn run_adapter(
    adapter: &Adapter,
    wav: &Path,
    job: &Job,
    rules: &SegmentRules<'_>,
    stream: bool,
) -> Result<Vec<Segment>> {
    let mut child = adapter_command(adapter)
        .arg("run")
        .arg(wav)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::inherit())
        .spawn()
        .with_context(|| format!("Cannot run adapter: {}", adapter.path.display()))?;
    track_child(&child);
    let write_error = (|| -> Result<()> {
        let mut stdin = child.stdin.take().context("Missing adapter stdin")?;
        writeln!(
            stdin,
            "{}",
            json!({"boundaries":job.boundaries,"cached":job.cached})
        )?;
        Ok(())
    })()
    .err();
    let mut segments = Vec::new();
    let mut previous = 0;
    let read = (|| -> Result<()> {
        let mut stream_reader =
            BufReader::new(child.stdout.take().context("Missing adapter stdout")?);
        let mut line = String::new();
        loop {
            line.clear();
            let count = stream_reader.by_ref().take(65536).read_line(&mut line)?;
            if count == 0 {
                break;
            }
            ensure!(line.ends_with('\n'), "Incomplete adapter output");
            ensure!(line.len() < 65536, "Adapter output line is too long");
            let line = line.trim();
            if line.is_empty() {
                continue;
            }
            let Some(segment) = parse_line(line, rules, &mut previous)? else {
                continue;
            };
            if stream {
                println!(
                    "{}",
                    json!({
                        "type":"segment",
                        "ms":rules.from + segment.ms,
                        "until":rules.from + segment.until,
                        "digest":segment.digest,
                        "text":segment.text,
                    })
                );
                io::stdout().flush()?;
            }
            segments.push(segment);
        }
        Ok(())
    })();
    if read.is_err() {
        let _ = child.kill();
    }
    let status = child.wait()?;
    clear_child();
    read?;
    if status.code() == Some(42) {
        return Err(MissingModel.into());
    }
    if let Some(error) = write_error {
        return Err(error);
    }
    ensure!(status.success(), "Transcription adapter failed");
    Ok(segments)
}

fn read_input(root: &Path, input: &str, expected: Option<&str>) -> Result<Value> {
    let path = Path::new(input);
    if path.is_file() {
        let summary = review::external_media(path)?;
        ensure!(
            expected.is_none_or(|revision| summary["inputRevision"] == revision),
            "Recording changed. Reopen it before continuing."
        );
        return Ok(summary);
    }
    review::read_expected(root, input, expected)
}

fn transcribe(
    root: &Path,
    input: &str,
    bounds: &[&str],
    expected: Option<&str>,
    adapter: &Adapter,
    job: &Job,
    stream: bool,
) -> Result<()> {
    let summary = read_input(root, input, expected)?;
    let duration = summary["durationMs"].as_u64().context("Duration missing")?;
    let (from, to) = match bounds {
        [] => (0, duration),
        [a, b] => (review::time(a)?, review::time(b)?),
        _ => bail!("Expected START and END together"),
    };
    ensure!(
        policy::valid_window(from, to, duration),
        "Expected START < END <= {duration} ms"
    );
    ensure!(summary["microphone"] == true, "Recording has no microphone");
    let media = summary["video"].as_str().context("Missing media")?;
    let input_revision = summary["inputRevision"]
        .as_str()
        .context("Missing input revision")?
        .to_owned();
    let dir = temporary()?;
    *TEMP_DIR.lock().unwrap() = Some(dir.0.clone());
    let wav = dir.0.join("audio.wav");
    let native = crate::native()?
        .arg("transcribe-audio")
        .arg(media)
        .arg(from.to_string())
        .arg(to.to_string())
        .arg(&wav)
        .stderr(Stdio::inherit())
        .stdout(Stdio::piped())
        .spawn()
        .context("Cannot prepare transcription audio")?;
    track_child(&native);
    let result = native.wait_with_output();
    clear_child();
    let result = result.context("Cannot prepare transcription audio")?;
    ensure!(result.status.success(), "Audio preparation failed");
    let coverage: Value =
        serde_json::from_slice(&result.stdout).context("Missing transcription audio coverage")?;
    ensure!(
        coverage["sourceSamples"].as_u64().unwrap_or(0) > 0,
        "No readable audio in this interval"
    );
    review::check_revision(&summary, "transcribing")?;
    let span = to - from;
    let mut job = Job {
        boundaries: job.boundaries.clone(),
        cached: job.cached.clone(),
    };
    job.validate(span)?;
    let cached: HashSet<String> = job.cached.iter().cloned().collect();
    let rules = SegmentRules {
        span,
        boundaries: &job.boundaries,
        cached: &cached,
        input_revision: &input_revision,
        cache_identity: &adapter.identity,
        from,
        to,
    };
    let segments = run_adapter(adapter, &wav, &job, &rules, stream)?;
    review::check_revision(&summary, "saving the transcript")?;
    let segments: Vec<Value> = segments
        .iter()
        .map(|segment| segment_json(segment, from))
        .collect();
    let result = json!({
        "id":summary["id"],
        "inputRevision":input_revision,
        "fromMs":from,
        "toMs":to,
        "adapter":adapter.path,
        "cacheIdentity":adapter.identity,
        "sourceSamples":coverage["sourceSamples"],
        "paddedMs":coverage["paddedMs"],
        "segments":segments,
    });
    if stream {
        println!("{}", json!({"type":"complete","result":result}));
    } else {
        println!("{result}");
    }
    Ok(())
}

struct Options<'a> {
    input: Option<&'a str>,
    bounds: Vec<&'a str>,
    adapter: Option<&'a str>,
    expected: Option<&'a str>,
    status: bool,
    prepare: bool,
    job_stdin: bool,
}

fn options<'a>(args: &'a [&'a str]) -> Result<Options<'a>> {
    let mut parsed = Options {
        input: None,
        bounds: Vec::new(),
        adapter: None,
        expected: None,
        status: false,
        prepare: false,
        job_stdin: false,
    };
    let mut index = 0;
    while index < args.len() {
        match args[index] {
            "--adapter" => {
                index += 1;
                ensure!(index < args.len(), "Expected --adapter PATH");
                parsed.adapter = Some(args[index]);
            }
            "--if-revision" => {
                index += 1;
                ensure!(index < args.len(), "Expected --if-revision VALUE");
                parsed.expected = Some(args[index]);
            }
            "--status" => parsed.status = true,
            "--prepare" => parsed.prepare = true,
            "--job-stdin" => parsed.job_stdin = true,
            value if value.starts_with("--") => bail!("Unknown option: {value}"),
            value if parsed.input.is_none() => parsed.input = Some(value),
            value => parsed.bounds.push(value),
        }
        index += 1;
    }
    ensure!(parsed.bounds.len() <= 2, "Expected START and END together");
    Ok(parsed)
}

pub fn run(root: &Path, args: &[&str]) -> Result<()> {
    if args == ["--help"] {
        println!("{}", help());
        return Ok(());
    }
    let options = options(args)?;
    let _cleanup = Cleanup::arm();
    ensure!(
        !(options.status && options.prepare),
        "Choose --status or --prepare, not both"
    );
    ensure!(
        !options.job_stdin || (!options.status && !options.prepare),
        "Status and prepare do not take a transcription job"
    );
    let adapter = adapter_path(options.adapter)?;
    if options.status || options.prepare {
        ensure!(
            options.input.is_none() && options.bounds.is_empty(),
            "Status and prepare do not take a recording"
        );
        let report = if options.prepare {
            prepare(&adapter)?
        } else {
            status_report(&adapter, adapter_status(&adapter)?)
        };
        println!("{report}");
        return Ok(());
    }
    let input = options
        .input
        .context("Choose a recording or use --status or --prepare")?;
    let mut job = if options.job_stdin {
        let mut data = String::new();
        io::stdin().read_to_string(&mut data)?;
        parse_job(&data)?
    } else {
        Job::default()
    };
    let span = match options.bounds.as_slice() {
        [] => None,
        [from, to] => {
            let from = review::time(from)?;
            let to = review::time(to)?;
            Some(to.checked_sub(from).context("Expected START < END")?)
        }
        _ => bail!("Expected START and END together"),
    };
    if let Some(span) = span {
        job.validate(span)?;
    }
    transcribe(
        root,
        input,
        &options.bounds,
        options.expected,
        &adapter,
        &job,
        options.job_stdin,
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    fn adapter() -> Adapter {
        Adapter {
            path: PathBuf::from("/bin/echo"),
            identity: "a".repeat(64),
        }
    }

    fn rules<'a>(
        span: u64,
        boundaries: &'a [u64],
        cached: &'a HashSet<String>,
        adapter: &'a Adapter,
        revision: &'a str,
        from: u64,
        to: u64,
    ) -> SegmentRules<'a> {
        SegmentRules {
            span,
            boundaries,
            cached,
            input_revision: revision,
            cache_identity: &adapter.identity,
            from,
            to,
        }
    }

    #[test]
    fn adapter_lines_are_validated_and_trimmed() {
        let adapter = adapter();
        let revision = "b".repeat(64);
        let mut previous = 0;
        let cached = HashSet::new();
        let rules = rules(2000, &[], &cached, &adapter, &revision, 0, 2000);
        let first = parse_line(
            r#"{"ms":100,"until":500,"text":"first"}"#,
            &rules,
            &mut previous,
        )
        .unwrap()
        .unwrap();
        assert_eq!(
            (first.ms, first.until, first.text.as_deref()),
            (100, 500, Some("first"))
        );
        assert!(is_digest(&first.digest));
        let second =
            parse_line(r#"{"ms":500,"until":900,"text":""}"#, &rules, &mut previous).unwrap();
        assert!(second.is_none());
    }

    #[test]
    fn malformed_outside_and_crossing_segments_fail() {
        for bad in [
            &br"not json"[..],
            &br#"{"ms":1,"until":2}"#[..],
            &br#"{"ms":2,"until":2,"text":"x"}"#[..],
            &br#"{"ms":0,"until":3000,"text":"x"}"#[..],
            &br#"{"ms":0,"until":1000,"text":"x"}"#[..],
        ] {
            let adapter = adapter();
            let revision = "b".repeat(64);
            let mut previous = 0;
            let cached = HashSet::new();
            let rules = rules(2000, &[500], &cached, &adapter, &revision, 0, 2000);
            let result = parse_line(std::str::from_utf8(bad).unwrap(), &rules, &mut previous);
            assert!(result.is_err(), "{}", String::from_utf8_lossy(bad));
        }
    }

    #[test]
    fn cached_segments_need_their_digest_and_can_resume() {
        let adapter = adapter();
        let revision = "b".repeat(64);
        let digest = "c".repeat(64);
        let mut cached = HashSet::new();
        cached.insert(digest.clone());
        let mut previous = 0;
        let rules = rules(1000, &[], &cached, &adapter, &revision, 0, 1000);
        let segment = parse_line(
            &format!(r#"{{"ms":0,"until":500,"digest":"{digest}","text":null}}"#),
            &rules,
            &mut previous,
        )
        .unwrap()
        .unwrap();
        assert_eq!(segment.digest, digest);
        assert_eq!(segment.text, None);
    }

    #[test]
    fn options_accept_revision_after_bounds() {
        let parsed = options(&[
            "input",
            "0",
            "2000",
            "--if-revision",
            "abc",
            "--adapter",
            "/bin/echo",
        ])
        .unwrap();
        assert_eq!(parsed.input, Some("input"));
        assert_eq!(parsed.bounds, ["0", "2000"]);
        assert_eq!(parsed.expected, Some("abc"));
        assert_eq!(parsed.adapter, Some("/bin/echo"));
        assert!(options(&["input", "--unknown"]).is_err());
    }
}
