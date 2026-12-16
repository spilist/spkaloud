use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use std::{
    fs::{self, File},
    io::Write,
    path::{Path, PathBuf},
};

pub fn publish(
    dir: &Path,
    partial: &Path,
    ms: u64,
    dropped: u64,
    mode: &str,
    input: &str,
) -> Result<Value> {
    let media = File::open(partial)?;
    media.sync_all()?;
    let bytes = media.metadata()?.len();
    ensure!(crate::policy::nonempty(ms, bytes), "Empty recording");
    let summary = json!({"id":dir,"durationMs":ms,"droppedVideo":dropped,"input":input,"bytes":bytes,"microphone":mode=="mic"});
    let temp = dir.join(".manifest");
    let mut file = File::create_new(&temp)?;
    writeln!(file, "{summary}")?;
    file.sync_all()?;
    fs::rename(partial, dir.join("recording.mov"))?;
    fs::rename(temp, dir.join("manifest.json"))?;
    Ok(summary)
}

pub fn open(root: &Path, id: &str) -> Result<(PathBuf, Value)> {
    let dir = root.join(id.parse::<u64>()?.to_string());
    let summary: Value = serde_json::from_reader(
        File::open(dir.join("manifest.json")).context("Recording missing or incomplete")?,
    )?;
    ensure!(summary["id"] == id, "Recording ID mismatch");
    let file = dir.join("recording.mov").symlink_metadata()?;
    ensure!(
        file.is_file()
            && crate::policy::complete(
                summary["durationMs"].as_u64().unwrap_or_default(),
                summary["bytes"].as_u64().unwrap_or_default(),
                file.len()
            ),
        "Recording missing or incomplete"
    );
    Ok((dir, summary))
}

fn ids(root: &Path) -> Result<Vec<u64>> {
    let mut ids = Vec::new();
    if root.try_exists()? {
        for entry in fs::read_dir(root)? {
            let entry = entry?;
            if entry.file_type()?.is_dir()
                && let Some(id) = entry
                    .file_name()
                    .to_str()
                    .and_then(|name| name.parse().ok())
            {
                ids.push(id);
            }
        }
    }
    ids.sort_unstable();
    Ok(ids)
}

pub fn latest(root: &Path) -> Result<Option<String>> {
    for number in ids(root)?.into_iter().rev() {
        let id = number.to_string();
        if open(root, &id).is_ok() {
            return Ok(Some(id));
        }
    }
    Ok(None)
}

pub fn list(root: &Path) -> Result<()> {
    for id in ids(root)? {
        let id = id.to_string();
        if let Ok((_, summary)) = open(root, &id) {
            println!("{summary}");
        } else {
            println!("{}", json!({"id":id,"incomplete":true}));
        }
    }
    Ok(())
}
