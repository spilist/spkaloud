set -euo pipefail
out="$(mktemp -d "$PWD/target/review.XXXXXX")"
trap 'rm -rf "$out"' EXIT
export SPKA_HOME="$PWD/docs/sample"
python3 - "$out" <<'PYTHON'
import json, os, pathlib, subprocess, sys
out = pathlib.Path(sys.argv[1])
cli = pathlib.Path("target/build/spkaloud.app/Contents/MacOS/spka").resolve()
link = out / "host cli"
link.symlink_to(cli)
def run(*args, **options):
    return json.loads(subprocess.check_output(args, **options))
runtime = run(link, "--version", "--json")
assert runtime["executable"] == str(cli) and runtime["home"] == os.environ["SPKA_HOME"]
assert "stop-on-stdin-eof" in runtime["capabilities"] and len(runtime["build"]) == 64
record = run(link, "inspect", "latest")
assert record["events"]["host"] == 3 and record["notes"] == []
recent = run(link, "recent")["recent"]
assert len(recent) == 1 and recent[0]["id"] == record["id"]
assert recent[0]["bytes"] == record["bytes"] == pathlib.Path(record["video"]).stat().st_size
link.unlink()
env = dict(os.environ, PATH="/usr/bin:/bin", SPKA_HOME=str(out / "wrong home"))
page = run(*record["reviewCommand"], "--out", out / "host pages", cwd=out, env=env)
assert pathlib.Path(page["id"]).name == record["id"] and page["next"] is None
assert pathlib.Path(page["audio"]).is_file() and pathlib.Path(page["sheet"]).is_file()
movie = run(cli, "inspect", record["video"])
assert movie["reviewCommand"][2] == record["video"]
assert run(cli, "--version", "--json", env=env)["build"] == runtime["build"]
PYTHON
mkdir "$out/review"
ffmpeg -nostdin -v error -f lavfi -i color=black:s=320x180:d=65:r=2 -itsoffset 2 -f lavfi -i sine=sample_rate=44100:duration=16 -c:v libx264 -c:a aac "$out/review/recording.mp4"
python3 - "$out/review/events.jsonl" <<'PYTHON'
import json,pathlib,re,sys
doc=pathlib.Path("docs/HostEvents.md").read_text()
command=json.loads(next(x for x in doc.splitlines() if x.strip().startswith('["event",')))
kind,payload=re.search(r'\.args\(\["event", session, "([^"]+)", r#"(.*?)"#',doc).groups()
assert command[2:]==[kind,payload]
data=json.loads(payload)
with open(sys.argv[1],"w") as log:
 def emit(ms,kind,**fields):
  print(json.dumps(dict(kind=kind,ms=ms,data=fields)),file=log)
 emit(10,"request.sent",request="a")
 emit(20,"reply.received",request="a")
 emit(30,"request.sent",request=data["request"])
 emit(40,kind,**data)
 emit(50,"change.confirmed",request=data["request"],revision="v1")
 emit(60000,"change.confirmed",**data)
 emit(60100,"annotation",request="irrelevant",text="hidden payload")
 print(json.dumps(dict(kind="annotation",ms=60000,markedMs=60001,untilMs=64000,text="Boundary")),file=log)
 print(json.dumps(dict(kind="annotation",ms=32793,markedMs=32900,untilMs=57445,text="Shortcut",rect=[0,0,1,1])),file=log)
PYTHON
target/release/spka around "$out/review" --crop 0,0,5000,5000 33000 > "$out/near"
python3 - "$out" <<'PYTHON'
import json,pathlib,subprocess,sys
out=pathlib.Path(sys.argv[1])
near=json.loads((out/'near').read_text())
def run(args):
 return json.loads(subprocess.check_output(['target/release/spka',*args]))
