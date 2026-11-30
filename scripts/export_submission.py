#!/usr/bin/env python3
"""Export only the frozen policy for the official code-only checker and judged image."""
from __future__ import annotations
import argparse
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True, help="New directory; existing directories are never overwritten")
    parser.add_argument("--git", action="store_true", help="Create the local commit required by the official practice CLI")
    args = parser.parse_args()
    out = args.out.expanduser().resolve()
    out.mkdir(parents=True, exist_ok=False)
    for name in ("router.py", "manifest.json", "LICENSE", "THIRD_PARTY_NOTICES.txt", "policy", "policy13"):
        src = ROOT / name
        if src.is_dir():
            shutil.copytree(src, out / name, ignore=shutil.ignore_patterns("__pycache__", "*.pyc", "*.pyo"))
        else:
            shutil.copy2(src, out / name)
    if args.git:
        subprocess.run(["git", "init", "-q", "-b", "main", str(out)], check=True)
        subprocess.run(["git", "-C", str(out), "add", "."], check=True)
        subprocess.run(["git", "-C", str(out), "-c", "user.name=CAP export", "-c", "user.email=cap-export@localhost", "commit", "-qm", "Frozen 97.39 CAP policy"], check=True)
    print(out)

if __name__ == "__main__":
    main()
