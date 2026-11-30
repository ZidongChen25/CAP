# Release verification

The showcase policy is frozen to `80983a39049668945f4b840c7a58f8dae053d1a8`.
Verification results below distinguish static parity, local execution and the
historical competition score.

| Check | Result |
|:--|:--|
| Executable policy ASTs | 47/47 match the submission; only docstrings ignored |
| Manifest and policy data | 12/12 byte hashes match |
| Vendored simulator / runner / practice / checks / runtime / SDK | 270 files match the supplied archive |
| Clean full repository `rc_checks repo` | PASS; 3 development-tool warnings (see below) |
| Policy-only export `rc_checks repo` | PASS; no findings |
| GPU policy selftest | **10 passed, 0 skipped, 0 notes; ALL PASS** |
| Native HTTP public-task episodes | **2/2 success, Q=1.000; 0 clamps, 0 safety notices** |
| Native `real_cell` episode | **1/1 success, Q=1.000; 0 clamps, 0 safety notices** |
| Official Docker practice | Commands provided; not executed for this release |
| macOS native policy execution | Not executed for this release |

## Static validator scope

The clean source tree passes the official `rc_checks repo` with `ok: true`.
It emits three warnings:

1. `dependencies_ignored`: native environment specifications are ignored by the
   fixed judged image, as intended.
2. `flash_attention_requested`: a string in the vendored checker's own
   `checks/rc_checks/rc_checks/hints.py` triggers the heuristic. The CAP language
   loader actually uses `attn_implementation="sdpa"`.
3. `import_unresolved`: `text2d` is imported by the optional fixture asset-building
   source. It is not imported by the policy or by the simulator's normal runtime.

`python scripts/export_submission.py --out NEW_DIR --git` creates a policy-only
submission which passes without findings. The SDK is supplied by the official
image. The full source tree and the minimal export have the same policy code.
Run the whole-repository static check on a clean Git checkout: downloaded weights,
virtual environments and generated caches are local artifacts, not submission code.

## Historical benchmark

The team record reports 97.39 and the six task scores in
[`provenance/benchmark.json`](provenance/benchmark.json). It is distinct from the
release smoke tests, which exercise only public tasks. The public simulator cannot
rerun the official hidden-task evaluation. No physical-arm test was performed
while assembling this release.

## Native release run — 2026-11-30

The included `scripts/setup_env.sh` installed a separate policy environment and
created the engine and runner environments from their frozen uv locks. The
included downloader resolved all 29 files of the pinned `sc-combo` snapshot.
`uv pip check` found all 93 installed policy packages compatible. The subsequent
selftest and demos used this assembled source, with NVIDIA RTX 5090 GPU 1 on
`swirl04`, Python 3.12.3, CUDA inference and EGL rendering. No policy overrides
were used. The new server calls the root manifest's `router:RouterPolicy`.

The selftest loaded both `B` and `B13`, completed `load()` in 15.5 s and its
sample `act()` in 206 ms. The load reported 9.13 GiB allocated and 11.81 GiB peak
GPU memory. See [selftest status lines](receipts/selftest.txt) and
[installed versions](receipts/native_versions.json).

| Mode | Task / seed | Steps | Score | Q | Result |
|:--|:--|--:|--:|--:|:--|
| Seed-selected room | `bolt_to_tray` / 0 | 136 | 106.413558 | 1.000 | Success |
| Seed-selected room | `bolt_and_nut_to_fixture` / 0 | 313 | 94.387998 | 1.000 | Success |
| `real_cell` override | `bolt_to_tray` / 0 | 134 | 106.627295 | 1.000 | Success |

All three episodes used the official runner's `--judged` settings, with zero
clamps, held actions, failures or safety notices. The two-task public mean was
100.400778. These selected public seeds are a launch/contract smoke test, not a
rerun of the 24 official judged episodes or a new benchmark estimate.

```bash
CUDA_VISIBLE_DEVICES=1 MUJOCO_EGL_DEVICE_ID=1 MUJOCO_GL=egl \
  ./scripts/run_demo.sh --tasks bolt_to_tray,bolt_and_nut_to_fixture \
  --seeds 0 --judged --engine-port 28090 --policy-port 28080

CUDA_VISIBLE_DEVICES=1 MUJOCO_EGL_DEVICE_ID=1 MUJOCO_GL=egl \
  ./scripts/run_demo.sh --tasks bolt_to_tray --seeds 0 --room real_cell \
  --judged --engine-port 28090 --policy-port 28080
```

The demo stopped its own engine and policy after each run. The port check was
also tested against an occupied socket and rejected it before starting servers.
It allows reuse of recently closed server ports.

Receipts: [public JSON](receipts/native.json), [public runner output](receipts/native_runner.txt),
[real-cell JSON](receipts/real_cell.json), [real-cell runner output](receipts/real_cell_runner.txt),
[full-tree static check](receipts/full_repo_check.json),
[minimal export static check](receipts/submission_check.json),
[AST/data identity](receipts/policy_identity.txt),
[occupied-port check](receipts/occupied_port_check.txt).
