import json
import pathlib
import statistics
import subprocess
import tempfile
import time

release = pathlib.Path("target/release")
(sample,) = pathlib.Path("docs/sample").glob("*/recording.mp4")
speech = [59, 173, 299, 431, 599, 751, 899, 1077, 1319, 1679]
flashes = [101, 361, 681, 961, 1521]
marks = [207, 505, 815, 1200, 1615]


def measure(folder):
    command = [release / "spka", "moments", folder]
    times = []
    for _ in range(7):
        start = time.perf_counter()
        raw = subprocess.check_output(command)
        times.append(time.perf_counter() - start)
    result = json.loads(raw)
    print("median ms", round(statistics.median(times) * 1000, 2), "bytes", len(raw))
    points = [row["ms"] for row in result["moments"]]
    print(
        "flash timestamps",
        sum(any(t * 1000 <= p < t * 1000 + 200 for p in points) for t in flashes),
    )
    assert [
        row["ms"] for row in result["moments"] if "annotation" in row["signals"]
    ] == [t * 1000 for t in marks]
    print("notes", result["annotations"])
    assert (
        result["soundMs"]
        == json.loads(subprocess.check_output([release / "spka", "timeline", folder]))[
            "soundMs"
        ]
    )
    print("sound ranges including tone", len(result["soundMs"]))
    default = bytearray([1]) * 1800000
    for start, end in result["outsideDefaultWindowsMs"]:
        default[start:end] = bytes(end - start)
    truth = [slice(t * 1000, t * 1000 + 5000) for t in speech]
    extended = default.copy()
    for start, end in result.get("soundMs") or []:
        extended[start:end] = bytes([1]) * (end - start)
    assert all(all(extended[cue]) for cue in truth)
    assert not any(all(default[cue]) for cue in truth)
    for name, plan in [("default", default), ("with sound", extended)]:
        print(
            name,
            "whole clips",
            sum(all(plan[cue]) for cue in truth),
            "planned ms",
            sum(plan),
            "extra ms outside clips",
            sum(plan)
            - sum(default)
            - sum(sum(plan[c]) - sum(default[c]) for c in truth),
        )


with tempfile.TemporaryDirectory(dir="target") as tmp:
    folder = pathlib.Path(tmp)
    movie = folder / "recording.mp4"
    filters = [
        f"drawbox=color=white:t=fill:enable='between(n,{5 * t},{5 * t})'"
        for t in flashes
    ]
    inputs = "".join(f"[a{i}]" for i in range(len(speech)))
    audio = [f"[1:a]asplit={len(speech)}{inputs}"]
    audio += [f"[a{i}]adelay={t * 1000}:all=1[b{i}]" for i, t in enumerate(speech)]
    mixed = "".join(f"[b{i}]" for i in range(len(speech)))
    audio += [
        f"{mixed}[2:a]amix=inputs={len(speech) + 1}:normalize=0,apad=whole_dur=1800[a]"
    ]
    subprocess.run(
        [
            "ffmpeg",
            "-nostdin",
            "-v",
            "error",
            "-f",
            "lavfi",
            "-i",
            "color=black:s=160x90:r=5:d=1800",
            "-i",
            sample,
            "-f",
            "lavfi",
            "-i",
            "sine=duration=0.25",
            "-filter_complex",
            ";".join(audio),
            "-map",
            "0:v",
            "-map",
            "[a]",
            "-vf",
            ",".join(filters),
            "-c:v",
            "libx264",
            "-ar",
            "16000",
            "-c:a",
            "aac",
            movie,
        ],
        check=True,
    )

    def analyze(*args):
        return json.loads(
            subprocess.check_output(
                [release / "spka-capture", args[0], movie, *args[1:]]
            )
        )

    levels = analyze("levels", "1000")
    assert levels == analyze("levels", "1000")
    changes = analyze("scan", "0", "1800000")
    manifest = dict(
        bytes=movie.stat().st_size,
        durationMs=1800000,
        changes=changes,
        microphone=True,
        audio=dict(seconds=levels),
    )
    (folder / "manifest.json").write_text(json.dumps(manifest))
    with (folder / "events.jsonl").open("w") as log:
        for t in marks:
            print(
                json.dumps(
                    dict(
                        ms=t * 1000,
                        kind="annotation",
                        markedMs=t * 1000 + 3000,
                        untilMs=t * 1000 + 6000,
                        text="Earlier frame",
                    )
                ),
                file=log,
            )
    measure(folder)
