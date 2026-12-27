use anyhow::{Context, Result, ensure};
use serde_json::Value;

pub const EXPLICIT_TIMES: &str = "explicit times";

fn escape_html(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    for ch in text.chars() {
        match ch {
            '&' => out.push_str("&amp;"),
            '<' => out.push_str("&lt;"),
            '>' => out.push_str("&gt;"),
            '"' => out.push_str("&quot;"),
            '\'' => out.push_str("&#39;"),
            _ => out.push(ch),
        }
    }
    out
}

fn position(ms: u64) -> String {
    format!("{:02}:{:02}.{:03}", ms / 60_000, ms / 1000 % 60, ms % 1000)
}

struct Recording<'a> {
    dir: &'static str,
    label: &'static str,
    evidence: &'a Value,
    at: u64,
    frames: Vec<u64>,
    later: Option<u64>,
}

impl<'a> Recording<'a> {
    fn read(dir: &'static str, label: &'static str, evidence: &'a Value) -> Result<Self> {
        let at = evidence["ms"].as_u64().context("Missing comparison time")?;
        let mut frames = Vec::new();
        for frame in evidence["frames"]
            .as_array()
            .context("Missing comparison frames")?
        {
            let ms = frame
                .as_str()
                .and_then(|s| s.strip_suffix(".png"))
                .context("Invalid comparison frame name")?
                .parse::<u64>()?;
            frames.push(ms);
        }
        ensure!(frames.contains(&at), "Missing selected frame");
        let later = frames.iter().copied().filter(|&ms| ms > at).max();
        Ok(Self {
            dir,
            label,
            evidence,
            at,
            frames,
            later,
        })
    }

    fn picture(&self, name: &str, caption: &str, language: Language) -> String {
        let Self { dir, label, .. } = self;
        let enlarge = language.text("Enlarge", "확대");
        let close = language.text("Close", "닫기");
        let id = format!("{dir}-{name}");
        format!(
            r#"<button class="preview" popovertarget="{id}" aria-label="{enlarge} · {label} · {caption}"><img src="{dir}/{name}" alt="{label} · {caption}"></button>
<div class="viewer" id="{id}" popover>
<div class="bar"><strong>{label} · {caption}</strong><button popovertarget="{id}" popovertargetaction="hide">{close}</button></div>
<div class="pan" tabindex="0" autofocus role="region" aria-label="{label} · {caption}"><img loading="lazy" src="{dir}/{name}" alt="{label} · {caption}"></div>
</div>"#
        )
    }

    fn frame(&self, ms: u64, language: Language) -> String {
        let delta = crate::timeline::elapsed(self.at, ms);
        let (kind, offset) = if delta == 0 {
            ("at", String::new())
        } else {
            (
                "later",
                format!(
                    "+{}.{:03}{} · ",
                    delta / 1000,
                    delta % 1000,
                    language.text("s", "초")
                ),
            )
        };
        let caption = format!(
            "{offset}{} {}",
            language.text("Position", "녹화 시점"),
            position(ms)
        );
        let image = self.picture(&format!("{ms}.png"), &caption, language);
        let label = self.label;
        format!(
            r#"<figure class="{kind}"><figcaption><strong>{label}</strong><span>{caption}</span></figcaption>{image}</figure>"#
        )
    }

    fn revision(&self) -> Option<String> {
        let revision = self.evidence["source"]["inputRevision"].as_str()?;
        let short = revision.get(..12).unwrap_or(revision);
        Some(format!(
            r#"<code title="{}">{}…</code>"#,
            escape_html(revision),
            escape_html(short)
        ))
    }

    fn audio(&self, language: Language) -> Result<String> {
        let Self {
            dir,
            label,
            evidence,
            ..
        } = self;
        let from = position(
            evidence["fromMs"]
                .as_u64()
                .context("Missing comparison start")?,
        );
        let to = position(
            evidence["toMs"]
                .as_u64()
                .context("Missing comparison end")?,
        );
        let clip = if evidence["audio"].is_string() {
            let audio = language.text("Audio", "소리");
            format!(
                r#"<div class="audio"><span>{audio} <span class="range">{from} – {to}</span></span><audio aria-label="{label} · {audio}" controls preload="metadata" src="{dir}/voice.wav"></audio></div>"#
            )
        } else {
            language
                .text("Audio not included", "오디오 미포함")
                .to_owned()
        };
        Ok(format!(
            r#"<div class="clip"><strong>{label}</strong>{clip}</div>"#
        ))
    }

