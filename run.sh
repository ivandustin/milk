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

exec "$flutter_bin" run -d web-server --web-hostname 0.0.0.0 --web-port 8081 "$@"
