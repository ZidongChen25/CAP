#!/usr/bin/env python3
"""Verify executable AST and data hashes against the frozen 97.39 submission receipt."""
from __future__ import annotations
import ast
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
class NoDocs(ast.NodeTransformer):
    def clean(self, node):
        self.generic_visit(node)
        if node.body and isinstance(node.body[0], ast.Expr) and isinstance(node.body[0].value, ast.Constant) and isinstance(node.body[0].value.value, str):
            node.body.pop(0)
        return node
    visit_Module = visit_FunctionDef = visit_AsyncFunctionDef = visit_ClassDef = clean

def canonical_ast(source):
    """Serialize AST fields directly: ast.dump formatting differs in Python 3.12/3.13."""
    def encode(value):
        if isinstance(value, ast.AST):
            return [type(value).__name__, {key: encode(item) for key, item in ast.iter_fields(value)}]
        if isinstance(value, list):
            return [encode(item) for item in value]
        return value
    tree = NoDocs().visit(ast.parse(source))
    return json.dumps(encode(tree), sort_keys=True, separators=(",", ":"), default=repr)


def main():
    receipt = json.loads((ROOT / 'docs/provenance/policy_ast.json').read_text())
    expected = {item['path'] for item in receipt['files']}
    actual = {'router.py'} | {p.relative_to(ROOT).as_posix() for name in ('policy', 'policy13') for p in (ROOT / name).rglob('*.py')}
    if actual != expected:
        raise SystemExit(f'Policy file set changed: {actual ^ expected}')
    for item in receipt['files']:
        source = (ROOT / item['path']).read_text()
        normalized = canonical_ast(source)
        digest = hashlib.sha256(normalized.encode()).hexdigest()
        if digest != item['ast_sha256']:
            raise SystemExit(f'AST MISMATCH: {item["path"]}')
    for item in receipt.get('data', []):
        if hashlib.sha256((ROOT / item['path']).read_bytes()).hexdigest() != item['sha256']:
            raise SystemExit(f'DATA MISMATCH: {item["path"]}')
    print(f'PASS: {len(expected)} Python ASTs and {len(receipt.get("data", []))} data/manifest files match {receipt["reference"]} (docstrings ignored)')

if __name__ == '__main__':
    main()
