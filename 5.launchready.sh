#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOST="${HOST:-127.0.0.1}"
PORT="${PORT:-8000}"
RELOAD="${RELOAD:-1}"

"$SCRIPT_DIR/0.checkreqs.sh"
"$SCRIPT_DIR/2.checkhost.sh"
"$SCRIPT_DIR/3.checkphysics.sh"

echo "Preflight checks passed."
echo "Starting LinkAndGears at http://$HOST:$PORT"

exec env SKIP_REQ_CHECK=1 "$SCRIPT_DIR/1.launch.sh"
