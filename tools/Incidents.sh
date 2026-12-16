set -euo pipefail
out=$(mktemp -d "$PWD/target/incidents.XXXXXX")
trap 'rm -rf "$out"' EXIT
ffmpeg -v error -f lavfi -i color=gray:size=1280x720:rate=10:duration=60 \
    -vf "drawbox=x=342:y=80:w=80:h=38:color=white:t=fill:enable='lt(mod(n+26,30),2)'" \
    -c:v libx264 -threads 2 -preset veryfast "$out/flashes.mp4"
/usr/bin/time -l target/release/spka moments "$out/flashes.mp4" > "$out/index.json"
python3 - "$out/index.json" <<'PY'
import json,sys
expected=set(range(400,60000,3000))
rows=json.load(open(sys.argv[1]))['moments']
for name,times in [('probes',range(0,60000,1250)),('moments',[row['ms'] for row in rows])]:
    hits={x for x in expected if any(x<=t<x+200 for t in times)}
    print(name,len(hits),'of 20 incidents sampled,',len(times)-len(hits),'other timestamps')
PY
