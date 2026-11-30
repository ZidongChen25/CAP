#!/usr/bin/env bash
# Run from any directory; no global Python packages are changed.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"
mode=${1:-uv}
case "$mode" in
  -h|--help) echo 'Usage: scripts/setup_env.sh [uv|conda|pip]'; exit 0 ;;
  uv)
    command -v uv >/dev/null || { echo 'Install uv: https://docs.astral.sh/uv/getting-started/installation/' >&2; exit 1; }
    if [[ ! -x .venv-policy/bin/python ]]; then uv venv --python 3.12 .venv-policy; fi
    uv pip install --python .venv-policy/bin/python -r requirements-policy.txt
    UV=(uv)
    ;;
  conda)
    command -v conda >/dev/null || { echo 'conda is required for conda mode' >&2; exit 1; }
    conda env update -f environment.yml
    UV=(conda run --no-capture-output -n cap uv)
    ;;
  pip)
    if [[ ! -x .venv-policy/bin/python ]]; then python3.12 -m venv .venv-policy; fi
    .venv-policy/bin/python -m pip install -r requirements-policy.txt uv
    UV=("$ROOT/.venv-policy/bin/uv")
    ;;
  *) echo 'Usage: scripts/setup_env.sh [uv|conda|pip]' >&2; exit 2 ;;
esac
# Keep the supplied simulator dependencies separate from the policy's NumPy/PyTorch stack.
(cd engine && "${UV[@]}" sync --frozen --python 3.12)
(cd runner && "${UV[@]}" sync --frozen --python 3.12 --group practice)
if [[ "$mode" == conda ]]; then
  echo 'Ready. Run: conda activate cap'
else
  echo 'Ready. Run: source .venv-policy/bin/activate'
fi
echo 'Then: python scripts/download_weights.py --out ./weights'