    fn details(&self, language: Language, paired: bool) -> Result<String> {
        let Self {
            dir,
            label,
            evidence,
            ..
        } = self;
        let mut more = String::new();
        for &ms in &self.frames {
            if ms == self.at || (paired && Some(ms) == self.later) {
                continue;
            }
            let time = position(ms);
            let image = self.picture(&format!("{ms}.png"), &time, language);
            more.push_str(&format!(
                r#"<figure>{image}<figcaption>{time}</figcaption></figure>"#
            ));
        }
        if let Some(items) = evidence["regions"].as_array() {
            for region in items {
                let index: usize = region
                    .as_str()
                    .and_then(|s| s.strip_prefix("region-")?.strip_suffix(".png"))
                    .context("Invalid comparison region name")?
                    .parse()?;
                let caption = format!("{} {index}", language.text("Marked area", "표시한 영역"));
                let image = self.picture(&format!("region-{index}.png"), &caption, language);
                more.push_str(&format!(
                    r#"<figure>{image}<figcaption>{caption}</figcaption></figure>"#
                ));
            }
        }
        let data = language.text("Recording data (JSON)", "녹화 정보 (JSON)");
        Ok(format!(
            r#"<section><strong>{label}</strong><div class="more">{more}</div><a href="{dir}/evidence.json">{data}</a></section>"#
        ))
    }
}

#[derive(Clone, Copy)]
enum Language {
    English,
    Korean,
}

impl Language {
    fn text(self, english: &'static str, korean: &'static str) -> &'static str {
        match self {
            Self::English => english,
            Self::Korean => korean,
        }
    }
}

pub fn page(before: &Value, after: &Value, alignment: &str) -> Result<String> {
    let locale = ["LC_ALL", "LC_MESSAGES", "LANG"]
        .iter()
        .filter_map(|key| std::env::var(key).ok())
        .find(|s| !s.is_empty())
        .unwrap_or_default();
    let language = match locale.split(['_', '-', '.']).next() {
        Some("ko") => Language::Korean,
        _ => Language::English,
    };
    render(before, after, alignment, language)
}

