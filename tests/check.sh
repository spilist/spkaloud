set -euo pipefail
export SPKA_TEST_OWNER=$$
export FIXTURE="$PWD/target/input.mov"
export SPKA_HOME="$(mktemp -d "${TEST_HOME:-$PWD/target}/sessions.XXXXXX")"
cli=target/test/spka
ffmpeg -nostdin -y -loglevel error -f lavfi -i testsrc2=size=640x360:rate=10 -f lavfi -i sine=frequency=440:sample_rate=48000 -t 5 -c:v libx264 -c:a pcm_s16le "$FIXTURE"
python3 - "$cli" <<'PYTHON'
import json, os, pathlib, subprocess, sys, tempfile
cli = sys.argv[1]
args = [cli, "start", "--window", "123", "--stop-on-stdin-eof"]
with tempfile.TemporaryDirectory(dir="target") as folder:
    root = pathlib.Path(folder).resolve()
    os.environ["SPKA_HOME"] = str(root)
    assert json.loads(subprocess.check_output(args, stdin=subprocess.DEVNULL, timeout=5)) == {"cancelled": True}
    assert not list(root.iterdir())
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as owner:
        try:
            session = json.loads(owner.stdout.readline())["id"]
            owner.stdout.close()
            owner.stderr.close()
            assert json.loads(subprocess.check_output([cli, "event", session, "slide", "{}"]))["session"] == session
            owner.stdin.close()
            assert owner.wait(timeout=15) == 0
            result = json.loads(subprocess.check_output([cli, "inspect", session]))
            assert result["id"] == session and result["durationMs"] > 0 and result["events"]["host"] == 1
            assert not (root / ".control").exists()
        finally:
            if owner.poll() is None:
                owner.kill()
