#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

if command -v flutter >/dev/null 2>&1; then
  flutter_bin=flutter
elif [[ -x "$HOME/flutter/bin/flutter" ]]; then
  flutter_bin="$HOME/flutter/bin/flutter"
else
  echo 'Flutter SDK not found. Add flutter to PATH and try again.' >&2
  exit 1
fi

flutter_args=(run -d web-server --web-hostname 0.0.0.0 --web-port 8081)

case ${1:-} in
  --no-watch)
    shift
    exec "$flutter_bin" "${flutter_args[@]}" "$@"
    ;;
  --watch)
    shift
    ;;
esac

if ! command -v python3 >/dev/null 2>&1; then
  echo 'Python 3 is unavailable. Press r in this terminal to hot reload manually.' >&2
  exec "$flutter_bin" "${flutter_args[@]}" "$@"
fi

watch_dir=$(mktemp -d)
python3 tool/watch_dart.py "$watch_dir/flutter.pid" &
watch_pid=$!
cleanup() {
  kill "$watch_pid" 2>/dev/null || true
  wait "$watch_pid" 2>/dev/null || true
  rm -f -- "$watch_dir/flutter.pid"
  rmdir -- "$watch_dir"
}
trap cleanup EXIT

echo 'Watching lib/ for Dart changes.'
"$flutter_bin" "${flutter_args[@]}" --pid-file "$watch_dir/flutter.pid" "$@"
