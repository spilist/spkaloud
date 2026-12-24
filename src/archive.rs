use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use std::{
    ffi::CString,
    fs::{self, File},
    io::{BufReader, Write},
    os::unix::fs::MetadataExt,
    path::{Path, PathBuf},
};

#[derive(Default)]
struct Revision(Sha256);

impl Revision {
    fn recording(movie: &fs::Metadata, manifest: &fs::Metadata) -> Result<Self> {
        let mut revision = Self::default();
        revision.include(movie)?;
        revision.include(manifest)?;
        Ok(revision)
    }

    fn include(&mut self, m: &fs::Metadata) -> Result<()> {
        ensure!(m.is_file(), "Expected a regular input file");
        let stamp = [
            m.dev(),
            m.ino(),
            m.len(),
            m.ctime() as u64,
            m.ctime_nsec() as u64,
            m.mtime() as u64,
            m.mtime_nsec() as u64,
        ];
        self.0.update(stamp.map(u64::to_be_bytes).as_flattened());
        Ok(())
    }

    fn finish(self) -> String {
        format!("{:x}", self.0.finalize())
    }
}

pub fn revision<'a>(files: impl IntoIterator<Item = &'a Path>) -> Result<String> {
    let mut revision = Revision::default();
    for path in files {
        revision.include(&path.symlink_metadata()?)?;
    }
    Ok(revision.finish())
}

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

pub fn valid_id(id: &str) -> bool {
    const MASK: &[u8] = b"0000-00-00-00-00-00-000";
    id.len() == MASK.len()
        && id.bytes().zip(MASK).all(|(c, &m)| match m {
            b'-' => c == m,
            _ => c.is_ascii_digit(),
        })
}

pub fn name_session(pending: &Path, ms: u64) -> Result<PathBuf> {
    let name = timestamp(ms)?;
    let path = PathBuf::from(name);
    publish_new(pending, &path)?;
    Ok(path)
}

pub fn publish_new(pending: &Path, destination: &Path) -> Result<()> {
    let from = CString::new(pending.as_os_str().as_encoded_bytes())?;
    let to = CString::new(destination.as_os_str().as_encoded_bytes())?;
    if unsafe { libc::renamex_np(from.as_ptr(), to.as_ptr(), libc::RENAME_EXCL) } != 0 {
        return Err(std::io::Error::last_os_error().into());
    }
    Ok(())
}

pub fn publish(dir: &Path, partial: &Path, log: &File, mut summary: Value) -> Result<Value> {
    let media = File::open(partial)?;
    media.sync_all()?;
    let bytes = media.metadata()?.len();
    ensure!(
        crate::policy::nonempty(summary["durationMs"].as_u64().unwrap_or(0), bytes),
        "Empty recording"
    );
    summary["bytes"] = bytes.into();
    summary["id"] = json!(dir);
    let temp = dir.join(".manifest");
    let mut file = File::create_new(&temp)?;
    writeln!(file, "{summary}")?;
    file.sync_all()?;
    fs::rename(partial, dir.join("recording.mp4"))?;
    fs::rename(temp, dir.join("manifest.json"))?;
    let mut revision = Revision::recording(&media.metadata()?, &file.metadata()?)?;
    revision.include(&log.metadata()?)?;
    summary["inputRevision"] = revision.finish().into();
    Ok(receipt(summary))
}

pub struct Recording {
    pub dir: PathBuf,
    pub summary: Value,
    pub has_events: bool,
}

pub fn open(root: &Path, id: &str) -> Result<Recording> {
    if id == "latest" {
        return latest(root)?.context("No complete recording. See spka list");
    }
    ensure!(valid_id(id), "Invalid recording ID");
    let recording = manifest(root.join(id))?;
    ensure!(recording.summary["id"] == id, "Recording ID mismatch");
    Ok(recording)
}

pub fn manifest(dir: PathBuf) -> Result<Recording> {
    let path = dir.join("manifest.json");
    let file = dir.join("recording.mp4").symlink_metadata()?;
    let metadata = path
        .symlink_metadata()
        .context("Recording missing or incomplete")?;
    let mut revision = Revision::recording(&file, &metadata)?;
    let mut summary: Value = serde_json::from_reader(BufReader::new(File::open(path)?))?;
    ensure!(
        crate::policy::complete(
            summary["durationMs"].as_u64().unwrap_or_default(),
            summary["bytes"].as_u64().unwrap_or_default(),
            file.len()
        ),
        "Recording missing or incomplete"
    );
    let events = dir
        .join("events.jsonl")
        .symlink_metadata()
        .ok()
        .filter(|log| {
            log.is_file()
                && summary["eventBytes"]
                    .as_u64()
                    .is_none_or(|n| n == log.len())
        });
    if let Some(log) = &events {
        revision.include(log)?;
    }
    summary["inputRevision"] = revision.finish().into();
    Ok(Recording {
        dir,
        summary,
        has_events: events.is_some(),
    })
}

