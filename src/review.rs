use crate::{archive, policy};
use anyhow::{Context, Result, ensure};
use serde_json::{Value, json};
use std::{
    fs::File,
    io::{BufRead, BufReader},
    path::Path,
};

#[derive(Default)]
pub struct Counts {
    pub pointer: u64,
    clicks: u64,
    drags: u64,
    commands: u64,
    host: u64,
}

impl Counts {
    pub fn record(&mut self, event: &Value, host: bool) {
        if host {
            self.host += 1;
        } else if event.get("x").is_none() {
            self.commands += 1;
        } else {
            self.pointer += 1;
            match event["kind"].as_str() {
                Some("click" | "doubleClick" | "rightClick") => self.clicks += 1,
                Some("drag") => self.drags += 1,
                _ => (),
            }
        }
    }

    pub fn summary(&self) -> Value {
        json!({"count":self.pointer+self.commands+self.host,"pointer":self.pointer,"clicks":self.clicks,
            "dragSamples":self.drags,"commandsOrTyping":self.commands,"host":self.host})
    }
}

pub fn inspect(root: &Path, id: &str) -> Result<Value> {
    let (dir, mut summary) = archive::open(root, id)?;
    let dir = dir.canonicalize()?;
    let events = dir.join("events.jsonl");
    summary["eventLog"] = Value::Null;
    let mut notes = Vec::new();
    if summary["droppedVideo"].as_u64().unwrap_or(0) > 0 {
        notes.push("droppedVideo");
    }
    if summary["microphone"] == true {
        match summary["peakDbFS"].as_i64() {
            Some(db) if db < -50 => notes.push("quietMic"),
            None => notes.push("unmeasuredMic"),
            _ => (),
        }
    }
    if summary["inputUnavailable"] == true {
        notes.push("inputUnavailable");
    }
    if !events
        .symlink_metadata()
        .is_ok_and(|m| m.is_file() && summary["eventBytes"].as_u64().is_none_or(|n| n == m.len()))
    {
        notes.push("checkEventLog");
    } else {
        summary["eventLog"] = json!(events);
        if summary["input"] != "off" && summary["events"]["pointer"] == 0 {
            notes.push("noPointerEvents");
        }
    }
    summary["video"] = json!(dir.join("recording.mp4"));
    summary["notes"] = json!(notes);
    Ok(summary)
}

pub fn events(root: &Path, id: &str, from: u64, to: u64) -> Result<()> {
    ensure!(from < to, "Expected START_MS < END_MS");
    let summary = inspect(root, id)?;
    let path = summary["eventLog"]
        .as_str()
        .context("Event log missing or changed")?;
    for line in BufReader::new(File::open(path)?).lines() {
        let row: Value = serde_json::from_str(&line?)?;
        let ms = row["ms"].as_u64().context("Invalid event time")?;
        if ms >= to {
            break;
        }
        if policy::in_interval(ms, from, to) {
            println!("{row}");
        }
    }
    Ok(())
}
