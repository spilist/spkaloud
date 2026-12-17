set -euo pipefail
export FIXTURE="$PWD/target/input.mov"
export SPKA_HOME="$(mktemp -d "$PWD/target/sessions.XXXXXX")"
cli=target/test/spka
(
    out="$SPKA_HOME"
    export SPKA_HOME="$PWD/docs/sample"
    target/release/spka inspect latest | grep '"host":3' | grep '"notes":\[\]'
    mkdir "$out/review"
    ffmpeg -nostdin -v error -f lavfi -i color=black:s=320x180:d=65:r=2 -itsoffset 2 -f lavfi -i anullsrc=r=48000:cl=mono:d=2 -c:v libx264 -c:a aac "$out/review/recording.mp4"
    cat > "$out/review/events.jsonl" <<'EOF'
{"kind":"request.sent","ms":10,"data":{"request":"a"}}
{"kind":"reply.received","ms":20,"data":{"request":"a"}}
{"kind":"request.sent","ms":30,"data":{"request":"b"}}
{"kind":"change.applied","ms":40,"data":{"request":"b","revision":"v2"}}
{"kind":"change.confirmed","ms":50,"data":{"request":"b","revision":"v1"}}
{"kind":"change.confirmed","ms":60,"data":{"request":"b","revision":"v2"}}
EOF
    echo '{"kind":"annotation","ms":32793,"markedMs":32900,"untilMs":57445,"text":"Shortcut","rect":[0,0,1,1]}' >> "$out/review/events.jsonl"
    target/release/spka around "$out/review" --crop 0,0,5000,5000 33000 > "$out/near"
    python3 - "$out" <<'PYTHON'
import json,pathlib,subprocess,sys
out=pathlib.Path(sys.argv[1])
near=json.loads((out/'near').read_text())
def run(args):
 return json.loads(subprocess.check_output(['target/release/spka',*args]))
assert near['ms']==33000 and near['toMs']==34500
assert near['actions'][0]['source']=='userNote' and near['actions'][0]['untilMs']==57445
link,=near['annotations']
assert near['next']==link['exact'] and link['context'][-5:]==['0','65000','--all','--out','NEW_DIR']
exact=run(link['exact'])
assert exact['ms']==32793 and exact['toMs']==58945 and exact['next']==link['context']
assert exact['frames'][-1][2:5]==['--crop','0,0,5000,5000','57745']
bound=run(['around',str(out/'review'),'33000','32000','35000'])
assert bound['annotations'][0]['context'][2:4]==['32000','35000'] and bound['actions'][0]['truncated']
PYTHON
    target/release/spka events "$out/review" 0 60 --requests | grep '"status":"unverified"' | grep '"status":"applied"'
    target/release/spka events "$out/review" --requests | grep '"status":"confirmed"'
    target/release/spka review "$out/review" --all --out "$out/pages" > "$out/results"
    python3 - "$out/results" <<'PYTHON'
import json,sys,wave
a,b=map(json.loads,open(sys.argv[1]))
assert a["pageMs"]==[0,60000] and b["pageMs"]==[60000,65000]
assert a["paddedMs"][0][0]==0 and 1900<a["paddedMs"][0][1]<=2000
assert b["audio"] is None and b["paddedMs"]==[b["contextMs"]]
assert wave.open(a["audio"]).getframerate()==16000
assert {w["frame"]["cell"] for w in b["windows"]}=={0}
PYTHON
    target/release/spka events latest 1800 2200 | grep closePreview
    target/release/spka moments latest 1900 2100 | grep '"next":\["around".*"1958","1900","2100"'
    target/release/spka around latest 1958 1900 2100 --out "$out/narrow" | grep '"frames":\["1900.png","1958.png","2000.png","2099.png"'
    target/release/spka compare latest latest 1958 1958 | grep 'before-voice.wav' | grep 'after-voice.wav'
    target/release/spka overview "$SPKA_HOME"/*/recording.mp4 | grep '"actions":null'
    target/release/spka frame latest 1800 "$out/before.png"
    target/release/spka frame latest 2200 "$out/after.png"
    target/release/spka overview latest "$out/overview.png" | grep '"firstEventMs":1958' | grep '"hostEvents":1' | grep '"actions":null'
    test -s "$out/overview.png"
    target/release/spka frame latest --crop 2500,2000,5000,6000 1800 "$out/zoom.png"
    test "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$out/zoom.png")" = 320,216
    if target/release/spka review latest --crop 7500,0,5000,5000 --out "$out/wide"; then exit 1; fi
    test ! -e "$out/wide"
    target/release/spka clip latest 0:01.958 2121 "$out/clip"
    target/release/spka events "$out/clip" | cmp - "$out/clip/events.jsonl"
    target/release/spka compare latest "$out/clip" | grep '"alignment":"closePreview"' | grep '"ms":0'
    if target/release/spka events "$out/clip/recording.mp4"; then exit 1; fi
    if grep session "$out/clip/events.jsonl"; then exit 1; fi
    ffprobe -v error -show_entries stream=codec_name,duration -of csv=p=0 "$out/clip/recording.mp4" | awk -F, '$2 < .161 || $2 > .165 {exit 1} END {if (NR!=2) exit 1}'
    target/release/spka video latest 1000 4000 "$out/static-end.mp4"
    ffprobe -v error -show_entries stream=duration -of csv=p=0 "$out/static-end.mp4" |
        awk '$1 < 2.995 || $1 > 3.005 {exit 1} END {if (NR!=2) exit 1}'
    target/release/spka frame "$out/static-end.mp4" 2980 "$out/last.png"
    target/release/spka audio latest 1805 2201 "$out/audio.wav"
    ffprobe -v error -show_entries stream=codec_name,duration -of csv=p=0 "$out/audio.wav" | grep '^pcm_s16le,0.396000'
    if target/release/spka clip latest 1000 1010 "$out/clip"; then exit 1; fi
    if target/release/spka clip latest 1 5001 "$out/new"; then exit 1; fi
    test ! -e "$out/new"
    if cmp -s "$out/before.png" "$out/after.png"; then exit 1; fi
    export SPKA_HOME="$out/boundary"
    id=2026-01-01-00-00-00-000
    dir="$SPKA_HOME/$id"
    mkdir -p "$dir"
    ffmpeg -nostdin -loglevel error -f lavfi -i "color=white:s=320x180:r=10:d=3,drawbox=color=black:t=fill:enable='between(t,1,1.99)'" -f lavfi -i 'sine=frequency=900:sample_rate=48000:duration=3' -af "volume=enable='between(t,0.96,1.99)':volume=0" -c:v libx264 -c:a aac -shortest "$dir/recording.mp4"
    echo '{"ms":1200,"kind":"move","data":null}' > "$dir/events.jsonl"
    printf '{"id":"%s","bytes":%s,"durationMs":3000,"microphone":true}' "$id" "$(stat -f%z "$dir/recording.mp4")" > "$dir/manifest.json"
    target/release/spka clip latest 1000 2000 "$out/middle"
    ffmpeg -nostdin -ignore_editlist 1 -i "$out/middle/recording.mp4" -vf signalstats,metadata=print -af volumedetect -f null - 2>&1 |
        awk '/max_volume:/ {silent=($(NF-1) < -80)} /YAVG=/ {split($NF,a,"="); frames++; if (a[2]<15.95 || a[2]>16.05) bad=1} /YMAX=/ {split($NF,a,"="); peaks++; if (a[2]>20) bad=1} END {exit !(frames && peaks==frames && silent && !bad)}'
    test ! -e "$out/middle/selected.wav"
    target/release/spka compare "$dir" "$out/middle" | grep '"alignment":"move"' | grep '"ms":200'
    movie="$dir/recording.mp4"
    target/release/spka silent "$movie" 0 950 "$out/silent.mp4"
    test "$(ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$out/silent.mp4")" = video
    target/release/spka moments "$movie" | grep '"ms":1000'
    target/release/spka compare latest "$movie" 1000 0:01 | grep '"alignment":"explicit times"'
)
ffmpeg -nostdin -y -loglevel error -f lavfi -i testsrc2=size=640x360:rate=10 -f lavfi -i sine=frequency=440:sample_rate=48000 -t 5 -c:v libx264 -c:a pcm_s16le "$FIXTURE"
start() {
    "$cli" start --display main &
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
"$cli" status | grep "$id"
"$cli" event "$id" view '{"id":"s2"}'
if "$cli" annotate stale; then exit 1; fi
"$cli" annotate "$id"
if "$cli" stop; then exit 1; fi
"$cli" stop "$id"
wait "$owner"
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
file="$SPKA_HOME/$id/recording.mp4"
ffprobe -v error -show_entries stream=codec_name,duration -of csv=p=0 "$file" | tee "$SPKA_HOME/probe"
ffprobe -v error -show_entries format_tags=major_brand -of csv=p=0 "$file" | grep -E '^(mp4[12]|iso[m0-9])'
ffprobe -v error -show_entries stream=start_time -of csv=p=0 "$file" | awk 'NR==1 {v=$1} NR==2 {a=$1} END {exit !(NR==2 && v==0 && a>=0 && a<0.01)}'
grep '^hevc,5' "$SPKA_HOME/probe"
grep '^aac,5' "$SPKA_HOME/probe"
target/release/spka frame "$id" 4900 "$SPKA_HOME/end.png"
test -s "$SPKA_HOME/end.png"
if target/release/spka frame "$id" 0 "$SPKA_HOME/end.png"; then exit 1; fi
start
if "$cli" event "$id" view "{}"; then exit 1; fi
if "$cli" stop "$id"; then exit 1; fi
kill -INT "$owner"
wait "$owner"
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
