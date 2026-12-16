mod activity;
mod archive;
mod policy;
mod session;
mod timeline;
use anyhow::{Context, Result, bail, ensure};
use serde_json::{Value, json};
use std::{env, fs, path::PathBuf, process::Command};
fn native() -> Result<Command> {
    Ok(Command::new(
        env::current_exe()?
            .canonicalize()?
            .with_file_name("spka-capture"),
    ))
}

fn start(root: PathBuf, args: &[&str]) -> Result<()> {
    let mut scope = None;
    let mut mic = true;
    let mut rest = args;
    while !rest.is_empty() {
        match rest {
            ["--screen-only", tail @ ..] if mic => {
                mic = false;
                rest = tail;
            }
            [
                flag @ ("--app" | "--window" | "--display" | "--region" | "--pick"),
                value,
                tail @ ..,
            ] if scope.is_none() && !value.is_empty() && !value.starts_with("--") => {
                ensure!(
                    *flag != "--pick" || matches!(*value, "app" | "window" | "display" | "region"),
                    "Choose app, window, display or region"
                );
                scope = Some(match [*flag, *value] {
                    ["--region", "pick"] => ["--pick", "region"],
                    target => target,
                });
                rest = tail;
            }
            _ => bail!("Choose one capture target. See spka --help"),
        }
    }
    fs::create_dir_all(&root)?;
    env::set_current_dir(root)?;
    session::record(
        native()?,
        if mic { "mic" } else { "silent" },
        scope.unwrap_or(["--pick", "window"]),
    )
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
    let send = |value| {
        env::set_current_dir(&root)?;
        session::request(value)
    };
    match args.as_slice() {
        ["actions"] | ["actions", "on" | "off"] => {
            ensure!(
                native()?
                    .arg("actions")
                    .arg(args.get(1).unwrap_or(&"status"))
                    .status()?
                    .success(),
                "Unable to review interaction settings"
            );
            Ok(())
        }
        ["start", options @ ..] => start(root, options),
        ["mark", id, text] => send(json!({"session":id,"kind":"mark","text":text})),
        ["stop", id] => send(json!({"session":id,"stop":true})),
        ["mark", text] => send(json!({"kind":"mark","text":text})),
        ["event", id, kind, data] => {
            send(json!({"session":id,"kind":kind,"data":serde_json::from_str::<Value>(data)?}))
        }
        ["stop"] | ["status"] => send(json!(args[0])),
        ["latest"] => {
            println!("{}", json!({"latest":archive::latest(&root)?}));
            Ok(())
        }
        ["list"] => archive::list(&root),
        ["inspect", id] => {
            let (dir, summary) = archive::open(&root, id)?;
            println!("{summary}");
            std::io::copy(
                &mut fs::File::open(dir.join("events.jsonl"))?,
                &mut std::io::stdout(),
            )?;
            Ok(())
        }
        ["frame", id, ms, dest] => {
            let (dir, summary) = archive::open(&root, id)?;
            ensure!(
                ms.parse::<u64>()? < summary["durationMs"].as_u64().context("Invalid duration")?,
                "Outside recording"
            );
            ensure!(
                native()?
                    .arg("frame")
                    .arg(dir.join("recording.mp4"))
                    .args([ms, dest])
                    .status()?
                    .success(),
                "Frame extraction failed"
            );
            Ok(())
        }
        [] | ["--help"] => {
            println!(
                "spka start [--screen-only] [--pick app|window|display|region | --app NAME | --window ID | --display ID | --region x,y,w,h]
     Default: choose a window, microphone on. Use --display main for the whole screen.
spka status | mark [ID] TEXT | event ID KIND JSON | stop [ID]
spka actions [on|off] | latest | list | inspect ID | frame ID MS FILE.png"
            );
            Ok(())
        }
        _ => bail!("See spka --help"),
    }
}
