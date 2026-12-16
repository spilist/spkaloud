set -eu
export FIXTURE="$PWD/target/input.mov"
export SPKA_HOME="$(mktemp -d "$PWD/target/sessions.XXXXXX")"
cli=target/test/spka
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
"$cli" mark '시험'
id=$(ls "$SPKA_HOME" | head -1)
echo "$id" | grep -E '^[0-9]{4}(-[0-9]{2}){5}-[0-9]{3}$'
"$cli" status | grep "$id"
"$cli" event "$id" slide '{"id":"s2"}'
"$cli" stop
wait "$owner"
id=$(ls "$SPKA_HOME" | head -1)
"$cli" inspect "$id" | grep s2
test "$(wc -l < "$SPKA_HOME/$id/events.jsonl")" -eq 2
file="$SPKA_HOME/$id/recording.mov"
ffprobe -v error -show_entries stream=codec_name,duration -of csv=p=0 "$file" | tee "$SPKA_HOME/probe"
grep '^hevc,5' "$SPKA_HOME/probe"
grep '^aac,5' "$SPKA_HOME/probe"
target/release/spka frame "$id" 4900 "$SPKA_HOME/end.png"
test -s "$SPKA_HOME/end.png"
if target/release/spka frame "$id" 0 "$SPKA_HOME/end.png"; then exit 1; fi
start
if "$cli" event "$id" slide "{}"; then exit 1; fi
if "$cli" stop "$id"; then exit 1; fi
kill -INT "$owner"
wait "$owner"
test "$("$cli" list | grep -c durationMs)" -eq 2
if "$cli" start --app Jangpyo --window 1; then exit 1; fi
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
SPKA_DEBUG=1 ACTIONS=1 SYSTEM_STOP=1 "$cli" start --pick window | grep durationMs
activity=$(ls -d "$SPKA_HOME"/[0-9]* | tail -1)
test "$(wc -l < "$activity/events.jsonl")" -eq 3
grep '"received":5' "$activity/diagnostics.jsonl" | grep '"savedPointer":1'
if grep -E 'secret|undo|typing|"x"|"y"' "$activity/diagnostics.jsonl"; then exit 1; fi
grep '"action":"undo"' "$activity/events.jsonl"
if grep -E 'secret|other' "$activity/events.jsonl"; then exit 1; fi
target/test/menu-flow
silent=$(ls -d "$SPKA_HOME"/[0-9]* | tail -1)
test "$(ffprobe -v error -show_entries stream=codec_name -of csv=p=0 "$silent/recording.mov")" = hevc
test ! -e "$silent/diagnostics.jsonl"
last=$("$cli" latest)
echo "$last" | grep "$(basename "$silent")"
export FAIL=1
start
if "$cli" event "$id" slide "{}"; then exit 1; fi
if "$cli" stop "$id"; then exit 1; fi
kill -INT "$owner"
if wait "$owner"; then exit 1; fi
"$cli" list | grep '"incomplete":true'
test "$last" = "$("$cli" latest)"
mv "$silent/recording.mov" "$silent/moved.mov"
if "$cli" inspect "$(basename "$silent")"; then exit 1; fi
"$cli" list | grep "$(basename "$silent")" | grep incomplete
test "$last" != "$("$cli" latest)"
mv "$silent/moved.mov" "$silent/recording.mov"
legacy=1609459200000
mkdir "$SPKA_HOME/$legacy"
cp "$silent/recording.mov" "$SPKA_HOME/$legacy/"
touch "$SPKA_HOME/$legacy/events.jsonl"
sed "s/$(basename "$silent")/$legacy/g" "$silent/manifest.json" > "$SPKA_HOME/$legacy/manifest.json"
"$cli" inspect "$legacy" | grep "$legacy"
test "$last" = "$("$cli" latest)"
REOPEN=1 MIC_DENIED=1 NO_PERMISSION=1 target/test/menu-flow
rm -r "$SPKA_HOME"
