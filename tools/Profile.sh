set -euo pipefail
out=$(mktemp -d "$PWD/target/profile.XXXXXX")
trap 'rm -rf "$out"' EXIT
export FIXTURE="$out/scroll.mov" SPKA_HOME="$out/archive" SYSTEM_STOP=1
for n in {1..65}; do
    echo "Change $n   Return to slide eighteen after closing the preview.   Expected 18   Observed 01"
done >"$out/lines"
ffmpeg -nostdin -loglevel error -f lavfi -i color=white:s=2560x1440:r=10 -f lavfi -i sine=frequency=440:sample_rate=48000 \
    -vf "drawtext=fontfile=/System/Library/Fonts/SFNSMono.ttf:textfile=$out/lines:fontsize=20:line_spacing=14:x=48:y=-mod(n*5\\,600)" \
    -t 60 -threads 2 -c:v libx264 -preset veryfast -crf 12 -c:a pcm_s16le "$FIXTURE"
/usr/bin/time -l target/test/spka start --app org.example.synthetic
target/test/spka frame latest 30500 "$out/frame.png"
if command -v tesseract >/dev/null; then
    tesseract "$out/frame.png" stdout --psm 6 2>/dev/null | grep -c 'Return to slide eighteen after closing the preview'
fi