PYTHON
start() {
    "$cli" start --display main </dev/null >"$SPKA_HOME/.owner-output" &
    owner=$!
    for i in {1..100}; do
        kill -0 "$owner" 2>/dev/null || exit 1
        if test -S "$SPKA_HOME/.control"; then return; fi
        sleep .05
    done
    exit 1
}
start
if "$cli" start; then exit 1; fi
(cd "$SPKA_HOME" && { printf '"sta'; sleep .08; printf 'tus"'; } | nc -U -w 2 .control) | grep elapsedMs
id=$(ls "$SPKA_HOME" | head -1)
echo "$id" | grep -E '^[0-9]{4}(-[0-9]{2}){5}-[0-9]{3}$'
"$cli" status | grep "$id" | grep '"input":"off"'
"$cli" event "$id" view '{"id":"s2"}'
if "$cli" annotate stale; then exit 1; fi
"$cli" annotate "$id" | grep '"annotation":"accepted"' | grep '"request":1'
if "$cli" annotate "$id"; then exit 1; fi
if "$cli" stop; then exit 1; fi
"$cli" stop "$id"
wait "$owner"
grep '"annotation":"saved"' "$SPKA_HOME/.owner-output" | grep '"request":1' | grep '"savedAnnotationMs":1250'
id=$(ls "$SPKA_HOME" | head -1)
"$cli" inspect latest | grep "$id" | grep '"peakDbFS":-18' | grep '"host":1'
"$cli" events "$id" 0 5000 | grep s2
test "$(wc -l < "$SPKA_HOME/$id/events.jsonl")" -eq 2
"$cli" moments "$id" | grep annotation | grep '"sampled":true'
"$cli" around "$id" 1250 | grep '"untilMs"' | grep '"markedMs":2000' | grep '"fromMs":0'
"$cli" clip "$id" 1000 2000 "$SPKA_HOME/cut"
echo '{"kind":"annotation","ms":250,"markedMs":500,"untilMs":580,"rect":[0,0,0.25,0.25]}' >> "$SPKA_HOME/cut/events.jsonl"
"$cli" around "$SPKA_HOME/cut" 250 --out "$SPKA_HOME/marked" | grep '"markedMs":1000' | grep '"ms":250,"rect":\[0.25,0.2,0.5,0.6\],"source":"userNote","text":"여기"'
test "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$SPKA_HOME/marked/region-1.png")" = 320,216
test "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$SPKA_HOME/marked/region-2.png")" = 160,90
"$cli" compare "$SPKA_HOME/cut" "$SPKA_HOME/cut" 250 250 --out "$SPKA_HOME/marked-pair" | grep 'comparison.html'
grep 'src="before/region-1.png"' "$SPKA_HOME/marked-pair/comparison.html"
grep 'src="after/region-2.png"' "$SPKA_HOME/marked-pair/comparison.html"
if grep -F '여기' "$SPKA_HOME/marked-pair/comparison.html"; then exit 1; fi
if grep -F "$SPKA_HOME" "$SPKA_HOME/marked-pair/comparison.html"; then exit 1; fi
file="$SPKA_HOME/$id/recording.mp4"
ffprobe -v error -show_entries stream=codec_name,duration -of csv=p=0 "$file" | tee "$SPKA_HOME/probe"
ffprobe -v error -show_entries format_tags=major_brand -of csv=p=0 "$file" | grep -E '^(mp4[12]|iso[m0-9])'
ffprobe -v error -show_entries stream=start_time -of csv=p=0 "$file" | awk 'NR==1 {v=$1} NR==2 {a=$1} END {exit !(NR==2 && v==0 && a>=0 && a<0.01)}'
grep '^hevc,5' "$SPKA_HOME/probe"
grep '^aac,5' "$SPKA_HOME/probe"
target/release/spka frame "$id" 4900 "$SPKA_HOME/end.png"
test -s "$SPKA_HOME/end.png"
if target/release/spka frame "$id" 0 "$SPKA_HOME/end.png"; then exit 1; fi
CANCEL_NOTE=1 start
second=$("$cli" status | python3 -c 'import json,sys;print(json.load(sys.stdin)["id"])')
"$cli" annotate "$second" | grep '"annotation":"accepted"'
if "$cli" event "$id" view "{}"; then exit 1; fi
if "$cli" stop "$id"; then exit 1; fi
kill -INT "$owner"
wait "$owner"
grep '"annotation":"cancelled"' "$SPKA_HOME/.owner-output" | grep '"request":1'
if grep -q savedAnnotationMs "$SPKA_HOME/.owner-output"; then exit 1; fi
test ! -s "$SPKA_HOME/$second/events.jsonl"
test "$("$cli" list | grep -c durationMs)" -eq 2
if "$cli" start --app org.example.synthetic --window 1; then exit 1; fi
if "$cli" start --pick unknown; then exit 1; fi
before=$(ls -A "$SPKA_HOME")
for scope in app region; do
    CANCEL=1 "$cli" start --pick "$scope" | grep cancelled
