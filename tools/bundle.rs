use std::{
    env,
    ffi::CString,
    fs,
    io::Error,
    os::unix::{ffi::OsStrExt, fs::PermissionsExt},
    path::{Path, PathBuf},
    process::{Command, Output, exit},
    thread::sleep,
    time::{Duration, Instant},
};

const RENAME_SWAP: u32 = 2;
const RENAME_EXCL: u32 = 4;
const PROGRAMS: [&str; 3] = ["spka", "spka-capture", "spkaloud"];

unsafe extern "C" {
    fn renamex_np(from: *const i8, to: *const i8, flags: u32) -> i32;
    fn signal(number: i32, handler: extern "C" fn(i32)) -> usize;
}

extern "C" fn let_the_failed_child_end_the_run(_: i32) {}

type Result<T = ()> = std::result::Result<T, String>;

struct Stage(PathBuf);

impl Stage {
    fn new(parent: &Path, name: &str) -> Result<Self> {
        fs::create_dir_all(parent).map_err(|e| format!("{}: {e}", parent.display()))?;
        let path = parent.join(format!("{name}.{}", std::process::id()));
        fs::create_dir(&path).map_err(|e| format!("{}: {e}", path.display()))?;
        Ok(Self(path))
    }
}

impl Drop for Stage {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn capture(command: &mut Command) -> Result<Output> {
    command.output().map_err(|e| format!("{command:?}: {e}"))
}

fn run(command: &mut Command) -> Result<String> {
    let output = capture(command)?;
    if output.status.success() {
        return Ok(String::from_utf8_lossy(&output.stdout).into_owned());
    }
    Err(format!(
        "{}{command:?} failed",
        String::from_utf8_lossy(&output.stderr)
    ))
}

fn plutil(file: &Path, arguments: &[&str]) -> Result {
    run(Command::new("plutil").args(arguments).arg(file)).map(drop)
}

fn verify(app: &Path) -> Result {
    run(Command::new("codesign")
        .args(["--verify", "--deep", "--strict"])
        .arg(app))
    .map(drop)
}

fn signature(part: &Path, option: &str) -> Result<String> {
    let output = capture(Command::new("codesign").arg("-d").arg(option).arg(part))?;
    if !output.status.success() {
        return Err(format!("Cannot read the signature of {}", part.display()));
    }
    Ok(String::from_utf8_lossy(&[output.stdout, output.stderr].concat()).into_owned())
}

fn identities() -> Result<Vec<String>> {
    let list =
        run(Command::new("/usr/bin/security").args(["find-identity", "-v", "-p", "codesigning"]))?;
    Ok(list.lines().map(str::to_owned).collect())
}

fn select_identity(requested: &str, lines: &[String]) -> Result<String> {
    if requested != "auto" {
        return Ok(requested.into());
    }
    let mut found = lines
        .iter()
        .filter(|line| line.contains("\"Apple Development:"))
        .filter_map(|line| line.split_whitespace().nth(1));
    match (found.next(), found.next()) {
        (None, _) => Ok("-".into()),
        (Some(identity), None) => Ok(identity.into()),
        _ => Err("Cannot select one Apple Development identity. Set SIGN_IDENTITY to a certificate fingerprint or - for ad hoc signing.".into()),
    }
}

fn can_distribute(identity: &str, lines: &[String]) -> bool {
    identity.len() == 40
        && identity.bytes().all(|byte| byte.is_ascii_hexdigit())
        && lines.iter().any(|line| {
            line.contains("\"Developer ID Application: ")
                && line
                    .split_whitespace()
                    .nth(1)
                    .is_some_and(|id| id.eq_ignore_ascii_case(identity))
        })
}

fn assemble(app: &Path, id: &str, debug: bool) -> Result {
    let contents = app.join("Contents");
    let info = contents.join("Info.plist");
    let copy = |from: &Path, to: PathBuf| {
        fs::copy(from, to).map_err(|e| format!("{}: {e}", from.display()))
    };
    for folder in ["MacOS", "Resources"] {
        fs::create_dir_all(contents.join(folder)).map_err(|e| e.to_string())?;
    }
    copy(
        Path::new("target/spkaloud.icns"),
        contents.join("Resources/spkaloud.icns"),
    )?;
    copy(Path::new("native/App.plist"), info.clone())?;
    for program in PROGRAMS {
        copy(
            &Path::new("target/release").join(program),
            contents.join("MacOS").join(program),
        )?;
    }
    plutil(&info, &["-replace", "CFBundleIdentifier", "-string", id])?;
    if id.ends_with(".dev") {
        plutil(
            &info,
            &["-insert", "CFBundleDisplayName", "-string", "spkaloud Dev"],
        )?;
    }
    if debug {
        plutil(
            &info,
            &["-insert", "LSEnvironment", "-json", r#"{"SPKA_DEBUG":"1"}"#],
        )?;
    }
    let reply = run(Command::new("target/release/spka").arg("--version"))?;
    let version = reply
        .split_whitespace()
        .nth(1)
        .ok_or("Unexpected version")?;
    let short = version.split('-').next().unwrap_or(version);
    plutil(
        &info,
        &["-insert", "CFBundleShortVersionString", "-string", short],
    )?;
    plutil(&info, &["-insert", "SpkaVersion", "-string", version])
}

fn sign(app: &Path, id: &str, identity: &str, mode: &str, entitlements: &Path) -> Result {
    eprintln!(
        "{}",
        if identity == "-" {
            "Ad hoc signing. macOS may ask for permissions again after rebuilding."
        } else {
            "Signing with a certificate. Approve codesign in Keychain if prompted."
        }
    );
    let hardened = matches!(mode, "distribution" | "hardened");
    if hardened {
        plutil(entitlements, &["-create", "xml1"])?;
        plutil(
            entitlements,
            &[
                "-insert",
                r"com\.apple\.security\.device\.audio-input",
                "-bool",
                "YES",
            ],
        )?;
    }
    let programs = app.join("Contents/MacOS");
    let session = (identity != "-").then(login_session).flatten();
    for (path, name) in [
        (programs.join("spka"), Some("cli")),
        (programs.join("spka-capture"), Some("capture")),
        (app.into(), None),
    ] {
        let mut command = Command::new("codesign");
        command.args([
            "--force",
            if mode == "distribution" {
                "--timestamp"
            } else {
                "--timestamp=none"
            },
        ]);
        if hardened {
            command
                .args(["--options", "runtime", "--entitlements"])
                .arg(entitlements);
        }
        command.args(["--sign", identity]);
        if let Some(name) = name {
            command.args(["-i", &format!("{id}.{name}")]);
        }
        command.arg(path);
        match &session {
            Some(domain) => run_in_session(domain, &command),
            None => run(&mut command).map(drop),
        }
        .map_err(|error| format!(
            "{error}\nSigning failed. The existing app was left untouched. Log in to the Mac desktop and approve codesign if Keychain asks."
        ))?;
    }
    run(Command::new(programs.join("spka")).args(["--version", "--json"])).map(drop)
}

fn login_session() -> Option<String> {
    let domain = format!("gui/{}", unsafe { libc::getuid() });
    let background = run(Command::new("launchctl").arg("managername"))
        .is_ok_and(|name| name.trim() == "Background");
    (background && run(Command::new("launchctl").args(["print", &domain])).is_ok())
        .then_some(domain)
}

fn run_in_session(domain: &str, command: &Command) -> Result {
    let stage = Stage::new(&env::temp_dir(), "spkaloud.sign")?;
    let label = format!("com.spilist.spkaloud.sign.{}", std::process::id());
    let service = format!("{domain}/{label}");
    let (job, log) = (stage.0.join("job.plist"), stage.0.join("log"));
    let folder = env::current_dir().map_err(|e| e.to_string())?;
    let arguments: Vec<_> = std::iter::once(command.get_program())
        .chain(command.get_args())
        .map(|part| part.to_string_lossy())
        .collect();
    let description = serde_json::json!({
        "Label": label,
        "ProgramArguments": arguments,
        "WorkingDirectory": folder,
        "RunAtLoad": true,
        "StandardErrorPath": log,
    });
    fs::write(&job, description.to_string()).map_err(|e| e.to_string())?;
    plutil(&job, &["-convert", "xml1"])?;
    run(Command::new("launchctl")
        .args(["bootstrap", domain])
        .arg(&job))?;
    let result = wait_for_exit(&service);
    run(Command::new("launchctl").args(["bootout", &service]))?;
    match result? {
        0 => Ok(()),
        _ => Err(format!(
            "{}{command:?} failed in the login session",
            fs::read_to_string(log).unwrap_or_default()
        )),
    }
}

fn exit_code(status: &str) -> Option<i32> {
    status
        .lines()
        .find_map(|line| line.trim().strip_prefix("last exit code = "))
        .and_then(|code| code.split(':').next()?.parse().ok())
}

fn wait_for_exit(service: &str) -> Result<i32> {
    let start = Instant::now();
    while start.elapsed() < Duration::from_secs(120) {
        if let Some(code) = exit_code(&run(Command::new("launchctl").args(["print", service]))?) {
            return Ok(code);
        }
        sleep(Duration::from_millis(50));
    }
    Err("Signing timed out. Look for a Keychain prompt on the Mac.".into())
}

fn accepts(old: &Path, new: &Path) -> bool {
    signature(old, "-r-").is_ok_and(|text| {
        text.lines()
            .find_map(|line| line.strip_prefix("designated => "))
            .is_some_and(|requirement| {
                run(Command::new("codesign")
                    .arg("--verify")
                    .arg(format!("-R={requirement}"))
                    .arg(new))
                .is_ok()
            })
    })
}

fn check_upgrade(old: &Path, new: &Path) -> Result {
    verify(old)?;
    for part in ["", "Contents/MacOS/spka", "Contents/MacOS/spka-capture"] {
        let (old, new) = if part.is_empty() {
            (old.into(), new.into())
        } else {
            (old.join(part), new.join(part))
        };
        if signature(&old, "-v")?
            .lines()
            .any(|line| line == "Signature=adhoc")
        {
            continue;
        }
        if !accepts(&old, &new) || !accepts(&new, &old) {
            return Err(format!(
                "Signing identity changed for {}. Use the original SIGN_IDENTITY or move the old app before switching.",
                old.display()
            ));
        }
    }
    Ok(())
}

fn publish(source: &Path, destination: &Path, mode: &str) -> Result {
    let executable = fs::metadata(destination.join("Contents/MacOS/spkaloud"))
        .is_ok_and(|file| file.permissions().mode() & 0o111 != 0);
    let existing = fs::symlink_metadata(destination).ok();
    if existing
        .as_ref()
        .is_some_and(|file| file.is_symlink() || !executable)
    {
        return Err(format!(
            "Unexpected bundle destination: {}",
            destination.display()
        ));
    }
    let stage = Stage::new(
        destination.parent().ok_or("Missing destination folder")?,
        ".spka",
    )?;
    let app = stage.0.join("spkaloud.app");
    run(Command::new("ditto").arg(source).arg(&app))?;
    verify(&app)?;
    if existing.is_some() {
        if capture(Command::new("diff").arg("-qr").arg(&app).arg(destination))?
            .status
            .success()
        {
            return Ok(());
        }
        if matches!(mode, "install" | "app") {
            check_upgrade(destination, &app)?;
        }
    }
    let path = |path: &Path| CString::new(path.as_os_str().as_bytes()).map_err(|e| e.to_string());
    let (from, to) = (path(&app)?, path(destination)?);
    let flags = if existing.is_some() {
        RENAME_SWAP
    } else {
        RENAME_EXCL
    };
    if unsafe { renamex_np(from.as_ptr(), to.as_ptr(), flags) } != 0 {
        return Err(format!("Cannot publish bundle: {}", Error::last_os_error()));
    }
    Ok(())
}

fn bundle(destination: &str, id: &str, requested: &str, debug: bool, mode: &str) -> Result {
    let lines = if requested == "auto" || mode == "distribution" {
        identities()?
    } else {
        Vec::new()
    };
    let identity = select_identity(requested, &lines)?;
    if mode == "distribution" && !can_distribute(&identity, &lines) {
        return Err("Distribution requires SIGN_IDENTITY set to a Developer ID Application certificate fingerprint.".into());
    }
    let stage = Stage::new(Path::new("target"), ".bundle")?;
    let app = stage.0.join("spkaloud.app");
    assemble(&app, id, debug)?;
    sign(&app, id, &identity, mode, &stage.0.join("audio.plist"))?;
    publish(&app, Path::new(destination), mode)
}

fn main() {
    for number in [1, 2, 15] {
        unsafe { signal(number, let_the_failed_child_end_the_run) };
    }
    let arguments: Vec<String> = env::args().skip(1).collect();
    let [destination, id, identity, debug, mode] = &arguments[..] else {
        eprintln!("Usage: bundle DESTINATION ID IDENTITY DEBUG MODE");
        exit(2);
    };
    if let Err(error) = bundle(destination, id, identity, debug == "1", mode) {
        eprintln!("{error}");
        exit(1);
    }
}

#[test]
fn chooses_only_one_signing_identity() {
    let line = |name: &str| format!("  1) {} \"{name}: Someone (TEAM)\"", "AB".repeat(20));
    let (development, distribution) = (line("Apple Development"), line("Developer ID Application"));
    assert_eq!(select_identity("auto", &[]).unwrap(), "-");
    assert_eq!(
        select_identity("auto", std::slice::from_ref(&distribution)).unwrap(),
        "-"
    );
    assert_eq!(
        select_identity("auto", std::slice::from_ref(&development)).unwrap(),
        "AB".repeat(20)
    );
    assert!(select_identity("auto", &[development.clone(), development.clone()]).is_err());
    assert_eq!(
        select_identity("-", &[development.clone(), development.clone()]).unwrap(),
        "-"
    );
    assert!(can_distribute(&"ab".repeat(20), &[distribution]));
    assert!(!can_distribute(&"ab".repeat(20), &[development]));
    assert!(!can_distribute("-", &[]));
}

#[test]
fn a_running_job_has_no_exit_code() {
    assert_eq!(exit_code("  last exit code = (never exited)"), None);
    assert_eq!(exit_code("  state = running"), None);
    assert_eq!(exit_code("  runs = 1\n  last exit code = 0"), Some(0));
    assert_eq!(exit_code("  last exit code = 78: EX_CONFIG"), Some(78));
}
