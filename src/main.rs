mod timeline;
use anyhow::{Context, Result, bail, ensure};
use serde_json::{Value, json};
use std::{
    env,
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

fn native() -> Result<Command> {
    Ok(Command::new(
        env::current_exe()?.with_file_name("spka-capture"),
    ))
}

fn request(value: Value) -> Result<()> {
    let data = value.to_string();
    ensure!(data.len() <= LIMIT as usize, "Marker too large");
    let mut client = UnixStream::connect(SOCKET).context("No active recording")?;
    client.write_all(data.as_bytes())?;
    client.shutdown(Shutdown::Write)?;
    let mut reply = String::new();
    client.read_to_string(&mut reply)?;
    ensure!(!reply.is_empty(), "Recording did not acknowledge request");
    println!("{reply}");
    Ok(())
}

fn record(mode: &str) -> Result<()> {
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
    let mut child = native()?
        .arg("capture")
        .arg(&partial)
        .arg(mode)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()?;
    let mut output = BufReader::new(child.stdout.take().unwrap()).lines();
    let ready = output.next().context("Capture did not start")??;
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
    let mut waiting = None;
    while !STOP.load(Ordering::Relaxed) {
        ensure!(child.try_wait()?.is_none(), "Capture interrupted");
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
        if event == "stop" {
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
    let media = File::open(&partial)?;
    media.sync_all()?;
    let bytes = media.metadata()?.len();
    ensure!(ms > 0 && bytes > 0, "Empty recording");
    let summary = json!({"id":dir,"durationMs":ms,"droppedVideo":dropped,"bytes":bytes,"microphone":mode=="mic"});
    let temp = dir.join(".manifest");
    let mut file = File::create_new(&temp)?;
    writeln!(file, "{summary}")?;
    file.sync_all()?;
    fs::rename(partial, dir.join("recording.mov"))?;
    fs::rename(temp, dir.join("manifest.json"))?;
    if let Some(mut peer) = waiting {
        let _ = write!(peer, "{summary}");
    }
    println!("{summary}");
    Ok(())
}

fn main() -> Result<()> {
    unsafe {
        libc::umask(0o077);
    }
    let args: Vec<_> = env::args().skip(1).collect();
    let args: Vec<_> = args.iter().map(String::as_str).collect();
    let root = match env::var_os("SPKA_HOME") {
        Some(p) => PathBuf::from(p),
        None => PathBuf::from(env::var_os("HOME").context("HOME missing")?).join("Movies/spkaloud"),
    };
    match args.as_slice() {
        ["start"] | ["start", "--screen-only"] => {
            fs::create_dir_all(&root)?;
            env::set_current_dir(root)?;
            record(if args.len() == 1 { "mic" } else { "silent" })
        }
        ["mark", text] | ["event", text, _] => {
            env::set_current_dir(root)?;
            request(if args.len() == 2 {
                json!({"kind":"mark","text":text})
            } else {
                json!({"kind":text,"data":serde_json::from_str::<Value>(args[2])?})
            })
        }
        ["stop"] => {
            env::set_current_dir(root)?;
            request(json!("stop"))
        }
        ["list"] => {
            if !root.try_exists()? {
                return Ok(());
            }
            let mut dirs = fs::read_dir(root)?.collect::<std::io::Result<Vec<_>>>()?;
            dirs.sort_by_key(|e| e.file_name());
            for d in dirs {
                if d.file_name().to_string_lossy().parse::<u64>().is_ok() {
                    let p = d.path().join("manifest.json");
                    if p.exists() {
                        print!("{}", fs::read_to_string(p)?)
                    } else {
                        println!(
                            "{}",
                            json!({"id":d.file_name().to_string_lossy(),"incomplete":true})
                        );
                    }
                }
            }
            Ok(())
        }
        ["frame", id, ms, dest] => {
            let dir = root.join(id.parse::<u64>()?.to_string());
            let summary: Value = serde_json::from_reader(File::open(dir.join("manifest.json"))?)?;
            ensure!(
                ms.parse::<u64>()? < summary["durationMs"].as_u64().context("Invalid duration")?,
                "Outside recording"
            );
            ensure!(
                native()?
                    .arg("frame")
                    .arg(dir.join("recording.mov"))
                    .args([ms, dest])
                    .status()?
                    .success(),
                "Frame extraction failed"
            );
            Ok(())
        }
        [] | ["--help"] => {
            println!(
                "spka start [--screen-only] | mark TEXT | event KIND JSON | stop | list | frame ID MS FILE.png"
            );
            Ok(())
        }
        _ => bail!("See spka --help"),
    }
}
