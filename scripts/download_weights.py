#!/usr/bin/env python3
"""Download an immutable published model snapshot; never fetch during policy inference."""
from __future__ import annotations
import argparse
from pathlib import Path

COMBO = ("Zzc66/sc-combo", "6069ba390f2ef8a10a7d2a0b4bff56e0b5b59a1d")
STANDALONE = ("ZIDONG25/CAP-v4", "fba3063bb1044ad8151e0c6f82ed92e571079365")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=None, help="Default: weights (combo), weights-standalone (standalone)")
    parser.add_argument("--standalone", action="store_true", help="Download CAP-v4 separately; it is not the complete router snapshot")
    args = parser.parse_args()
    from huggingface_hub import snapshot_download
    repo, revision = STANDALONE if args.standalone else COMBO
    dest = (args.out or Path("weights-standalone" if args.standalone else "weights")).expanduser().resolve()
    path = snapshot_download(repo_id=repo, revision=revision, local_dir=str(dest))
    print(f"Downloaded {repo}@{revision} to {path}")

if __name__ == "__main__":
    main()
