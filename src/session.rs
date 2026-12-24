use crate::{activity, archive, timeline};
use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use std::{
    fs::{self, File},
    io::{BufRead, BufReader, ErrorKind, Read, Write},
    net::Shutdown,
    os::fd::AsRawFd,
    os::unix::net::{UnixListener, UnixStream},
    path::PathBuf,
    process::{Command, Stdio},
    sync::atomic::{AtomicBool, Ordering},
    time::{Duration, SystemTime, UNIX_EPOCH},
};

static STOP: AtomicBool = AtomicBool::new(false);
const SOCKET: &str = ".control";
const LIMIT: u64 = 16384;

extern "C" fn interrupt(_: i32) {
    STOP.store(true, Ordering::Relaxed)
}

fn now() -> Result<u64> {
    let mut t = libc::timespec {
        tv_sec: 0,
        tv_nsec: 0,
    };
    ensure!(
        unsafe { libc::clock_gettime(libc::CLOCK_UPTIME_RAW, &mut t) } == 0,
        "Clock unavailable"
    );
    Ok(t.tv_sec as u64 * 1000 + t.tv_nsec as u64 / 1_000_000)
}

pub fn request(value: Value) -> Result<()> {
    let data = value.to_string();
    ensure!(data.len() <= LIMIT as usize, "Request too large");
    let mut client = UnixStream::connect(SOCKET).context("No active recording")?;
    client.write_all(data.as_bytes())?;
    client.shutdown(Shutdown::Write)?;
    let mut reply = String::new();
    client.read_to_string(&mut reply)?;
    ensure!(!reply.is_empty(), "Recording did not acknowledge request");
    let value: Value = serde_json::from_str(&reply)?;
    ensure!(value.get("error").is_none(), "{reply}");
    println!("{reply}");
    Ok(())
}

fn report(value: &Value) {
    let _ = writeln!(std::io::stdout().lock(), "{value}");
}

fn poll_while_connected(fds: &mut [libc::pollfd], timeout: i32) -> Result<bool> {
    loop {
        if unsafe { libc::poll(fds.as_mut_ptr(), fds.len() as _, timeout) } >= 0 {
            break;
        }
        let error = std::io::Error::last_os_error();
        if error.kind() != ErrorKind::Interrupted {
            return Err(error.into());
        }
    }
    if fds[0].fd == libc::STDIN_FILENO && fds[0].revents != 0 {
        return Ok(matches!(std::io::stdin().read(&mut [0; 512]), Ok(1..)));
    }
    Ok(true)
}

