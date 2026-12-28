use anyhow::{Context, Result, ensure};
use serde_json::Value;

pub const EXPLICIT_TIMES: &str = "explicit times";
pub const ALIGNMENT_EVENT: &str = "event";
pub const ALIGNMENT_EXPLICIT_TIMES: &str = "explicit-times";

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
    fn read(
        dir: &'static str,
        label: &'static str,
        evidence: &'a Value,
        delay: Option<u64>,
    ) -> Result<Self> {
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
        let later = delay
            .map(|ms| {
                let time = at.checked_add(ms).context("Invalid comparison offset")?;
                ensure!(ms > 0 && frames.contains(&time), "Missing aligned frame");
                Ok::<_, anyhow::Error>(time)
            })
            .transpose()?;
        Ok(Self {
            dir,
            label,
            evidence,
            at,
            frames,
            later,
        })
    }

    fn picture(&self, name: &str, caption: &str, language: Language, lazy: bool) -> String {
        let Self { dir, label, .. } = self;
        let enlarge = language.text("Enlarge", "확대");
        let close = language.text("Close", "닫기");
        let id = format!("{dir}-{name}");
        let loading = if lazy { " loading=\"lazy\"" } else { "" };
        format!(
            r#"<button class="preview" popovertarget="{id}" aria-haspopup="dialog" aria-label="{enlarge} · {label} · {caption}"><img{loading} src="{dir}/{name}" alt="{label} · {caption}"></button>
<div class="viewer" id="{id}" popover role="dialog" aria-label="{label} · {caption}">
<div class="pan" tabindex="0" autofocus role="region" aria-label="{label} · {caption}"><img loading="lazy" src="{dir}/{name}" alt="{label} · {caption}"></div>
<div class="bar"><strong>{label}</strong><span>{caption}</span><button popovertarget="{id}" popovertargetaction="hide">{close}</button></div>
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
        let image = self.picture(&format!("{ms}.png"), &caption, language, false);
        let Self { dir, label, .. } = self;
        format!(
            r#"<figure class="{kind}" data-side="{dir}"><figcaption><strong>{label}</strong><span>{caption}</span></figcaption>{image}</figure>"#
        )
    }

    fn audio(&self, language: Language) -> Result<String> {
        let Self {
            dir,
            label,
            evidence,
            ..
        } = self;
        let mut gaps = String::new();
        for (key, title) in [
            (
                "paddedMs",
                language.text("Missing audio samples", "오디오 누락"),
            ),
            (
                "captureGapsMs",
                language.text("Recording gaps", "녹음 중 누락"),
            ),
        ] {
            let Some(ranges) = evidence[key].as_array().filter(|r| !r.is_empty()) else {
                continue;
            };
            let mut times = Vec::new();
            for range in ranges {
                let lo = position(range[0].as_u64().context("Missing gap start")?);
                let hi = position(range[1].as_u64().context("Missing gap end")?);
                times.push(format!("{lo} – {hi}"));
            }
            let spans = times.join(", ");
            if times.len() > 3 {
                gaps.push_str(&format!(
                    "<details><summary>{title} ({})</summary><p>{spans}</p></details>",
                    times.len()
                ));
            } else {
                gaps.push_str(&format!("<p><strong>{title}</strong> · {spans}</p>"));
            }
        }
        if evidence["recordingGapLocationUnknown"] == true {
            let warning = language.text(
                "Recording gap at an unknown time",
                "녹음 중 일부 누락 · 시각 불명",
            );
            gaps.push_str(&format!("<p>{warning}</p>"));
        }
        let (timing, player) = if evidence["audio"].is_string() {
            let from = evidence["fromMs"]
                .as_u64()
                .context("Missing comparison start")?;
            let to = evidence["toMs"]
                .as_u64()
                .context("Missing comparison end")?;
            let mut cues = String::new();
            for (kind, ms) in [("at", Some(self.at)), ("later", self.later)] {
                let Some(ms) = ms else { continue };
                ensure!(
                    crate::policy::in_interval(ms, from, to),
                    "Frame outside audio clip"
                );
                let time = position(crate::policy::offset(ms, from));
                let cue = match language {
                    Language::English => format!("Frame at {time} in clip"),
                    Language::Korean => format!("이 화면은 재생 {time} 지점"),
                };
                cues.push_str(&format!(r#"<span class="{kind}">{cue}</span>"#));
            }
            let audio = language.text("Audio", "소리");
            let source = language.text("Source", "원본");
            let range = format!("{} – {}", position(from), position(to));
            (
                format!(r#"<span class="cue">{cues}</span><span>{source} {range}</span>"#),
                format!(
                    r#"<audio aria-label="{label} · {audio}" aria-describedby="{dir}-timing" controls preload="metadata" src="{dir}/voice.wav"></audio>"#
                ),
            )
        } else {
            if gaps.is_empty() {
                gaps.push_str(language.text("Audio not included", "오디오 미포함"));
            }
            (String::new(), String::new())
        };
        Ok(format!(
            r#"<div class="clip"><div id="{dir}-timing"><div class="timing"><strong>{label}</strong>{timing}</div>{gaps}</div>{player}</div>"#
        ))
    }

    fn details(&self, language: Language, revision: &str) -> Result<String> {
        let Self {
            dir,
            label,
            evidence,
            ..
        } = self;
        let mut more = String::new();
        for &ms in &self.frames {
            if ms == self.at || Some(ms) == self.later {
                continue;
            }
            let time = position(ms);
            let image = self.picture(&format!("{ms}.png"), &time, language, true);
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
                let image = self.picture(&format!("region-{index}.png"), &caption, language, true);
                more.push_str(&format!(
                    r#"<figure>{image}<figcaption>{caption}</figcaption></figure>"#
                ));
            }
        }
        let data = language.text("Recording data (JSON)", "녹화 정보 (JSON)");
        let source = language.text("Input revision", "녹화 식별값");
        let revision = escape_html(revision);
        Ok(format!(
            r#"<section><strong>{label}</strong><div class="more">{more}</div><a href="{dir}/evidence.json">{data}</a><p>{source} <code>{revision}</code></p></section>"#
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

pub fn page(before: &Value, after: &Value, report: &Value) -> Result<String> {
    let locale = ["LC_ALL", "LC_MESSAGES", "LANG"]
        .iter()
        .filter_map(|key| std::env::var(key).ok())
        .find(|s| !s.is_empty())
        .unwrap_or_default();
    let language = match locale.split(['_', '-', '.']).next() {
        Some("ko") => Language::Korean,
        _ => Language::English,
    };
    render(before, after, report, language)
}

fn render(before: &Value, after: &Value, report: &Value, language: Language) -> Result<String> {
    let text = |en, ko| language.text(en, ko);
    let delay = report["laterOffsetMs"].as_u64();
    let recordings = [
        Recording::read("before", text("Before", "수정 전"), before, delay)?,
        Recording::read("after", text("After", "수정 후"), after, delay)?,
    ];
    let alignment = report["alignment"].as_str().context("Missing alignment")?;
    let first = report["beforeRevision"]
        .as_str()
        .context("Missing before revision")?;
    let second = report["afterRevision"]
        .as_str()
        .context("Missing after revision")?;
    let explicit = match report.get("alignmentMode") {
        None => alignment == EXPLICIT_TIMES,
        Some(mode) if mode == ALIGNMENT_EVENT => false,
        Some(mode) if mode == ALIGNMENT_EXPLICIT_TIMES => true,
        _ => anyhow::bail!("Unknown comparison alignment mode"),
    };
    let basis = if explicit {
        String::new()
    } else {
        format!("<bdi>{}</bdi> · ", escape_html(alignment))
    };
    let guidance = if first != second {
        text(
            "Check each recording at the selected time.",
            "각 녹화에서 해당 시점의 화면을 확인하세요.",
        )
    } else if recordings[0].at == recordings[1].at {
        text(
            "Both sides show the same recording at the same time.",
            "양쪽 모두 같은 녹화의 같은 시점입니다.",
        )
    } else {
        text(
            "Both sides show different times in one recording.",
            "같은 녹화에서 두 시점을 비교하고 있습니다.",
        )
    };
    let controls = if delay.is_some() {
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
    let has_audio = recordings
        .iter()
        .any(|r| r.evidence["audio"].is_string() || r.evidence["paddedMs"].is_array());
    let mut clips = String::new();
    for (recording, revision) in recordings.into_iter().zip([first, second]) {
        frames.push_str(&recording.frame(recording.at, language));
        if let Some(later) = recording.later {
            frames.push_str(&recording.frame(later, language));
        }
        if has_audio {
            clips.push_str(&recording.audio(language)?);
        }
        context.push_str(&recording.details(language, revision)?);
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
<p>{basis}{guidance}</p>
<div class="pair frames">{frames}{clips}</div>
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
        let before = read("before/evidence.json")?;
        let after = read("after/evidence.json")?;
        assert_eq!(pair["beforeMs"], before["ms"]);
        assert_eq!(pair["afterMs"], after["ms"]);
        let event = pair["alignment"].as_str().context("Missing demo event")?;
        for (file, language) in [
            ("comparison.html", Language::English),
            ("comparison.ko.html", Language::Korean),
        ] {
            let page = render(&before, &after, &pair, language)?;
            ensure!(
                std::fs::read_to_string(root.join(file))? == page,
                "{file} is stale. Run make site-assets"
            );
            assert!(page.contains(event));
            assert!(page.contains("Input revision") || page.contains("녹화 식별값"));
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
        let mut report =
            json!({"beforeRevision":"<one>","afterRevision":"two","alignment":"<tag> & text"});
        let page = render(&first, &last, &report, Language::English).unwrap();
        assert!(page.contains("&lt;one&gt;"));
        assert!(page.contains("&lt;tag&gt; &amp; text"));
        assert!(!page.contains("<fieldset"));
        assert!(!page.contains("<script"));
        assert_eq!(page.matches("class=\"at\"").count(), 2);
        assert_eq!(
            page.matches(r#"<img loading="lazy" src="before/1999.png""#)
                .count(),
            2
        );
        assert!(
            page.contains(r#"<img loading="lazy" src="before/1708.png" alt="Before · 00:01.708">"#)
        );
        assert!(page.contains(r#"<img src="before/1958.png" alt="Before · Position 00:01.958">"#));
        assert_eq!(page.matches("id=\"before-1999.png\" popover").count(), 1);
        assert_eq!(page.matches("popovertarget=\"before-1999.png\"").count(), 2);
        assert!(!page.contains("class=\"later\""));
        let mut held =
            json!({"fromMs":0, "toMs":6000, "ms":1000, "frames":["0.png","1000.png","5000.png"]});
        report["alignment"] = EXPLICIT_TIMES.into();
        report["afterRevision"] = report["beforeRevision"].clone();
        report["laterOffsetMs"] = json!(41);
        assert!(render(&first, &held, &report, Language::Korean).is_err());
        held["frames"] = json!(["0.png", "1000.png", "1041.png", "5000.png"]);
        let page = render(&first, &held, &report, Language::Korean).unwrap();
        assert!(page.contains("같은 녹화에서 두 시점"));
        assert!(
            render(&first, &first, &report, Language::English)
                .unwrap()
                .contains("same recording at the same time")
        );
        assert!(page.contains(r#"id="at" checked>선택한 시점"#));
        assert!(page.contains(r#"id="later">이후 화면"#));
        assert!(!page.contains("공통 동작"));
        assert!(page.contains("+0.041초 · 녹화 시점 00:01.999</span>"));
        assert!(page.contains("+0.041초 · 녹화 시점 00:01.041</span>"));
        assert!(page.contains(r#"<img loading="lazy" src="after/5000.png""#));
        assert_eq!(page.matches("class=\"later\"").count(), 2);
        assert!(!page.contains("1958 ms"));
    }

    #[test]
    fn each_audio_cue_uses_the_visible_frame_and_its_own_clip_start() {
        let mut before = json!({"fromMs":0,"toMs":401,"ms":100,"frames":["100.png","400.png"],"audio":"voice.wav"});
        let after = json!({"fromMs":43500,"toMs":46500,"ms":45000,"frames":["45000.png","45300.png"],"audio":"voice.wav"});
        let report = json!({"beforeRevision":"one","afterRevision":"two","alignment":"click","laterOffsetMs":300});
        let page = render(&before, &after, &report, Language::English).unwrap();
        for (kind, time) in [
            ("at", "00:00.100"),
            ("later", "00:00.400"),
            ("at", "00:01.500"),
            ("later", "00:01.800"),
        ] {
            assert!(page.contains(&format!(
                r#"<span class="{kind}">Frame at {time} in clip</span>"#
            )));
        }
        before["toMs"] = json!(400);
        assert!(render(&before, &after, &report, Language::English).is_err());
        before["toMs"] = json!(401);
        before["fromMs"] = json!(101);
        assert!(render(&before, &after, &report, Language::English).is_err());
    }

    #[test]
    fn event_named_like_explicit_times_keeps_event_guidance() {
        let recording =
            json!({"fromMs":0,"toMs":2000,"ms":1000,"frames":["900.png","1000.png","1100.png"]});
        let report = json!({"beforeRevision":"one","afterRevision":"two","alignment":EXPLICIT_TIMES,"alignmentMode":ALIGNMENT_EVENT,"laterOffsetMs":100});
        let page = render(&recording, &recording, &report, Language::English).unwrap();
        assert!(page.contains("At the action"));
        assert!(page.contains("<bdi>explicit times</bdi>"));
        assert!(!page.contains("Selected moment"));
    }
}