fn ids(root: &Path) -> Result<Vec<String>> {
    let mut entries = Vec::new();
    if root.try_exists()? {
        for entry in fs::read_dir(root)? {
            let entry = entry?;
            let id = entry.file_name().to_string_lossy().into_owned();
            if valid_id(&id) && entry.file_type()?.is_dir() {
                entries.push(id);
            }
        }
    }
    entries.sort_unstable();
    Ok(entries)
}

pub fn latest(root: &Path) -> Result<Option<Recording>> {
    Ok(ids(root)?
        .into_iter()
        .rev()
        .find_map(|id| open(root, &id).ok()))
}

fn receipt(mut summary: Value) -> Value {
    if let Some(record) = summary.as_object_mut() {
        record.remove("audio");
        record.remove("changes");
        record.remove("eventBlocks");
    }
    summary
}

pub fn list(root: &Path) -> Result<()> {
    for id in ids(root)? {
        if let Ok(recording) = open(root, &id) {
            println!("{}", receipt(recording.summary));
        } else {
            println!("{}", json!({"id":id,"incomplete":true}));
        }
    }
    Ok(())
}

pub fn interrupted(root: &Path, id: &str) -> Result<PathBuf> {
    ensure!(valid_id(id), "Invalid recording ID");
    let dir = root.join(id);
    ensure!(
        dir.symlink_metadata()?.is_dir() && !dir.join("manifest.json").try_exists()?,
        "Not an interrupted recording"
    );
    for name in ["recording.partial.mp4", "recording.mp4"] {
        let path = dir.join(name);
        if path
            .symlink_metadata()
            .is_ok_and(|m| m.is_file() && m.len() > 0)
        {
            return Ok(path);
        }
    }
    anyhow::bail!("No media left to recover")
}

pub fn strongest_change(s: &Value) -> Option<u64> {
    let duration = s["durationMs"].as_u64()?;
    s["changes"]
        .as_array()?
        .iter()
        .filter_map(|row| {
            let ms = row[0].as_u64()?;
            (ms < duration).then_some((row[1].as_u64()?, std::cmp::Reverse(ms)))
        })
        .max()
        .map(|(_, ms)| ms.0)
}

pub fn recent(root: &Path) -> Result<()> {
    let rows = ids(root)?
        .into_iter()
        .rev()
        .filter_map(|id| {
            if let Ok(recording) = open(root, &id) {
                let s = recording.summary;
                let ms = s["durationMs"].as_u64()?;
                let preview = strongest_change(&s).unwrap_or(ms / 2);
                let levels = s["audio"]["seconds"].as_array().map(|samples| {
                    samples
                        .chunks(samples.len().div_ceil(32).max(1))
                        .map(|bin| bin.iter().filter_map(Value::as_i64).max())
                        .collect::<Vec<_>>()
                });
                Some(
                    json!({"id":id,"durationMs":ms,"bytes":s["bytes"],"scope":s["scope"],
                    "levels":levels,"previewMs":preview,"inputRevision":s["inputRevision"]}),
                )
            } else {
                interrupted(root, &id).ok().map(|_| json!({"id":id}))
            }
        })
        .take(6)
        .collect::<Vec<_>>();
    println!("{}", json!({"recent":rows}));
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn empty_or_resized_media_never_counts_as_a_complete_recording() {
        let dir = std::env::temp_dir().join(format!("spka-archive-{}", std::process::id()));
        fs::create_dir(&dir).unwrap();
        let partial = dir.join("recording.partial.mp4");
        let log = File::create_new(dir.join("events.jsonl")).unwrap();
        fs::write(&partial, []).unwrap();
        assert!(publish(&dir, &partial, &log, json!({"durationMs":1})).is_err());
        fs::write(&partial, b"movie").unwrap();
        for duration in [json!(0), json!(-1), json!("1"), Value::Null] {
            assert!(publish(&dir, &partial, &log, json!({"durationMs":duration})).is_err());
        }
        assert!(partial.exists() && !dir.join("manifest.json").exists());
        publish(&dir, &partial, &log, json!({"durationMs":1})).unwrap();
        assert!(manifest(dir.clone()).is_ok());
        for (duration, bytes) in [(1, 4), (1, 6), (0, 5), (1, 0)] {
            let summary = json!({"durationMs":duration,"bytes":bytes});
            fs::write(dir.join("manifest.json"), summary.to_string()).unwrap();
            assert!(manifest(dir.clone()).is_err(), "{summary}");
        }
        fs::remove_dir_all(dir).unwrap();
    }
}
