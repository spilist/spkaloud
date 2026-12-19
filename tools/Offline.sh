set -euo pipefail
out=$(mktemp -d "$PWD/target/offline.XXXXXX")
trap 'rm -rf "$out"' EXIT
export SPKA_HOME="$PWD/docs/sample"
offline() {
    /usr/bin/sandbox-exec -p '(version 1) (allow default) (deny network-outbound (remote ip "*:*")) (deny network-inbound (local ip "*:*"))' "$@"
}
offline python3 - <<'PY'
import socket
try:
    socket.socket().bind(('127.0.0.1',0))
except PermissionError:
    pass
else:
    raise SystemExit('Expected IP bind to be denied')
PY
cli=target/build/spkaloud.app/Contents/MacOS/spka
offline "$cli" compare latest latest --event closePreview --out "$out/pair" | grep -q '"alignment":"closePreview".*comparison.html'
test -s "$out/pair/comparison.html" && test -s "$out/pair/comparison.json"
if grep -F "$SPKA_HOME" "$out/pair/comparison.html"; then exit 1; fi
offline "$cli" event --help | grep -q 'change.applied'
offline "$cli" review latest 1200 2500 --flac --out "$out/pages" | grep -q '"contextMs":\[1200,2500\].*"next":null'
page=$(echo "$out"/pages/1200-2500-*)
test -s "$page/sheet.png" && test -s "$page/voice.wav"
grep -q '"nextAtMs": null' "$page/page.json"
if grep -F "$SPKA_HOME" "$page/page.json"; then exit 1; fi
offline "$cli" review latest 1200 2500 --out "$out/pages" | grep -q '"reused":true'
if offline "$cli" review "$SPKA_HOME"/*/recording.mp4 100 500 --out "$out/pages"; then exit 1; fi
printf X >> "$page/voice.wav"
if offline "$cli" review latest 1200 2500 --out "$out/pages"; then exit 1; fi
offline "$cli" overview latest "$out/contact.png" > /dev/null
offline "$cli" moments latest | grep -q '"host"'
offline "$cli" around latest 1958 --out "$out/incident" | grep -q 'closePreview'
test -s "$out/incident/voice.wav" && test -s "$out/incident/2000.png"
if grep -F "$SPKA_HOME" "$out/incident/evidence.json"; then exit 1; fi
offline "$cli" video latest 1700 2300 "$out/clip.mp4"
offline "$cli" frame "$out/clip.mp4" 200 "$out/preview.png"
test -s "$out/preview.png"
echo "Reviewed and exported the sample with IP sockets denied."
