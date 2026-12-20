#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CLI="${SPKA_CLI:-$ROOT/target/build/spkaloud.app/Contents/MacOS/spka}"
if [[ ! -x "$CLI" ]]; then
    CLI="$ROOT/target/release/spka"
fi
if [[ ! -x "$CLI" ]]; then
    echo "Build spka first (make bundle)" >&2
    exit 1
fi

ASSETS="$ROOT/site/assets"
MEDIA="$ASSETS/media"
DEMO="$ASSETS/demo"
TMP="$(mktemp -d "$ROOT/target/site-assets.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

rm -rf "$MEDIA" "$DEMO"
mkdir -p "$MEDIA" "$DEMO"

export SPKA_HOME="$ROOT/docs/sample"

"$CLI" inspect latest > "$TMP/inspect.json"
"$CLI" moments latest > "$TMP/moments.json"
"$CLI" around latest 1958 > "$TMP/around.json"
"$CLI" events latest 1800 2200 > "$TMP/events.jsonl"
"$CLI" overview latest "$DEMO/overview.png" > "$TMP/overview.json"
"$CLI" frame latest 1800 "$DEMO/before-1800.png"
"$CLI" frame latest 2200 "$DEMO/after-2200.png"
"$CLI" clip latest 1550 2000 "$TMP/cut" > "$TMP/clip.json"
"$CLI" compare latest latest 1958 2200 --out "$DEMO/compare" > "$TMP/compare.json"

grep -q '"id":"2026-12-17-06-04-46-633"' "$TMP/inspect.json"
grep -q '"closePreview"' "$TMP/events.jsonl"
grep -q 'src="before/1958.png"' "$DEMO/compare/comparison.html"
grep -q 'src="after/2200.png"' "$DEMO/compare/comparison.html"
grep -q 'Excerpt window: 458–3458 ms' "$DEMO/compare/comparison.html"
if grep -Fq "$ROOT" "$DEMO/compare/comparison.html"; then
    echo "Unexpected absolute path leaked into comparison.html" >&2
    exit 1
fi

python3 - "$TMP" "$DEMO/summary.json" "$ROOT" <<'PYTHON'
import json, pathlib, sys
tmp = pathlib.Path(sys.argv[1])
out = pathlib.Path(sys.argv[2])
root = sys.argv[3]
def scrub(value):
    if isinstance(value, str):
        return value.replace(root, ".")
    if isinstance(value, list):
        return [scrub(v) for v in value]
    if isinstance(value, dict):
        return {k: scrub(v) for k, v in value.items()}
    return value
summary = {
    "inspect": scrub(json.loads((tmp / "inspect.json").read_text())),
    "moments": scrub(json.loads((tmp / "moments.json").read_text())),
    "around": scrub(json.loads((tmp / "around.json").read_text())),
    "events": [json.loads(line) for line in (tmp / "events.jsonl").read_text().splitlines() if line.strip()],
    "compare": scrub(json.loads((tmp / "compare.json").read_text())),
}
out.write_text(json.dumps(summary, indent=2) + "\n")
PYTHON

ffmpeg -nostdin -y -v error \
    -i "$ROOT/docs/sample/2026-12-17-06-04-46-633/recording.mp4" \
    -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p \
    -c:a aac -b:a 96k -movflags +faststart \
    "$MEDIA/sample-h264.mp4"

for name in guide-en.mp4 guide-ko.mp4 guide-en.png guide-ko.png permissions-en.png permissions-ko.png controls-en.png controls-ko.png review.png; do
    cp "$ROOT/docs/media/$name" "$MEDIA/$name"
done

xcrun swiftc -O -parse-as-library -target "$(uname -m)-apple-macosx15.0" \
    "$ROOT/native/Mark.swift" "$ROOT/site/scripts/RenderVideos.swift" \
    -o "$TMP/render-videos"

"$TMP/render-videos" \
    "$MEDIA" \
    "$DEMO/before-1800.png" \
    "$DEMO/after-2200.png" \
    "$DEMO/overview.png" \
    "$ROOT/docs/media/controls-en.png" \
    "$ROOT/docs/media/controls-ko.png"

ls -lh "$MEDIA"
echo "Site demo assets generated and verified."
