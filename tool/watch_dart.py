"""Debounce Dart source changes and signal the running Flutter tool."""
import os
from pathlib import Path
import signal
import sys
import time


def snapshot():
    files = {}
    for path in Path("lib").rglob("*.dart"):
        try:
            stat = path.stat()
        except FileNotFoundError:
            # An editor may replace a file between listing it and reading it.
            continue
        files[path] = (stat.st_mtime_ns, stat.st_size, stat.st_ino)
    return files


def watch(pid_file):
    previous = snapshot()
    pending = False
    while True:
        time.sleep(0.35)
        current = snapshot()
        if current != previous:
            previous = current
            pending = True
            continue
        if not pending:
            continue
        try:
            pid = int(pid_file.read_text())
        except (FileNotFoundError, ValueError):
            continue
        try:
            os.kill(pid, signal.SIGUSR1)
        except ProcessLookupError:
            return
        pending = False


if __name__ == "__main__":
    try:
        watch(Path(sys.argv[1]))
    except KeyboardInterrupt:
        pass
