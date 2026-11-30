#!/usr/bin/env python3
"""Serve the root manifest's frozen policy using the official schema-v3 HTTP contract."""
from __future__ import annotations
import argparse
import importlib
import json
import os
from pathlib import Path
import sys
import threading
from contextlib import asynccontextmanager

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))


def create_app(manifest: Path, weights: Path):
    from fastapi import FastAPI, Request
    from fastapi.responses import JSONResponse
    from rc_sdk.contract import CAPABILITIES, CONTRACT, SCHEMA_VERSION, check_manifest_schema, observation_error
    spec = json.loads(manifest.read_text())
    check_manifest_schema(spec)
    module, name = spec["entry_point"].split(":", 1)
    os.environ["RC_WEIGHTS_DIR"] = str(weights.resolve())
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")
    state = {"policy": None, "error": None}
    lock = threading.Lock()  # The policy holds episode state: serialize requests.

    def load():
        try:
            policy = getattr(importlib.import_module(module), name)()
            policy.load()
            state["policy"] = policy
        except Exception:
            import traceback
            traceback.print_exc()
            state["error"] = "policy failed to load; see server log"

    @asynccontextmanager
    async def lifespan(app):
        threading.Thread(target=load, daemon=True).start()
        yield

    app = FastAPI(lifespan=lifespan)

    @app.get("/health")
    @app.get("/healthz")
    def health():
        return {}

    @app.get("/readyz")
    def ready():
        body = {"ready": state["policy"] is not None, "contract": CONTRACT,
                "schema_version": SCHEMA_VERSION, "capabilities": dict(CAPABILITIES)}
        if state["error"]:
            body["error"] = state["error"]
        return body

    # Assign the concrete annotation because Request is imported inside the factory.
    async def act(request):
        if state["policy"] is None:
            return JSONResponse({"error": "policy not ready"}, status_code=503)
        try:
            obs = json.loads(await request.body())
        except (ValueError, UnicodeError):
            return JSONResponse({"error": "invalid JSON"}, status_code=400)
        error = observation_error(obs)
        if error:
            return JSONResponse({"error": error}, status_code=400)
        try:
            from starlette.concurrency import run_in_threadpool
            def infer():
                with lock:
                    return state["policy"].act(obs)
            action = await run_in_threadpool(infer)
        except Exception:
            import traceback
            traceback.print_exc()
            return JSONResponse({"error": "policy act failed; see server log"}, status_code=500)
        return JSONResponse({"episode_id": obs["episode_id"], "step": obs["step"], "action": action},
                            headers={"X-RC-Episode-Id": str(obs["episode_id"]), "X-RC-Step": str(obs["step"])})
    act.__annotations__["request"] = Request
    app.post("/act")(act)
    return app


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--weights", type=Path, default=Path(os.environ.get("RC_WEIGHTS_DIR", str(ROOT / "weights")) ))
    args = parser.parse_args()
    if not args.weights.is_dir():
        parser.error(f"weights directory missing: {args.weights}; run scripts/download_weights.py first")
    import uvicorn
    uvicorn.run(create_app(ROOT / "manifest.json", args.weights), host=args.host, port=args.port, access_log=False)

if __name__ == "__main__":
    main()
