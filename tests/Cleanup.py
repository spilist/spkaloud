import os
import pathlib
import signal
import subprocess
import sys
import tempfile
import time


def processes():
    listing = subprocess.check_output(["ps", "-axo", "pid=,ppid=,lstart=,command="], text=True)
    rows = [line.split(None, 7) for line in listing.splitlines()]
    return {int(row[0]): (int(row[1]), " ".join(row[2:7]), row[7]) for row in rows if len(row) == 8}


def descendants(root):
    table = processes()
    found = [root]
    for owner in found:
        found += [pid for pid, (parent, _, _) in table.items() if parent == owner]
    return {pid: table[pid] for pid in found[1:] if pid in table}


def survivors(started):
    table = processes()
    return {pid: row[2] for pid, row in started.items() if pid in table and table[pid][1] == row[1]}


def stop(command, ready, number, home):
    env = dict(os.environ, TEST_HOME=home)
    runner = subprocess.Popen(command, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    started = {}
    try:
        deadline = time.monotonic() + 120
        while not any(ready in row[2] for row in started.values()):
            assert runner.poll() is None, f"{command} ended before starting {ready}"
            assert time.monotonic() < deadline, f"{command} never started {ready}"
            time.sleep(0.05)
            started = descendants(runner.pid)
        time.sleep(0.5)
        started |= descendants(runner.pid)
        runner.send_signal(number)
        runner.wait()
        deadline = time.monotonic() + 2
        while survivors(started) and time.monotonic() < deadline:
            time.sleep(0.1)
        assert not survivors(started), f"{number.name} left {survivors(started)}"
        print(f"{number.name} on {command[-1]} stopped all {len(started)} processes")
    finally:
        for pid in [runner.pid] * (runner.poll() is None) + list(survivors(started)):
            os.kill(pid, signal.SIGKILL)


for number in [signal.SIGHUP, signal.SIGKILL]:
    with tempfile.TemporaryDirectory(dir=pathlib.Path("target").resolve()) as home:
        stop(sys.argv[2:], sys.argv[1], number, home)
