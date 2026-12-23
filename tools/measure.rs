use std::{
    fs,
    io::{BufRead, BufReader},
    process::{Command, Stdio},
    time::Instant,
};

fn main() {
    let root = fs::canonicalize("target").unwrap();
    let dir = root.join(format!("measure-{}", std::process::id()));
    fs::create_dir(&dir).unwrap();
    let cli = || {
        let mut command = Command::new(root.join("test/spka"));
        command
            .env("SPKA_TEST_OWNER", std::process::id().to_string())
            .env("SPKA_HOME", &dir)
            .env("FIXTURE", root.join("input.mov"));
        command
    };
    let mut owner = cli()
        .args(["start", "--app", "org.example.synthetic"])
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut lines = BufReader::new(owner.stdout.take().unwrap()).lines();
    assert!(lines.next().unwrap().unwrap().contains("elapsedMs"));
    let session = fs::read_dir(&dir)
        .unwrap()
        .flatten()
        .find(|entry| entry.path().is_dir())
        .unwrap()
        .file_name();
    let id = session.to_str().unwrap();
    for args in [
        &["status"][..],
        &["event", id, "view", r#"{"id":"intro"}"#][..],
    ] {
        let mut us = Vec::new();
        for _ in 0..50 {
            let start = Instant::now();
            let reply = cli().args(args).output().unwrap();
            assert!(reply.status.success());
            us.push(start.elapsed().as_micros());
        }
        us.sort_unstable();
        println!(
            "{} (50 calls) median {} µs, p95 {} µs",
            args[0],
            (us[24] + us[25]) / 2,
            us[47]
        );
    }
    assert!(cli().args(["stop", id]).status().unwrap().success());
    assert!(owner.wait().unwrap().success());
    fs::remove_dir_all(dir).unwrap();
}
