mod activity;
mod archive;
mod evidence;
mod policy;
mod review;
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
                scope = Some([*flag, *value]);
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
        ["home"] => {
            fs::create_dir_all(&root)?;
            println!("{}", json!({"home":root.canonicalize()?}));
            Ok(())
        }
        ["menu"] => {
            let exe = env::current_exe()?.canonicalize()?;
            let app = exe
                .ancestors()
                .nth(3)
                .filter(|p| p.extension().is_some_and(|s| s == "app"))
                .context("Run spka from the installed app bundle")?;
            ensure!(
                Command::new("/usr/bin/open").arg(app).status()?.success(),
                "Cannot open menu"
            );
            Ok(())
        }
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
        ["stop", id] => send(json!({"session":id,"stop":true})),
        ["event", id, kind, data] => {
            send(json!({"session":id,"kind":kind,"data":serde_json::from_str::<Value>(data)?}))
        }
        ["status"] => send(json!(args[0])),
        ["latest"] => {
            println!("{}", json!({"latest":archive::latest(&root)?}));
            Ok(())
        }
        ["recent"] => archive::recent(&root),
        ["recover", id, dest] => review::recover(&root, id, dest.as_ref()),
        ["list"] => archive::list(&root),
        ["inspect", id] => {
            println!("{}", review::inspect(&root, id)?);
            Ok(())
        }
        ["events", id, from, to] => {
            review::events(&root, id, review::time(from)?, review::time(to)?)
        }
        ["moments", id] | ["moments", id, _, _] => evidence::moments(&root, id, &args[2..]),
        ["timeline", id] => evidence::timeline(&root, id),
        ["around", id, at] => evidence::around(&root, id, review::time(at)?),
        ["compare", before, after] | ["compare", before, after, _, _] => {
            evidence::compare(&root, before, after, &args[3..])
        }
        ["events", id] => review::events(&root, id, 0, u64::MAX),
        ["overview", id, rest @ ..] if rest.len() <= 1 => {
            review::overview(&root, id, rest.first().copied())
        }
        [
            kind @ ("audio" | "clip" | "video" | "silent"),
            id,
            from,
            to,
            dest,
            options @ ..,
        ] => review::export(
            &root,
            id,
            kind,
            review::time(from)?,
            review::time(to)?,
            dest.as_ref(),
            match options {
                [] => None,
                ["--mask", rect] if matches!(*kind, "video" | "silent") => Some(*rect),
                _ => bail!("Expected --mask x,y,width,height on video or silent"),
            },
        ),
        ["frame", id, ms, dest] => {
            let ms = review::time(ms)?;
            let summary = review::inspect(&root, id)?;
            ensure!(
                ms < summary["durationMs"].as_u64().context("Invalid duration")?,
                "Outside recording"
            );
            ensure!(
                native()?
                    .arg("frame")
                    .arg(summary["video"].as_str().unwrap())
                    .arg(ms.to_string())
                    .arg(dest)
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
spka status | event ID KIND JSON | stop ID
spka menu | home | actions [on|off] | latest | list | inspect ID|latest
spka overview ID|latest [SHEET.png] | events ID|latest [START END]
spka frame ID|latest TIME FILE.png | audio ID|latest START END FILE.wav
spka clip INPUT START END NEW_FOLDER
spka video|silent INPUT START END FILE.mp4 [--mask x,y,width,height]
     Normalized rectangle from top left. Video includes sound, silent excludes it. Both omit events.
spka recent | recover ID NEW_FILE.mp4
spka moments INPUT [START END] | around INPUT TIME | compare BEFORE AFTER [TIME_BEFORE TIME_AFTER]
     Review commands also accept local .mp4 or .mov files in place of IDs.
     Times in milliseconds or M:SS.mmm. End is exclusive."
            );
            Ok(())
        }
        _ => bail!("See spka --help"),
    }
}
