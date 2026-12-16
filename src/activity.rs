use serde_json::{Value, json};

pub fn decode(line: &str, mode: &str) -> Option<Value> {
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
}
