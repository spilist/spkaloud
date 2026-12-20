import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


def verify(root):
    cli = Path("target/release/spka").resolve()
    folder = root / "input"
    shutil.copytree("docs/sample/2026-12-17-06-04-46-633", folder)
    movie = folder / "recording.mp4"
    env = dict(os.environ, SPKA_HOME=str(root), SPKA_MEDIA=str(cli.with_name("spka-capture")))

    muted = root / "muted.mp4"
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", movie, "-an", "-c:v", "copy", muted], check=True)
    verify_changes(root, cli, env, folder, muted)
    verify_recovery(root, cli, env, movie)
    verify_tracks(root, cli, env, folder, muted)


def verify_changes(root, cli, env, folder, muted):
    movie = folder / "recording.mp4"
    events = folder / "events.jsonl"
    destination = root / "excerpt"

    def revision(path):
        return json.loads(subprocess.check_output([cli, "inspect", path], env=env))["inputRevision"]

    def save(executable, expected, failure=None):
        result = subprocess.run(
            [executable, "clip", folder, "0", "500", destination, "--if-revision", expected],
            capture_output=True, env=env,
        )
        assert not list(root.glob(".spka-*"))
        if failure:
            assert result.returncode and failure in result.stderr, result.stderr
            assert not result.stdout and not destination.exists()
        else:
            result.check_returncode()
            assert json.loads(result.stdout)["inputRevision"] == expected
            assert json.loads((destination / "events.jsonl").read_text())["data"]["slide"] == 19

    original = revision(folder)
    shutil.copyfile(movie, root / "replacement")
    os.replace(root / "replacement", movie)
    save(cli, original, b"Recording changed")
    viewed = revision(folder)
    standalone = revision(movie)
    events.write_bytes(events.read_bytes().replace(b'"slide":18', b'"slide":19'))
    assert revision(movie) == standalone
    save(cli, viewed, b"Recording changed")

    staged = root / "spka"
    shutil.copy(cli, staged)
    helper = root / "spka-capture"
    helper.write_text(
        '#!/bin/sh\nset -eu\n"$SPKA_MEDIA" "$@"\n'
        'if [ "$1" = probe ]; then\n'
        '  mv "$SPKA_HOME/replacement" "$2"\n'
        'else\n'
        '  touch -t 200001010000 "$SPKA_HOME/input/manifest.json"\n'
        'fi\n'
    )
    helper.chmod(0o700)
    save(staged, revision(folder), b"Recording changed while saving")
    save(cli, revision(folder))
    for operation in ["inspect", "timeline"]:
        selected = root / "selected.mp4"
        shutil.copyfile(muted, selected)
        shutil.copyfile(movie, root / "replacement")
        result = subprocess.run([staged, operation, selected], capture_output=True, env=env)
        assert result.returncode and b"Recording changed while opening" in result.stderr, result.stderr
        assert not result.stdout and selected.read_bytes() == movie.read_bytes()


def verify_recovery(root, cli, env, movie):
    session = "2026-12-17-06-04-46-633"
    folder = root / session
    folder.mkdir()
    partial = folder / "recording.partial.mp4"
    shutil.copyfile(movie, partial)
    recovered = root / "recovered.mp4"
    result = json.loads(subprocess.check_output([cli, "recover", session, recovered], env=env))
    assert result["includesAudio"] and result["durationMs"] == 5000 and recovered.is_file()
    assert partial.read_bytes() == movie.read_bytes() and not (folder / "manifest.json").exists()
    assert json.loads(subprocess.check_output([cli, "latest"], env=env))["latest"] is None


def verify_tracks(root, cli, env, folder, muted):
    movie = folder / "recording.mp4"
    manifest = folder / "manifest.json"
    info = json.loads(manifest.read_text())
    for kind, name in [("video", "video.mp4"), ("clip", "clip")]:
        if kind == "video":
            info["microphone"] = False
        else:
            del info["microphone"]
        manifest.write_text(json.dumps(info))
        output = root / name
        result = subprocess.check_output([cli, kind, folder, "0", "500", output], env=env)
        assert json.loads(result)["includesAudio"] is False
        path = output / "recording.mp4" if output.is_dir() else output
        assert subprocess.check_output([
            "ffprobe", "-v", "error", "-show_entries", "stream=codec_type", "-of", "csv=p=0", path,
        ]).splitlines() == [b"video"]

    shutil.copyfile(muted, movie)
    info.update(microphone=True, bytes=movie.stat().st_size)
    manifest.write_text(json.dumps(info))
    output = root / "missing-audio.mp4"
    result = subprocess.run([cli, "video", folder, "0", "500", output], capture_output=True, env=env)
    assert result.returncode and not result.stdout and not output.exists() and not list(root.glob(".spka-*"))
    receipt = subprocess.check_output([cli, "silent", folder, "0", "500", output], env=env)
    assert json.loads(receipt)["includesAudio"] is False and output.exists()


with tempfile.TemporaryDirectory(dir="target") as directory:
    verify(Path(directory).resolve())
