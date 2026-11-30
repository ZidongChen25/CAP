# Frozen policy and reproducibility

## What is preserved

The reference is the team's router submission `80983a39049668945f4b840c7a58f8dae053d1a8`
(`router-374-h3b`). The release uses the same `router:RouterPolicy` entry point,
`DEFAULT = "B13"`, and `ROUTE = {"3": "B"}`. There are no alternative policy branches
in this showcase. The historical names in the router's loader table are retained
for strict AST parity, but only the configured `policy13` and `policy` packages are
bundled. Leave `RC_ROUTE` unset for the submitted behavior.

- `policy13/`: comments and docstrings restored from `ababd92:cap_policy/policy/`.
  The original `geo_ik_policy.py` maps to the submission's `entry.py`; the submission's
  `geo_ik_policy.py` compatibility import is preserved. The two weight-path changes
  match the submission: the perception root is `$RC_WEIGHTS_DIR/b3`, and the language
  model is its sibling `$RC_WEIGHTS_DIR/lang_llm`. A `pass` is retained in the
  docstring-only `NoClearPath` class to match the stripped submission's AST exactly.
- `policy/`: all 17 Python files match `d722ea4:policy/` after removing docstrings,
  so their original text is restored. Some original files already had few comments.
- `router.py`: documentation is updated; its executable AST is unchanged, including
  fallback handling, thread limits, diagnostic output and language-model sharing.
- Policy data and `manifest.json` are byte-identical to the frozen submission.

[`provenance/policy_ast.json`](provenance/policy_ast.json) records hashes of all 47
Python ASTs and 12 data/manifest files. `python scripts/verify_policy.py` strips
only actual module/class/function docstrings, ignores source-location attributes,
and checks the ASTs. It does not rename variables, reorder code or normalize away
executable differences. Comments are naturally absent from Python ASTs.

The fresh release does not include old Git history. A complete historical mirror
was retained locally before replacing CAP's remote branches. No other repository
was changed.

## Observation-to-action path

1. The router chooses the fixed task policy. Both policies load vision checkpoints
   and the same Qwen3-4B files. Identical `from_pretrained` calls are cached so the
   language model occupies memory once.
2. The policy reads three current RGB views, goal views, the instruction and joint
   proprioception. Learned keypoints and goal differences estimate the fixture,
   part types, poses and destinations. Calibration geometry is stored in `data/`.
3. Rules and Qwen grounding resolve which visible parts the instruction names and
   the order of operations. The language model scores structured candidate goals;
   it does not directly emit robot motor commands.
4. The planner constructs grasp, transport and placement operations. Analytical
   UR12e kinematics converts geometric targets into joint targets. Alignment and
   placement checks feed later observations back into the plan.
5. The policy emits `joint_delta` or chunks of up to 16 actions. The official runner
   applies the contract boundary and the engine enforces its safety limits.

## Calibration and real-arm scope

The source includes real-camera calibration, nominal fixture assumptions, gripper
geometry, conservative movement and recovery code. Those are part of the frozen
policy, not a general guarantee of transfer to an arbitrary robot cell. The native
simulator's `real_cell` is a scanned visual environment, not physical hardware.
The public benchmark and this release's validation exercise simulation; the final
leaderboard score is distinct from any physical-arm outcome.

## Runtime and dependencies

The official `runtime/release.json` pins `rc-policy-v13` by image digest and contains
platform package information. The engine and runner retain their supplied
`pyproject.toml` and `uv.lock`; native policy dependencies are in
`requirements-policy.txt`. These are different environments: in particular,
policy NumPy and engine NumPy versions differ intentionally. The policy also
requires MuJoCo for its own kinematic and swept-volume models, built from
calibration geometry and visually estimated parts; it does not import the
engine or read the running simulator's state.

CUDA is selected when available. The unchanged policy falls back to CPU, not MPS,
on macOS. Native execution is useful for inspection and development, while the
judged Docker route additionally supplies the runtime loader, offline sandbox,
fixed package set and mounted weights. Neither native public runs nor public
container practice can reproduce four unavailable hidden tasks.

The new HTTP wrapper adapts the official FastAPI example: liveness is immediate,
readiness follows background model loading, request schemas are checked, and
responses echo episode and step in the body and headers. Inference requests are
serialized because the frozen policy retains episode state. No policy logic is
patched by the wrapper.
