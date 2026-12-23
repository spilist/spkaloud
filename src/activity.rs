use serde_json::{Value, json};

pub fn decode(line: &str, mode: &str) -> Option<Value> {
    if let Some(message) = line.strip_prefix("annotation ") {
        let note: Value = serde_json::from_str(message).ok()?;
        let ms = note["ms"].as_u64()?;
        let marked = note["markedMs"]
            .as_u64()
            .filter(|t| *t >= ms && crate::policy::rewind_note(*t) <= ms)?;
        let until = note["untilMs"].as_u64().filter(|t| *t >= marked)?;
        let text = note["text"].as_str()?;
        let rect: [u64; 4] = serde_json::from_value(note["rect"].clone()).ok()?;
        let [x, y, w, h] = rect;
        if text.len() > 4096
            || !crate::policy::valid_window(x, x.checked_add(w)?, 10000)
            || !crate::policy::valid_window(y, y.checked_add(h)?, 10000)
        {
            return None;
        }
        return Some(
            json!({"kind":"annotation","ms":ms,"markedMs":marked,"untilMs":until,"rect":rect.map(|v|v as f64 / 10000.0),"text":text}),
        );
    }
    if !matches!(mode, "pointer" | "commands") {
        return None;
    }
    let number = |s: &str| s.parse::<u16>().ok().filter(|&v| v <= 10000);
    let words = line.split_ascii_whitespace().collect::<Vec<_>>();
    match words.as_slice() {
        [
            kind @ ("move" | "drag" | "click" | "doubleClick" | "rightClick" | "release"),
            x,
            y,
        ] => Some(
            json!({"kind":kind,"x":f64::from(number(x)?)/10000.0,"y":f64::from(number(y)?)/10000.0}),
        ),
        ["scroll", x, y, dx, dy] => Some(
            json!({"kind":"scroll","x":f64::from(number(x)?)/10000.0,"y":f64::from(number(y)?)/10000.0,
                        "dx":dx.parse::<i32>().ok()?,"dy":dy.parse::<i32>().ok()?}),
        ),
        ["typing"] if mode == "commands" => Some(json!({"kind":"typing"})),
        [
            "command",
            action @ ("undo" | "redo" | "save" | "find" | "selectAll" | "copy" | "paste" | "cut"
            | "left" | "right" | "up" | "down" | "escape" | "enter" | "delete" | "tab"),
        ] if mode == "commands" => Some(json!({"kind":"command","action":action})),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn only_known_shapes_cross_the_capture_boundary() {
        assert_eq!(
            decode(
                r#"annotation {"ms":3,"markedMs":20,"untilMs":45,"rect":[0,20,5000,10],"text":"","other":"secret"}"#,
                "off"
            ),
            Some(
                json!({"kind":"annotation","ms":3,"markedMs":20,"untilMs":45,"rect":[0.0,0.002,0.5,0.001],"text":""})
            )
        );
        assert!(
            decode(
                r#"annotation {"ms":3,"markedMs":20,"untilMs":45,"rect":[1,20,10000,10],"text":""}"#,
                "commands"
            )
            .is_none()
        );
        assert!(decode("click 5 5", "off").is_none());
        assert!(decode("typing", "pointer").is_none());
        assert!(decode("command undo", "pointer").is_none());
        for value in [
            "typing text",
            "command A",
            "click 21 10001",
            "move -1 1",
            "command paste secret",
            "clipboard",
        ] {
            assert!(decode(value, "commands").is_none());
        }
        assert_eq!(
            decode("scroll 2500 5000 -3 12", "pointer"),
            Some(json!({"kind":"scroll","x":0.25,"y":0.5,"dx":-3,"dy":12}))
        );
    }

    #[test]
    fn a_note_needs_a_recent_frame_ordered_times_a_box_in_the_image_and_short_text() {
        let accepted = |[ms, marked, until]: [u64; 3], rect: Value, text: &str| {
            let note = json!({"ms":ms,"markedMs":marked,"untilMs":until,"rect":rect,"text":text});
            decode(&format!("annotation {note}"), "off").is_some()
        };
        let whole = json!([0, 0, 10000, 10000]);
        assert!(accepted([1000, 6000, 6000], whole.clone(), ""));
        for times in [[999, 6000, 6000], [6001, 6000, 6001], [6000, 6000, 5999]] {
            assert!(!accepted(times, whole.clone(), ""), "{times:?}");
        }
        assert!(accepted([0; 3], whole.clone(), &"a".repeat(4096)));
        assert!(!accepted([0; 3], whole, &"a".repeat(4097)));
        for rect in [
            json!([0, 0, 0, 1]),
            json!([0, 0, 1, 0]),
            json!([1, 0, 10000, 1]),
            json!([0, 1, 1, 10000]),
            json!([u64::MAX, 0, 1, 1]),
            json!([-1, 0, 1, 1]),
            json!([0, 0, 1]),
            json!([0, 0, 0.5, 1]),
        ] {
            assert!(!accepted([0; 3], rect.clone(), ""), "{rect}");
        }
    }
}
