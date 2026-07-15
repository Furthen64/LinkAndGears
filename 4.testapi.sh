#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOST="${HOST:-127.0.0.1}"
PORT="${PORT:-}"
APP_MODULE="${APP_MODULE:-backend.main:app}"
PYTHON_BIN="${PYTHON_BIN:-python}"
STARTUP_TIMEOUT="${STARTUP_TIMEOUT:-20}"
SERVER_LOG="${SERVER_LOG:-$(mktemp)}"

cleanup() {
  local status=$?
  if [[ -n "${SERVER_PID:-}" ]] && kill -0 "$SERVER_PID" >/dev/null 2>&1; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  if [[ $status -ne 0 && -f "$SERVER_LOG" ]]; then
    echo "Captured backend log:"
    cat "$SERVER_LOG"
  fi
  rm -f "$SERVER_LOG"
  exit $status
}
trap cleanup EXIT

"$SCRIPT_DIR/0.checkreqs.sh"
"$SCRIPT_DIR/3.checkphysics.sh"

if [[ -z "$PORT" ]]; then
  PORT="$((20000 + ($$ % 10000)))"
fi

cd "$SCRIPT_DIR"
"$PYTHON_BIN" -m uvicorn "$APP_MODULE" --host "$HOST" --port "$PORT" >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!

"$PYTHON_BIN" - <<'PY' "$HOST" "$PORT" "$STARTUP_TIMEOUT"
import json
import sys
import time
from urllib.error import URLError
from urllib.request import urlopen

host, port, timeout = sys.argv[1], int(sys.argv[2]), float(sys.argv[3])
deadline = time.time() + timeout
url = f"http://{host}:{port}/"

while time.time() < deadline:
    try:
        with urlopen(url, timeout=1.0) as response:
            if response.status == 200:
                raise SystemExit(0)
    except URLError:
        time.sleep(0.2)

raise SystemExit(f"backend did not become ready within {timeout:.1f}s")
PY

"$PYTHON_BIN" - <<'PY' "$HOST" "$PORT"
import json
import sys
from urllib.request import Request, urlopen

EXPECTED_FPS = 60.0
host, port = sys.argv[1], int(sys.argv[2])
base_url = f"http://{host}:{port}"

scene = {
    "schemaVersion": 1,
    "gravity": {"x": 0.0, "y": -9.81},
    "fixedTimeStep": 1.0 / EXPECTED_FPS,
    "bodies": [
        {
            "id": "probe",
            "bodyType": "dynamic",
            "position": {"x": 0.0, "y": 2.0},
            "velocity": {"x": 1.0, "y": 0.0},
        }
    ],
}

def request_json(path, method="GET", payload=None):
    body = None
    headers = {}
    if payload is not None:
        body = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = Request(f"{base_url}{path}", data=body, headers=headers, method=method)
    with urlopen(req, timeout=5.0) as response:
        return response.status, json.loads(response.read().decode("utf-8"))

status, payload = request_json("/api/v1/physics/validate", method="POST", payload=scene)
if status != 200 or not payload.get("valid"):
    raise SystemExit(f"validate failed: {payload}")

status, payload = request_json("/api/v1/physics/reset", method="POST", payload=scene)
if status != 200 or payload.get("backend") != "fallback":
    raise SystemExit(f"reset failed: {payload}")

status, payload = request_json("/api/v1/physics/step", method="POST", payload={"steps": 3})
if status != 200 or payload.get("time", 0.0) <= 0.0:
    raise SystemExit(f"step failed: {payload}")

status, payload = request_json("/api/v1/physics/state")
if status != 200 or payload.get("bodies", [{}])[0].get("position", {}).get("x", 0.0) <= 0.0:
    raise SystemExit(f"state failed: {payload}")

print("Backend API smoke tests passed.")
PY