assert near["actionCount"] is None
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
target/release/spka events "$out/review" --requests > "$out/report"
target/release/spka review "$out/review" --all --out "$out/pages" > "$out/results"
target/release/spka review "$out/review" --flac --out "$out/pages" > "$out/single"
python3 - "$out/results" "$out/single" "$out/report" <<'PYTHON'
import json,subprocess,sys,wave
a,b=map(json.loads,open(sys.argv[1]))
assert a["pageMs"]==[0,60000] and b["pageMs"]==[60000,65000]
assert a["paddedMs"][0][0]==0 and 1900<a["paddedMs"][0][1]<=2000
assert b["audio"] is None and b["paddedMs"]==[b["contextMs"]]
compact=json.load(open(sys.argv[2]))
assert compact["audio"].endswith("/voice.flac") and compact["next"][-3]=="--flac"
assert compact["paddedMs"]==a["paddedMs"]
with wave.open(a["audio"]) as wav:
 assert wav.getframerate()==16000 and wav.getnframes()==62*16000
 pcm=wav.readframes(wav.getnframes())
 assert any(pcm) and pcm==subprocess.check_output(["ffmpeg","-v","error","-i",compact["audio"],"-f","s16le","-"])
assert len(set(b["timeline"]["cell"])) < len(b["timeline"]["cell"])
assert "hostReport" not in a and b["hostReport"]==json.load(open(sys.argv[3]))
assert [r["status"] for r in b["hostReport"]["requests"]]==["unverified","confirmed"]
assert [n["text"] for page in (a,b) for n in page["userNotes"]]==["Shortcut","Boundary"]
assert "hidden payload" not in json.dumps([a,b])
assert "userNotes" not in compact
assert "--all" in a["next"]
for page in (a,b):
 saved=json.load(open(page["manifest"]))
 assert "userNotes" not in saved and "hostReport" not in saved
 windows=saved["windows"]
 for key,values in page["timeline"].items():
  assert values==[w.get(key,w["frame"].get(key)) for w in windows]
PYTHON
target/release/spka events latest 1800 2200 | grep closePreview
target/release/spka moments latest 1900 2100 | grep '"next":\["around".*"1958","1900","2100"'
target/release/spka around latest 1958 1900 2100 --out "$out/narrow" | grep '"frames":\["1900.png","1958.png","2000.png","2099.png"'
target/release/spka compare latest latest 1958 1958 | grep 'before-voice.wav' | grep 'after-voice.wav'
target/release/spka compare latest latest --event closePreview --out "$out/pair"
cmp "$out/pair/before/1958.png" "$out/pair/after/1958.png"
cmp "$out/pair/before/voice.wav" "$out/pair/after/voice.wav"
LC_ALL=C target/release/spka compare latest latest 00:01.958 00:02.200 --out "$out/explicit-pair" | grep 'comparison.html'
grep 'src="before/1958.png"' "$out/explicit-pair/comparison.html"
grep 'src="after/2200.png"' "$out/explicit-pair/comparison.html"
grep 'src="after/voice.wav"' "$out/explicit-pair/comparison.html"
grep 'href="before/evidence.json"' "$out/explicit-pair/comparison.html"
grep -F 'Position 00:02.300' "$out/explicit-pair/comparison.html"
grep -F '00:00.458 – 00:03.458' "$out/explicit-pair/comparison.html"
if grep -F "$SPKA_HOME" "$out/explicit-pair/comparison.html"; then exit 1; fi
test -s "$out/explicit-pair/after/2200.png"
if target/release/spka compare latest latest 1958 9999 --out "$out/broken"; then exit 1; fi
test ! -e "$out/broken"
if target/release/spka compare latest latest --out "$out/ambiguous"; then exit 1; fi
test ! -e "$out/ambiguous"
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
LC_ALL=ko_KR.UTF-8 target/release/spka compare "$out/silent.mp4" "$out/silent.mp4" 100 500 --out "$out/silent-pair" | grep 'comparison.html'
grep -F '오디오 미포함' "$out/silent-pair/comparison.html"
if grep '<audio' "$out/silent-pair/comparison.html"; then exit 1; fi
target/release/spka-capture levels "$movie" 1000 | python3 -c 'import json,sys; a,b,c=json.load(sys.stdin); assert min(a,c) > -50 and b < -80'
target/release/spka moments "$movie" | grep '"ms":1000'
target/release/spka compare latest "$movie" 1000 0:01 | grep '"alignment":"explicit times"'