pub fn record(mut capture: Command, mode: &str, scope: [&str; 2], stop_on_eof: bool) -> Result<()> {
    let readable = |fd| libc::pollfd {
        fd,
        events: libc::POLLIN,
        revents: 0,
    };
    let mut fds = [
        readable(if stop_on_eof { libc::STDIN_FILENO } else { -1 }),
        readable(-1),
        readable(-1),
    ];
    if stop_on_eof && !poll_while_connected(&mut fds[..1], 0)? {
        report(&json!({"cancelled":true}));
        return Ok(());
    }
    let lock = File::open(".")?;
    lock.try_lock()
        .context("A recording already owns this directory")?;
    unsafe {
        for sig in [libc::SIGINT, libc::SIGTERM, libc::SIGHUP] {
            libc::signal(sig, interrupt as *const () as libc::sighandler_t);
        }
    }
    let dir = PathBuf::from(
        SystemTime::now()
            .duration_since(UNIX_EPOCH)?
            .as_millis()
            .to_string(),
    );
    fs::create_dir(&dir)?;
    let mut log = File::create_new(dir.join("events.jsonl"))?;
    let partial = dir.join("recording.partial.mp4");
    let mut child = capture
        .arg("capture")
        .arg(&partial)
        .arg(mode)
        .args(scope)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()?;
    let mut output = BufReader::new(child.stdout.take().unwrap());
    fds[1].fd = output.get_ref().as_raw_fd();
    let mut disconnected = false;
    while stop_on_eof && fds[1].revents == 0 {
        if !poll_while_connected(&mut fds[..2], 1000)? {
            if fds[1].revents == 0 {
                disconnected = true;
                let _ = child.kill();
            }
            break;
        }
    }
    let Some(ready) = (&mut output).lines().next() else {
        let status = child.wait()?;
        if !partial.exists() {
            drop(log);
            fs::remove_file(dir.join("events.jsonl"))?;
            fs::remove_dir(&dir)?;
        }
        if status.code() == Some(2) || disconnected {
            report(&json!({"cancelled":true}));
            return Ok(());
        }
        forward_issue(status);
        anyhow::bail!("Capture did not start")
    };
    let ready = ready?;
    let mut parts = ready.split_whitespace();
    ensure!(parts.next() == Some("ready"), "Capture unavailable");
    let start = parts.next().context("Invalid capture clock")?.parse()?;
    let elapsed = timeline::elapsed(start, now()?);
    let wall_ms = u64::try_from(SystemTime::now().duration_since(UNIX_EPOCH)?.as_millis())?;
    let dir = archive::name_session(&dir, wall_ms.saturating_sub(elapsed))?;
    let partial = dir.join("recording.partial.mp4");
    let target = if scope[0] == "--pick" {
        scope[1]
    } else {
        &scope[0][2..]
    };
    let input = match parts.next() {
        Some("commands") if crate::policy::allows_commands(target) => "commands",
        Some("pointer") => "pointer",
        _ => "off",
    };
    let flags: Vec<_> = parts.collect();
    let unavailable = flags.contains(&"unavailable");
    let mut diagnostics = if std::env::var("SPKA_DEBUG").as_deref() == Ok("1") {
        File::create_new(dir.join("diagnostics.jsonl"))
            .map_err(|e| {
                let _ = writeln!(std::io::stderr(), "Diagnostics unavailable: {e}");
            })
            .ok()
    } else {
        None
    };
    if let Some(file) = &mut diagnostics {
        let _ = writeln!(
            file,
            "{}",
            json!({"stage":"ready","scope":target,"input":input,"inputUnavailable":unavailable,"microphone":mode=="mic"})
        );
    }
    let debug = diagnostics.is_some();
    let mut stats: Option<[u64; 7]> = None;
    let mut changes = None;
    let mut done = None;
    let mut sequence = 0u64;
    let pending = std::cell::Cell::new(None::<u64>);
    let finish_note = |outcome: &str, ms: Option<u64>| {
        if let Some(request) = pending.take() {
            let mut row = json!({"id":dir,"annotation":outcome,"request":request});
            if let Some(ms) = ms {
                row["savedAnnotationMs"] = ms.into();
            }
            report(&row);
        }
    };
    let mut decode = |line: String| {
        if let Some(message) = line.strip_prefix("annotation ") {
            pending.get()?;
            if matches!(message, "cancelled" | "failed" | "interrupted") {
                finish_note(message, None);
                return None;
            }
            let event = activity::decode(&line, input);
            if event.is_none() {
                finish_note("failed", None);
            }
            return event;
        }
        if let Some(data) = line.strip_prefix("changes ") {
            changes = serde_json::from_str::<Vec<[u64; 2]>>(data).ok();
        } else if line.starts_with("done ") {
            done = Some(line);
        } else if let Some(level) = line
            .strip_prefix("level ")
            .and_then(|v| v.parse::<u8>().ok())
            .filter(|n| *n <= 8)
        {
            report(&json!({"level":level}));
        } else if debug && let Some(values) = line.strip_prefix("pointerStats ") {
            stats = values
                .split_ascii_whitespace()
                .map(str::parse::<u64>)
                .collect::<Result<Vec<_>, _>>()
                .ok()
                .and_then(|v| v.try_into().ok());
        } else {
            return activity::decode(&line, input);
        }
        None
    };
    let mut counts = crate::review::Counts::default();
    let mut blocks: Vec<[u64; 3]> = Vec::new();
    let mut offset = 0;
    let mut append = |mut event: Value, durable: bool| -> Result<Value> {
        if durable || event["kind"] != "annotation" {
            event["ms"] = timeline::elapsed(start, now()?).into();
        }
        let mut line = serde_json::to_vec(&event)?;
        line.push(b'\n');
        log.write_all(&line)?;
        let ms = event["ms"].as_u64().context("Missing event time")?;
        match blocks.last_mut() {
            Some([begin, low, high]) if offset - *begin < 65536 => {
                *low = (*low).min(ms);
                *high = (*high).max(ms);
            }
            _ => blocks.push([offset, ms, ms]),
        }
        offset += line.len() as u64;
        if durable || event["kind"] == "annotation" {
            log.sync_data()?;
        }
        if !durable && event["kind"] == "annotation" {
            finish_note("saved", Some(ms));
        }
        counts.record(&event);
        Ok(event)
    };
    if fs::symlink_metadata(SOCKET).is_ok() {
        use std::os::unix::fs::FileTypeExt;
        ensure!(
            fs::symlink_metadata(SOCKET)?.file_type().is_socket(),
            "Control path occupied"
        );
        fs::remove_file(SOCKET)?;
    }
    let server = UnixListener::bind(SOCKET)?;
    server.set_nonblocking(true)?;
    let _ = writeln!(
        std::io::stderr(),
        "Recording ({mode}) — {} — Ctrl+C to finish",
        dir.canonicalize()?.display()
    );
    let state = json!({"elapsedMs":timeline::elapsed(start,now()?), "id":dir,"input":input,"inputUnavailable":unavailable,"microphone":mode=="mic","scope":target,"badge":flags.contains(&"badge")});
    report(&state);
    let mut waiting = None;
    fds[2].fd = server.as_raw_fd();
    while !STOP.load(Ordering::Relaxed) {
        let buffered = !output.buffer().is_empty();
        if !poll_while_connected(&mut fds, if buffered { 0 } else { 1000 })? {
            break;
        }
        if buffered || fds[1].revents != 0 {
            let Some(line) = (&mut output).lines().next() else {
                break;
            };
            if let Some(event) = decode(line?) {
                append(event, false)?;
            }
        }
        if fds[2].revents == 0 {
            continue;
        }
        let mut peer = match server.accept() {
            Ok((peer, _)) => peer,
            Err(e) if e.kind() == ErrorKind::WouldBlock => continue,
            Err(e) => return Err(e.into()),
        };
        peer.set_nonblocking(false)?;
        peer.set_read_timeout(Some(Duration::from_millis(500)))?;
        peer.set_write_timeout(Some(Duration::from_millis(500)))?;
        let mut data = Vec::new();
        if (&peer).take(LIMIT + 1).read_to_end(&mut data).is_err() || data.len() > LIMIT as usize {
            continue;
        }
        let Ok(event) = serde_json::from_slice::<Value>(&data) else {
            continue;
        };
        if event == "status" {
            let mut status = state.clone();
            status["elapsedMs"] = timeline::elapsed(start, now()?).into();
            let _ = write!(peer, "{status}");
            continue;
        }
        if event.get("session").and_then(Value::as_str) != dir.to_str() {
            let _ = write!(peer, "{}", json!({"error":"Session mismatch"}));
            continue;
        }
        if event["annotate"] == true {
            if pending.get().is_some() {
                let _ = write!(peer, "{}", json!({"error":"Annotation already pending"}));
                continue;
            }
            if child
                .stdin
                .as_mut()
                .is_some_and(|pipe| writeln!(pipe, "annotate").is_ok())
            {
                sequence += 1;
                pending.set(Some(sequence));
                let _ = write!(
                    peer,
                    "{}",
                    json!({"id":dir,"annotation":"accepted","request":sequence})
                );
            }
            continue;
        }
        if event["stop"] == true {
            waiting = Some(peer);
            break;
        }
        if !event["kind"].is_string() || !crate::review::is_host(&event) {
            continue;
        }
        let event = append(event, true)?;
        let _ = write!(peer, "{event}");
    }
    drop(server);
    drop(child.stdin.take());
    for line in output.lines() {
        if let Some(event) = decode(line?) {
            append(event, false)?;
        }
    }
    finish_note("interrupted", None);
    log.sync_data()?;
    let status = child.wait()?;
    let _ = fs::remove_file(SOCKET);
    forward_issue(status);
    ensure!(status.success(), "Capture failed. Partial files retained");
    let done = done.context("No completion receipt")?;
    let fields = done.split_whitespace().collect::<Vec<_>>();
    ensure!(
        fields.len() == 4 && fields[0] == "done",
        "Invalid completion receipt"
    );
    let ms = fields[1].parse::<u64>()?;
    let dropped = fields[2].parse::<u64>()?;
    let audio: Value = serde_json::from_str(fields[3])?;
    let levels = audio["seconds"].as_array().context("Missing levels")?;
    let peak = levels.iter().filter_map(Value::as_i64).max();
    let summary = archive::publish(
        &dir,
        &partial,
        &log,
        json!({
            "version":env!("CARGO_PKG_VERSION"), "changes":changes, "durationMs": ms, "droppedVideo": dropped, "microphone": mode == "mic",
            "audio": (mode=="mic").then_some(audio), "peakDbFS": peak,
            "scope": target, "input": input, "inputUnavailable": unavailable,
            "events": counts.summary(), "eventBlocks":blocks, "eventBytes": log.metadata()?.len()
        }),
    )?;
    if let Some(file) = &mut diagnostics {
        let pointer = stats.map(
            |[
                received,
                secure,
                missing,
                throttled,
                outside,
                invalid,
                merged,
            ]| {
                json!({
                    "received":received,"secure":secure,"missing":missing,"throttled":throttled,
                    "outsideOrUncertain":outside,"invalid":invalid,"merged":merged
                })
            },
        );
        let _ = writeln!(
            file,
            "{}",
            json!({"stage":"published","durationMs":ms,"droppedVideo":dropped,"pointer":pointer,"savedPointer":counts.pointer})
        );
    }
    if let Some(mut peer) = waiting {
        let _ = write!(peer, "{summary}");
    }
    report(&summary);
    Ok(())
}

fn forward_issue(status: std::process::ExitStatus) {
    if let Some(code @ 20..=23) = status.code() {
        std::process::exit(code);
    }
}
