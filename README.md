<div align="center">

# CAP
### Calibrated Analytic-Perception Policy for Precision Robotic Fastener Assembly

**97.39 pts · Top-3 Real-Arm Finalist · AI Engine Reality Check 2026, London**<br>
**Stephen's children · Run #390**

**精密紧固件装配：视觉感知、语言理解与解析运动规划。完整保留 97.39 分提交策略，附仿真环境与一键运行脚本。**

[![Score](https://img.shields.io/badge/Reality_Check-97.39_pts-087f8c)](#benchmark)
[![Finalist](https://img.shields.io/badge/2026-Top--3_Real--Arm_Finalist-e9a23b)](#benchmark)
[![License](https://img.shields.io/badge/CAP_code-MIT-blue)](LICENSE)
[![Weights](https://img.shields.io/badge/🤗_Weights-sc--combo-yellow)](https://huggingface.co/Zzc66/sc-combo)
[![Standalone](https://img.shields.io/badge/🤗_Standalone-CAP--v4-yellow)](https://huggingface.co/ZIDONG25/CAP-v4)

![CAP fixture assembly rollout](assets/demo_fixture.gif)

[Watch the full-resolution MP4](assets/demo_fixture.mp4) · [Quickstart](#quickstart) · [Architecture](#architecture) · [Verification](docs/VERIFICATION.md)

</div>

CAP turns three camera views and a natural-language instruction into closed-loop joint commands for a **UR12e with a Robotiq 2F-140 gripper**. Learned perception localizes the fixture and fasteners; language grounding selects and orders the parts; calibrated geometry and analytical inverse kinematics execute the assembly.

This repository contains the **frozen 97.39 policy**, the official public simulator with all four rooms, SDK, runner, validators, environment specifications, and native demo scripts. Weights are downloaded separately from an immutable Hugging Face revision. The animation is an archival **CAP v4 fixture rollout**, supplied as `fixture_task2_eval_v4.mp4`; it illustrates the task and is not a recording of Run #390 or the real-arm final.

## Benchmark

The team's recorded official score for **Run #390** is **97.39**, qualifying for the **Top-3 real-arm final**. These are competition simulation scores; they are not a claim of a 97.39 score on physical hardware.

| Evaluation task | Points | Reported outcome |
|:--|--:|:--|
| `bolt_to_tray` · Public 1 | **111.57** | 4/4, Q = 1.000, ~95 steps |
| `bolt_and_nut_to_fixture` · Public 2 | **91.82** | 4/4, Q = 1.000 |
| Hidden 1 · M30 heavy bolt + washer assembly | **92.81** | Completed |
| Hidden 2 · Language-grounded multi-decoy selection | **102.38** | Completed |
| Hidden 3 · Washer onto standing bolt | **101.65** | Completed |
| Hidden 4 · M24 bolt + large nut precision assembly | **86.95** | Completed |
| **Final leaderboard score** | **97.39** | **24/24 completed; 0 protective stops; 0 joint clamps** |

Public tasks carry 25% of the overall score and hidden tasks 75%, so the final score is not the simple mean of the six rows. Speed bonuses can take an individual task above 100. The score table is retained in [benchmark provenance](docs/provenance/benchmark.json); episode completion and safety totals are the team's release record. The full official 24-episode log is not bundled. Local smoke-test receipts are reported separately in [Verification](docs/VERIFICATION.md). The public pack exposes the two public tasks; it cannot reproduce the hidden-task leaderboard total.

## Architecture

```mermaid
flowchart LR
    O["Three RGB views + goal views\nInstruction + proprioception"] --> R{"Frozen router"}
    R -->|"default: B13"| V["CAP v13-ultimate · policy13"]
    R -->|"task_id = 3: B"| B["CAP v1 specialist · policy"]
    V --> P["Learned perception\nFixture and fastener poses"]
    B --> P
    O --> L["Language grounding\nOne shared Qwen3-4B"]
    L --> G["Selected parts + ordered goals"]
    P --> G
    G --> K["Calibrated geometry\nAnalytical UR12e IK"]
    K --> C["Closed-loop planner\nAlignment + placement checks"]
    C --> A["Joint deltas / action chunks\nUR12e + Robotiq 2F-140"]
    A --> O
```

| Component | Where to read | Role |
|:--|:--|:--|
| Frozen routing | [`router.py`](router.py) | `DEFAULT = "B13"`; `ROUTE = {"3": "B"}`. Identical language-model loads share a single Qwen3-4B instance. |
| Visual perception | [`perception.py`](policy13/perception.py), [`goal_difference.py`](policy13/goal_difference.py) | ResNet-34 FPN and ConvNeXt goal-difference perception; observed fixture and part geometry. |
| Fine alignment | [`bolt_alignment.py`](policy13/bolt_alignment.py), [`placement_check.py`](policy13/placement_check.py) | Refine bolt alignment and verify placement from visual feedback. |
| Language grounding | [`instruction.py`](policy13/instruction.py), [`llm_grounder.py`](policy13/llm_grounder.py) | Resolve spatial references, select parts and order goals using rules and Qwen3-4B. |
| Kinematics | [`kinematics.py`](policy13/kinematics.py) | UR12e forward/inverse kinematics and joint-target tracking. |
| Closed-loop planning | [`planner.py`](policy13/planner.py), [`entry.py`](policy13/entry.py) | Grasp, transport, align and seat; bounded joint increments and recovery logic. |
| Sim-to-real calibration | [`real_camera.py`](policy13/real_camera.py), [`sweep_guard.py`](policy13/sweep_guard.py), [`data/`](policy13/data) | Calibrated camera/fixture geometry, gripper geometry and guarded real-mode motion. |

The controller consumes the public observation contract. The simulator supplies the scene and physics; the policy uses camera images, instructions and proprioception. Calibration and geometric priors are part of the policy. See [design and provenance](docs/DESIGN.md) for scope, preserved behavior and limitations.

## Repository structure

```text
CAP/
├── router.py, manifest.json    # Exact 97.39 routing and evaluator entry point
├── policy13/                  # CAP v13-ultimate, restored comments/docstrings
├── policy/                    # CAP v1 standing-bolt washer specialist
├── rc_sdk/                    # Importable official SDK: from rc_sdk.policy import Policy
├── engine/                    # MuJoCo UR12e + Robotiq simulator, meshes, 4 rooms, Dockerfile
├── runner/                    # Official HTTP benchmark client + locked environment
├── practice/                  # Official judged-container practice CLI
├── checks/                    # Official static repository / weights validators
├── runtime/                   # v13 release manifest, numeric formats and platform locks
├── scripts/                   # Setup, pinned downloads, server, demo, selftest, export
│   └── sample_obs/            # Official current/goal observation images
├── docs/                      # API, competition guides, design and verification receipts
├── assets/                    # Web-sized GIF and full-resolution MP4
├── environment.yml            # Conda policy environment
├── requirements-policy.txt    # Native policy dependencies
└── LICENSE, THIRD_PARTY_NOTICES.txt
```

## Quickstart

**Recommended:** Linux with an NVIDIA GPU, a working driver, Python 3.12 and [uv](https://docs.astral.sh/uv/getting-started/installation/). Allow at least 16 GB of GPU memory (the release smoke test peaked at 11.81 GiB) for the two vision stacks plus their shared language model, and sufficient disk for model snapshots and the PyTorch environment. The native simulator also supports macOS Apple Silicon through `cgl`. The frozen policy uses **CPU on macOS** (no MPS path), loads Qwen in float32, and benefits from **32 GB or more system memory**; it can be substantially slower than CUDA. Native Mac execution has not been verified for this release.

### 1. Clone and set up

```bash
git clone https://github.com/ZidongChen25/CAP.git
cd CAP
./scripts/setup_env.sh
source .venv-policy/bin/activate
```

The script creates `.venv-policy`, `engine/.venv` and `runner/.venv`; the official engine and runner use their supplied `uv.lock` files. Alternatively:

```bash
# Conda policy environment, plus the two locked uv environments
./scripts/setup_env.sh conda
conda activate cap

# Or create the policy environment directly, then set up engine and runner
conda env create -f environment.yml
conda activate cap
(cd engine && uv sync --frozen --python 3.12)
(cd runner && uv sync --frozen --python 3.12 --group practice)
```

`./scripts/setup_env.sh pip` creates the policy venv using an installed `python3.12` and pip, then uses uv for the simulator and runner. On a minimal Debian/Ubuntu host, install the OpenCV/EGL libraries with `sudo apt-get install libgl1 libglib2.0-0 libegl1`. CPU-only Linux rendering also needs OSMesa (`libosmesa6`).

### 2. Download the pinned weights

```bash
python scripts/download_weights.py --out ./weights
```

This downloads **`Zzc66/sc-combo@6069ba390f2ef8a10a7d2a0b4bff56e0b5b59a1d`**. Keep the layout intact:

```text
weights/
├── b3/                        # v13 perception and order weights
├── lang_llm/                  # Qwen3-4B, shared by both policies
├── config.json                # CAP v1 checkpoint configuration
├── perception_resnet.safetensors
├── perception_convnext.safetensors
└── lang_order.safetensors     # Plus the other files in the published snapshot
```

The policies honor `RC_WEIGHTS_DIR`, defaulting to `/weights` in the official image. The native scripts select `./weights`. For separate research use, `python scripts/download_weights.py --standalone` fetches **`ZIDONG25/CAP-v4@fba3063bb1044ad8151e0c6f82ed92e571079365`** into `weights-standalone/`. That standalone snapshot is **not the complete 97.39 router bundle**.

### 3A. Offline smoke test

After downloading, no internet is needed for inference:

```bash
python scripts/verify_policy.py
python scripts/selftest.py --weights ./weights
```

The first checks all frozen policy ASTs and data hashes. The second loads the real router, calls `act()` on the supplied observation, and checks the SDK HTTP contract. A successful run ends in **`10 passed`** and **`ALL PASS`**. A `CONTRACT ONLY` result does not count as a policy pass.

### 3B. Native end-to-end simulation

```bash
./scripts/run_demo.sh
# Same two public tasks, four seeds, with the LiDAR-scanned venue background:
./scripts/run_demo.sh --room real_cell
# One judged-settings episode:
./scripts/run_demo.sh --tasks bolt_to_tray --seeds 0 --judged
```

This launches the engine on `127.0.0.1:8090`, the policy on `127.0.0.1:8080`, and the official `rc_runner.practice` client. Default tasks are `bolt_to_tray,bolt_and_nut_to_fixture`, seeds `0-3`. Logs, per-step journals and `results.json` go under `runs/`. Both child servers are stopped when the script exits. Occupied ports cause an error; choose `--engine-port` and `--policy-port` to run alongside existing services.

`MUJOCO_GL` defaults to `egl` on Linux with NVIDIA, `osmesa` on CPU-only Linux and `cgl` on macOS. On shared GPUs set `CUDA_VISIBLE_DEVICES` for the policy and, if needed, `MUJOCO_EGL_DEVICE_ID` for the engine. `--judged` applies the official episode settings, including the 90-second cumulative action-time budget; slower CPU demos should use the default native mode. Native execution does not reproduce the official container sandbox or hardware.

To use an existing engine or inspect the HTTP service independently:

```bash
python scripts/serve_policy.py --weights ./weights --host 127.0.0.1 --port 8080
# In another terminal: curl http://127.0.0.1:8080/readyz
```

The server exposes `/health` and `/healthz` for liveness, `/readyz` for completed loading, and `/act` with the official episode/step echoes.

### 3C. Official judged-container reproduction

The clean showcase repository passes the official static checker, with warnings about development-only dependencies and vendored tooling. For a smaller, warning-free judged context, export the policy-only tree; its Python code and manifest are identical to this repository:

```bash
python scripts/export_submission.py --out /tmp/cap-9739-submission --git
runner/.venv/bin/python -m rc_checks repo /tmp/cap-9739-submission \
  --release runtime/release.json

docker build -t cap-rc-engine engine/
docker run -d --rm --name cap-rc-engine -p 127.0.0.1:8090:8090 \
  --gpus all -e MUJOCO_GL=egl -e NVIDIA_DRIVER_CAPABILITIES=all cap-rc-engine

runner/.venv/bin/python -m practice run \
  --repo /tmp/cap-9739-submission \
  --model https://huggingface.co/Zzc66/sc-combo \
  --revision 6069ba390f2ef8a10a7d2a0b4bff56e0b5b59a1d \
  --release runtime/release.json --tasks bolt_to_tray,bolt_and_nut_to_fixture \
  --seeds 0-3 --judged

docker stop cap-rc-engine
```

This uses the digest-pinned **`rc-policy-v13`** image and the supplied platform locks. The image supplies its own SDK; the submission entry point remains **`router:RouterPolicy`**. Use a fresh export directory each time. On macOS, use the native engine and `--gpus none` for the policy container; expect CPU inference to be slow. See the original [practice guide](docs/PRACTICE.md), [submission contract](docs/SUBMIT.md) and [known issues](docs/KNOWN-ISSUES.md).

## Team and acknowledgements

**Stephen's children:** Zidong Chen · Zecheng Zhu · Jesse Zhang · BilltheTsar.

Thanks to the AI Engine Reality Check organizers for the competition, simulator, SDK and public practice assets; the Qwen team for Qwen3-4B; and the contributors behind MuJoCo, Universal Robots/UR meshes, Robotiq, robosuite and Project Sim / Kaedim's SimReady assets.

CAP code is released under the **[MIT License](LICENSE)**. Vendored assets and dependencies retain their own licenses and attribution. The contestant pack does not supply a blanket code license; the root MIT license applies to CAP and does not relicense that pack. See [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt) and the preserved `LICENSE*` / `VENDORED.md` files.
