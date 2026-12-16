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
    ensure!(ms > 0 && bytes > 0, "Empty recording");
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
    Ok((dir, summary))
}

pub fn list(root: &Path) -> Result<()> {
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
