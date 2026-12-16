use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use std::{
    ffi::CString,
    fs::{self, File},
    io::Write,
    path::{Path, PathBuf},
};

fn timestamp(ms: u64) -> Result<String> {
    let seconds = (ms / 1000) as libc::time_t;
    let mut local = std::mem::MaybeUninit::<libc::tm>::uninit();
    let time = unsafe { libc::localtime_r(&seconds, local.as_mut_ptr()).as_ref() }
        .context("Local clock unavailable")?;
    Ok(format!(
        "{:04}-{:02}-{:02}-{:02}-{:02}-{:02}-{:03}",
        time.tm_year + 1900,
        time.tm_mon + 1,
        time.tm_mday,
        time.tm_hour,
        time.tm_min,
        time.tm_sec,
        ms % 1000
    ))
}

fn valid_id(id: &str) -> bool {
    (id.len() == 13 && id.bytes().all(|c| c.is_ascii_digit()))
        || (id.len() == 23
            && id.bytes().zip(b"0000-00-00-00-00-00-000").all(|(c, mask)| {
                if *mask == b'-' {
                    c == b'-'
                } else {
                    c.is_ascii_digit()
                }
            }))
}

pub fn name_session(pending: &Path, ms: u64) -> Result<PathBuf> {
    let name = timestamp(ms)?;
    let from = CString::new(pending.as_os_str().as_encoded_bytes())?;
    let to = CString::new(name.as_str())?;
    if unsafe { libc::renamex_np(from.as_ptr(), to.as_ptr(), libc::RENAME_EXCL) } != 0 {
        return Err(std::io::Error::last_os_error().into());
    }
    Ok(PathBuf::from(name))
}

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
    ensure!(valid_id(id), "Invalid recording ID");
    let dir = root.join(id);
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

fn ids(root: &Path) -> Result<Vec<String>> {
    let mut entries = Vec::new();
    if root.try_exists()? {
        for entry in fs::read_dir(root)? {
            let entry = entry?;
            let id = entry.file_name().to_string_lossy().into_owned();
            if valid_id(&id) && entry.file_type()?.is_dir() {
                let key = if let Ok(ms) = id.parse() {
                    timestamp(ms)?
                } else {
                    id.clone()
                };
                entries.push((key, id));
            }
        }
    }
    entries.sort_unstable();
    Ok(entries.into_iter().map(|(_, id)| id).collect())
}

pub fn latest(root: &Path) -> Result<Option<String>> {
    for id in ids(root)?.into_iter().rev() {
        if open(root, &id).is_ok() {
            return Ok(Some(id));
        }
    }
    Ok(None)
}

pub fn list(root: &Path) -> Result<()> {
    for id in ids(root)? {
        if let Ok((_, summary)) = open(root, &id) {
            println!("{summary}");
        } else {
            println!("{}", json!({"id":id,"incomplete":true}));
        }
    }
    Ok(())
}
