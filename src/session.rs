use crate::{archive, timeline};
use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use std::{
    fs::{self, File},
    io::{BufRead, BufReader, ErrorKind, Read, Write},
    net::Shutdown,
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
    ensure!(data.len() <= LIMIT as usize, "Marker too large");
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

pub fn record(mut capture: Command, mode: &str, scope: [&str; 2]) -> Result<()> {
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
    let partial = dir.join("recording.partial.mov");
    let mut child = capture
        .arg("capture")
        .arg(&partial)
        .arg(mode)
        .args(scope)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()?;
    let mut output = BufReader::new(child.stdout.take().unwrap()).lines();
    let Some(ready) = output.next() else {
        let status = child.wait()?;
        if !partial.exists() {
            drop(log);
            fs::remove_file(dir.join("events.jsonl"))?;
            fs::remove_dir(&dir)?;
        }
        if status.code() == Some(2) {
            println!("{}", json!({"cancelled":true}));
            return Ok(());
        }
        anyhow::bail!("Capture did not start")
    };
    let ready = ready?;
    let start = ready
        .strip_prefix("ready ")
        .context("Invalid capture clock")?
        .parse()?;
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
    eprintln!(
        "Recording ({mode}) — {} — Ctrl+C to finish",
        dir.canonicalize()?.display()
    );
    let state = json!({"id":dir,"microphone":mode=="mic","scope":if scope[0]=="--pick"{scope[1]}else{&scope[0][2..]}});
    println!("{state}");
    std::io::stdout().flush()?;
    let mut waiting = None;
    while !STOP.load(Ordering::Relaxed) {
        if child.try_wait()?.is_some() {
            break;
        }
        let mut peer = match server.accept() {
            Ok((peer, _)) => peer,
            Err(e) if e.kind() == ErrorKind::WouldBlock => {
                std::thread::sleep(Duration::from_millis(30));
                continue;
            }
            Err(e) => return Err(e.into()),
        };
        peer.set_read_timeout(Some(Duration::from_millis(500)))?;
        peer.set_write_timeout(Some(Duration::from_millis(500)))?;
        let mut data = Vec::new();
        if (&peer).take(LIMIT + 1).read_to_end(&mut data).is_err() || data.len() > LIMIT as usize {
            continue;
        }
        let Ok(mut event) = serde_json::from_slice::<Value>(&data) else {
            continue;
        };
        if event == "status" {
            let mut status = state.clone();
            status["elapsedMs"] = timeline::elapsed(start, now()?).into();
            let _ = write!(peer, "{status}");
            continue;
        }
        if let Some(id) = event.get("session")
            && id.as_str() != dir.to_str()
        {
            let _ = write!(peer, "{}", json!({"error":"Session mismatch"}));
            continue;
        }
        if event == "stop" || event["stop"] == true {
            waiting = Some(peer);
            break;
        }
        if !event["kind"].is_string() {
            continue;
        }
        event["ms"] = timeline::elapsed(start, now()?).into();
        writeln!(log, "{event}")?;
        log.sync_data()?;
        let _ = write!(peer, "{event}");
    }
    drop(server);
    drop(child.stdin.take());
    let done = output.next();
    let status = child.wait()?;
    let _ = fs::remove_file(SOCKET);
    ensure!(status.success(), "Capture failed. Partial files retained");
    let done = done.context("No completion receipt")??;
    let fields = done.split_whitespace().collect::<Vec<_>>();
    ensure!(
        fields.len() == 3 && fields[0] == "done",
        "Invalid completion receipt"
    );
    let ms = fields[1].parse::<u64>()?;
    let dropped = fields[2].parse::<u64>()?;
    let summary = archive::publish(&dir, &partial, ms, dropped, mode)?;
    if let Some(mut peer) = waiting {
        let _ = write!(peer, "{summary}");
    }
    println!("{summary}");
    Ok(())
}