fn render(before: &Value, after: &Value, alignment: &str, language: Language) -> Result<String> {
    let text = |en, ko| language.text(en, ko);
    let recordings = [
        Recording::read("before", text("Before", "수정 전"), before)?,
        Recording::read("after", text("After", "수정 후"), after)?,
    ];
    let paired = recordings.iter().all(|recording| recording.later.is_some());
    let explicit = alignment == EXPLICIT_TIMES;
    let provenance = recordings
        .iter()
        .zip([text("Before", "수정 전"), text("After", "수정 후")])
        .filter_map(|(recording, label)| {
            recording
                .revision()
                .map(|revision| format!("<span>{label} {revision}</span>"))
        })
        .collect::<Vec<_>>();
    let provenance = (!provenance.is_empty())
        .then(|| {
            format!(
                r#"<p class="provenance" title="{}">{}</p>"#,
                text(
                    "Input revisions from the inspected recordings",
                    "검사한 녹화의 입력 revision"
                ),
                provenance.join(" · ")
            )
        })
        .unwrap_or_default();
    let event = if provenance.is_empty() {
        if explicit {
            String::new()
        } else {
            format!(
                r#"<p>{} <bdi>{}</bdi></p>"#,
                text("Shared event", "공통 동작"),
                escape_html(alignment)
            )
        }
    } else if explicit {
        format!(
            r#"<p class="alignment">{}</p>"#,
            text(
                "Selected positions · inspect both recordings independently",
                "선택한 시점 · 두 녹화를 각각 확인하세요"
            )
        )
    } else {
        format!(
            r#"<p class="alignment">{} <bdi>{}</bdi> · {}</p>"#,
            text("Reported event", "보고된 동작"),
            escape_html(alignment),
            text(
                "inspect both recordings independently",
                "두 녹화를 각각 확인하세요"
            )
        )
    };
    let controls = if paired {
        let (action, later, at_checked, later_checked) = if explicit {
            (
                text("Selected moment", "선택한 시점"),
                text("Later", "이후 화면"),
                " checked",
                "",
            )
        } else {
            (
                text("At the action", "동작 순간"),
                text("Just after", "직후 화면"),
                "",
                " checked",
            )
        };
        let legend = text("Show both recordings", "두 녹화의 비교 시점");
        format!(
            r#"<fieldset aria-label="{legend}">
<label><input type="radio" name="moment" id="at"{at_checked}>{action}</label>
<label><input type="radio" name="moment" id="later"{later_checked}>{later}</label>
</fieldset>"#
        )
    } else {
        String::new()
    };
    let mut frames = String::new();
    let mut context = String::new();
    let has_audio = recordings.iter().any(|r| r.evidence["audio"].is_string());
    let mut clips = String::new();
    for recording in recordings {
        frames.push_str(&recording.frame(recording.at, language));
        if paired && let Some(later) = recording.later {
            frames.push_str(&recording.frame(later, language));
        }
        if has_audio {
            clips.push_str(&recording.audio(language)?);
        }
        context.push_str(&recording.details(language, paired)?);
    }
    if !has_audio {
        clips = format!(
            r#"<p class="silent">{}</p>"#,
            text("Audio not included", "오디오 미포함")
        );
    }
    let more = text("Nearby frames and details", "주변 화면과 녹화 정보");
    let lang = text("en", "ko");
    let title = text("Compare recordings", "녹화 비교");
    let style = include_str!("comparison.css");
    Ok(format!(
        r#"<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src 'self'; media-src 'self'; style-src 'unsafe-inline'">
<title>{title} · spkaloud</title>
<style>{style}</style>
</head>
<body>
<header><h1>{title}</h1>{controls}</header>
<main>
{event}{provenance}<div class="pair">{frames}{clips}</div>
<details><summary>{more}</summary><div class="pair">{context}</div></details>
</main>
</body>
</html>
"#
    ))
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn published_examples_match_the_offline_report_for_the_same_evidence() -> Result<()> {
        let root = std::path::Path::new("site/assets/demo/compare");
        let read = |name: &str| -> Result<Value> {
            Ok(serde_json::from_slice(&std::fs::read(root.join(name))?)?)
        };
        let pair = read("comparison.json")?;
        let mut before = read("before/evidence.json")?;
        let mut after = read("after/evidence.json")?;
        before["source"] = json!({"inputRevision":pair["beforeRevision"]});
        after["source"] = json!({"inputRevision":pair["afterRevision"]});
        assert_eq!(pair["beforeMs"], before["ms"]);
        assert_eq!(pair["afterMs"], after["ms"]);
        let event = pair["alignment"].as_str().context("Missing demo event")?;
        for (file, language) in [
            ("comparison.html", Language::English),
            ("comparison.ko.html", Language::Korean),
        ] {
            let page = render(&before, &after, event, language)?;
            ensure!(
                std::fs::read_to_string(root.join(file))? == page,
                "{file} is stale. Run make site-assets"
            );
            assert!(page.contains("Reported event") || page.contains("보고된 동작"));
            assert!(page.contains("Input revisions") || page.contains("입력 revision"));
        }
        Ok(())
    }

    #[test]
    fn positions_are_exact_cli_seek_targets() {
        for ms in [
            0,
            999,
            1958,
            59_999,
            60_000,
            3_600_010,
            28_800_009,
            u64::MAX,
        ] {
            assert_eq!(crate::review::time(&position(ms)).unwrap(), ms);
        }
        assert_eq!(position(1958), "00:01.958");
        assert_eq!(position(3_600_010), "60:00.010");
    }

    #[test]
    fn later_frames_are_a_pair_and_missing_frames_do_not_shift_the_other_side() {
        let first = json!({"fromMs":0, "toMs":2000, "ms":1958, "frames":["1708.png","1958.png","1999.png"]});
        let last = json!({"fromMs":0, "toMs":100, "ms":99, "frames":["0.png","99.png"]});
        let page = render(&first, &last, "<tag> & text", Language::English).unwrap();
        assert!(page.contains("&lt;tag&gt; &amp; text"));
        assert!(!page.contains("<fieldset"));
        assert!(!page.contains("<script"));
        assert_eq!(page.matches("class=\"at\"").count(), 2);
        assert_eq!(page.matches("<img src=\"before/1999.png\"").count(), 1);
        assert_eq!(page.matches("id=\"before-1999.png\" popover").count(), 1);
        assert_eq!(page.matches("popovertarget=\"before-1999.png\"").count(), 2);
        assert!(!page.contains("class=\"later\""));
        let held =
            json!({"fromMs":0, "toMs":6000, "ms":1000, "frames":["0.png","1000.png","5000.png"]});
        let page = render(&first, &held, EXPLICIT_TIMES, Language::Korean).unwrap();
        assert!(page.contains(r#"id="at" checked>선택한 시점"#));
        assert!(page.contains(r#"id="later">이후 화면"#));
        assert!(!page.contains("공통 동작"));
        assert!(page.contains("+0.041초 · 녹화 시점 00:01.999</span>"));
        assert!(page.contains("+4.000초 · 녹화 시점 00:05.000</span>"));
        assert_eq!(page.matches("class=\"later\"").count(), 2);
        assert!(!page.contains("1958 ms"));
    }
}
