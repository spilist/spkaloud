set -euo pipefail
out=$(mktemp -d "$PWD/target/incidents.XXXXXX")
trap 'rm -rf "$out"' EXIT
flash="drawbox=x=342:y=80:w=80:h=38:color=white:t=fill:enable='lt(mod(n+26,30),2)'"
cursor="drawbox=x=200:y=440:w=17:h=18:color=black:t=fill:enable='lt(mod(n+4,10),3)'"
for scene in still flash blinking; do
    case "$scene" in
        still) filter=null ;;
        flash) filter=$flash ;;
        blinking) filter="$flash,$cursor" ;;
    esac
    ffmpeg -v error -f lavfi -i color=gray:size=1280x720:rate=10:duration=60 \
        -vf "$filter" -c:v libx264 -threads 2 -preset veryfast "$out/$scene.mp4"
    /usr/bin/time -l target/release/spka moments "$out/$scene.mp4" >"$out/result" 2>"$out/time"
    head -2 "$out/time"
    mkdir "$out/$scene"
    mv "$out/$scene.mp4" "$out/$scene/recording.mp4"
    python3 - "$out/result" "$scene" <<'PY'
import json,sys,pathlib,subprocess
folder=pathlib.Path(sys.argv[1]).parent/sys.argv[2]
movie=folder/'recording.mp4'
changes=json.loads(subprocess.check_output(['target/release/spka-capture','scan',movie,'0','60000']))
(folder/'manifest.json').write_text(json.dumps(dict(bytes=movie.stat().st_size,durationMs=60000,changes=changes)))
review=json.loads(subprocess.check_output(['target/release/spka','review',folder]))
samples=[w['sampleMs'] for w in review['windows']]
expected=set() if sys.argv[2]=='still' else set(range(400,60000,3000))
rows=json.load(open(sys.argv[1]))['moments']
for name,times in [('probes',range(0,60000,1250)),('sheet plan',samples),('moments',[row['ms'] for row in rows])]:
    hits={x for x in expected if any(x<=t<x+200 for t in times)}
    print(sys.argv[2],name,len(hits),'of',len(expected),'sampled,',len(times)-len(hits),'other timestamps')
PY
done