done
code=0
CANCEL_START=1 "$cli" start --pick app | grep cancelled
DISPLAY_CHANGE=1 "$cli" start --pick region || code=$?
test "$code" = 22
test "$before" = "$(ls -A "$SPKA_HOME")"
SPKA_DEBUG=1 SPKA_METER=1 ACTIONS=1 SYSTEM_STOP=1 "$cli" start --pick window | grep durationMs
activity=$(ls -d "$SPKA_HOME"/[0-9]* | tail -1)
test "$(wc -l < "$activity/events.jsonl")" -eq 3
grep '"received":5' "$activity/diagnostics.jsonl" | grep '"savedPointer":1'
if grep -E 'secret|undo|typing|"x"|"y"' "$activity/diagnostics.jsonl"; then exit 1; fi
grep '"action":"undo"' "$activity/events.jsonl"
if grep -E 'secret|other' "$activity/events.jsonl"; then exit 1; fi
"$cli" inspect latest | grep '"pointer":1' | grep '"commandsOrTyping":2'
target/release/spka moments latest | grep '"source":"index"' | grep 'undo'
echo '{}' >> "$activity/events.jsonl"
"$cli" inspect latest | grep checkEventLog
if "$cli" events latest; then exit 1; fi
mkdir "$SPKA_HOME/player"
ffmpeg -nostdin -v error -f lavfi -i color=gray:s=160x90:r=10:d=181 -f lavfi -i anullsrc=channel_layout=mono:sample_rate=16000:d=181 -c:v libx264 -c:a aac "$SPKA_HOME/player/recording.mp4"
ffmpeg -nostdin -v error -i "$SPKA_HOME/player/recording.mp4" -an -c:v copy "$SPKA_HOME/player/noaudio.mp4"
ffmpeg -nostdin -v error -f lavfi -i color=gray:s=160x90:r=10:d=1 -itsoffset 0.25 -f lavfi -i anullsrc=channel_layout=mono:sample_rate=16000:d=0.5 -c:v libx264 -c:a pcm_s16le "$SPKA_HOME/player/partial.mov"
python3 - "$SPKA_HOME/player" "$cli" <<'PYTHON'
import json, pathlib, subprocess, sys
folder = pathlib.Path(sys.argv[1])
manifest = dict(durationMs=181000, bytes=(folder/"recording.mp4").stat().st_size, changes=[],
                microphone=True, peakDbFS=-3, audio=dict(seconds=[-4,-3,-100,-4,-3]+[-100]*176,
                                                       gapsMs=[[1020,1400]], gapMs=380))
def write(audio):
    (folder/"manifest.json").write_text(json.dumps(dict(manifest,audio=audio)))
def moments(lo, hi):
    return json.loads(subprocess.check_output([sys.argv[2],"moments",folder,str(lo),str(hi)]))
write(dict(gapMs=600))
row = moments(0,1000)
assert row["captureGapsMs"] is None and row["recordingGapLocationUnknown"]
write(dict(gapsMs=[[61000,63000],[57000,61500]]))
pages = [json.loads(line) for line in subprocess.check_output([sys.argv[2],"review",folder,"--all"]).splitlines()]
assert [p["captureGapsMs"] for p in pages] == [[[57000,62000]],[[58000,63000]],[],[]]
write(manifest["audio"])
row = moments(1,4500)
assert row["captureGapsMs"] == [[1020,1400]]
assert row["soundMs"] == [[1000,1020],[1400,2000],[3000,4000]]
assert [cue["ms"] for cue in row["moments"]] == [1000,1400,3000]
row = moments(1100,1999)
assert row["captureGapsMs"] == [[1100,1400]] and row["soundMs"] is None and not row["moments"]
PYTHON
target/test/menu-flow
silent=$(ls -d "$SPKA_HOME"/[0-9]* | tail -1)
test "$(ffprobe -v error -show_entries stream=codec_name -of csv=p=0 "$silent/recording.mp4")" = hevc
test ! -e "$silent/diagnostics.jsonl"
last=$("$cli" latest)
echo "$last" | grep "$(basename "$silent")"
export FAIL=1
start
if "$cli" event "$id" view "{}"; then exit 1; fi
if "$cli" stop "$id"; then exit 1; fi
kill -INT "$owner"
if wait "$owner"; then exit 1; fi
"$cli" list | grep '"incomplete":true'
test "$last" = "$("$cli" latest)"
mv "$silent/recording.mp4" "$silent/moved.mp4"
if "$cli" inspect "$(basename "$silent")"; then exit 1; fi
"$cli" list | grep "$(basename "$silent")" | grep incomplete
test "$last" != "$("$cli" latest)"
mv "$silent/moved.mp4" "$silent/recording.mp4"
REOPEN=1 MIC_DENIED=1 NO_PERMISSION=1 target/test/menu-flow
rm -r "$SPKA_HOME"
