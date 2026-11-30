#!/usr/bin/env bash
# Native HTTP demo. Only the two child processes started here are stopped on exit.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"
weights=${RC_WEIGHTS_DIR:-"$ROOT/weights"}
engine_port=${RC_ENGINE_PORT:-8090}
policy_port=${RC_POLICY_PORT:-8080}
tasks=bolt_to_tray,bolt_and_nut_to_fixture
seeds=0-3
room=
judged=()
while (($#)); do
  case "$1" in
    --weights) weights=$2; shift 2 ;;
    --engine-port) engine_port=$2; shift 2 ;;
    --policy-port) policy_port=$2; shift 2 ;;
    --tasks) tasks=$2; shift 2 ;;
    --seeds) seeds=$2; shift 2 ;;
    --room) room=$2; shift 2 ;;
    --judged) judged=(--judged); shift ;;
    -h|--help)
      echo 'Usage: scripts/run_demo.sh [--weights DIR] [--tasks CSV] [--seeds 0-3] [--room real_cell] [--judged] [--engine-port 8090] [--policy-port 8080]'
      echo 'Interpreter overrides: CAP_POLICY_PYTHON, CAP_ENGINE_PYTHON, CAP_RUNNER_PYTHON. Log directory: CAP_RUN_DIR.'
      exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done
# Respect an activated conda environment; otherwise prefer the isolated policy venv.
if [[ -n ${CONDA_PREFIX:-} ]]; then default_policy="$CONDA_PREFIX/bin/python";
else default_policy="$ROOT/.venv-policy/bin/python"; fi
policy_python=${CAP_POLICY_PYTHON:-$default_policy}
engine_python=${CAP_ENGINE_PYTHON:-"$ROOT/engine/.venv/bin/python"}
runner_python=${CAP_RUNNER_PYTHON:-"$ROOT/runner/.venv/bin/python"}
for py in "$policy_python" "$engine_python" "$runner_python"; do
  [[ -x "$py" ]] || { echo "Missing interpreter $py; run scripts/setup_env.sh" >&2; exit 1; }
done
[[ -d "$weights" ]] || { echo "Missing weights: $weights; run scripts/download_weights.py" >&2; exit 1; }
weights=$(cd "$weights" && pwd)
# Fail before launching if either port is already in use. Never reuse someone else's server.
"$runner_python" - "$engine_port" "$policy_port" <<'PY'
import socket, sys
ports = [int(x) for x in sys.argv[1:]]
if len(set(ports)) != 2:
    raise SystemExit('Engine and policy need different ports')
sockets = []
try:
    for port in ports:
        s = socket.socket(); sockets.append(s)
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        s.bind(('127.0.0.1', port))
except OSError as exc:
    raise SystemExit(f'Port {port} unavailable: {exc}. Choose --engine-port/--policy-port.')
finally:
    for s in sockets: s.close()
PY
if [[ -z ${MUJOCO_GL:-} ]]; then
  case "$(uname -s)" in
    Darwin) export MUJOCO_GL=cgl ;;
    Linux)
      if command -v nvidia-smi >/dev/null && nvidia-smi -L >/dev/null 2>&1; then
        export MUJOCO_GL=egl
      else
        export MUJOCO_GL=osmesa
      fi ;;
  esac
fi
export PYTHONDONTWRITEBYTECODE=1
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-4}
export OPENBLAS_NUM_THREADS=${OPENBLAS_NUM_THREADS:-4}
export MKL_NUM_THREADS=${MKL_NUM_THREADS:-4}
export HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1
run_dir=${CAP_RUN_DIR:-"$ROOT/runs/demo-$(date +%Y%m%d-%H%M%S)-$$"}
mkdir -p "$run_dir"
run_dir=$(cd "$run_dir" && pwd)
engine_pid= policy_pid=
cleanup() {
  for pid in "$policy_pid" "$engine_pid"; do
    if [[ -n "$pid" ]]; then kill -TERM "$pid" 2>/dev/null || true; fi
  done
  for pid in "$policy_pid" "$engine_pid"; do
    if [[ -n "$pid" ]]; then wait "$pid" 2>/dev/null || true; fi
  done
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
(cd "$ROOT/engine" && exec "$engine_python" -u -m rc_engine --host 127.0.0.1 --port "$engine_port" --tasks "$tasks") >"$run_dir/engine.log" 2>&1 &
engine_pid=$!
"$policy_python" -u "$ROOT/scripts/serve_policy.py" --weights "$weights" --port "$policy_port" >"$run_dir/policy.log" 2>&1 &
policy_pid=$!
echo "Engine PID $engine_pid; policy PID $policy_pid; MUJOCO_GL=$MUJOCO_GL"
echo "Logs and results: $run_dir"
# Wait for OUR servers and fail promptly if a child exits or model loading fails.
"$runner_python" - "$engine_port" "$policy_port" "$engine_pid" "$policy_pid" <<'PY'
import json, os, sys, time, urllib.request
ports = [int(x) for x in sys.argv[1:3]]
pids = [int(x) for x in sys.argv[3:]]
deadline = time.monotonic() + float(os.environ.get('CAP_READY_TIMEOUT', '600'))
while time.monotonic() < deadline:
    for pid in pids:
        try: os.kill(pid, 0)
        except ProcessLookupError: raise SystemExit(f'Server PID {pid} exited; inspect logs')
    ready = []
    for port in ports:
        try:
            with urllib.request.urlopen(f'http://127.0.0.1:{port}/readyz', timeout=2) as response:
                body = json.load(response)
            if body.get('error'): raise SystemExit(str(body))
            ready.append(body.get('ready', True))
        except (OSError, ValueError): ready.append(False)
    if all(ready): break
    time.sleep(0.5)
else: raise SystemExit('Server readiness timed out; inspect logs')
PY
room_args=()
[[ -z "$room" ]] || room_args=(--room "$room")
(cd "$ROOT/runner" && "$runner_python" -m rc_runner.practice \
  --engine "http://127.0.0.1:$engine_port" --policy "http://127.0.0.1:$policy_port" \
  --tasks "$tasks" --seeds "$seeds" --ready-timeout 30 --act-timeout 120 \
  --journal-dir "$run_dir/journals" "${judged[@]}" "${room_args[@]}") \
  >"$run_dir/results.json" 2> >(tee "$run_dir/runner.log" >&2)
cat "$run_dir/results.json"
