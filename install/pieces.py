#!/usr/bin/env python3
"""pieces.py — inspects and validates install/pieces.tsv for void-retroid-pocket6.

Usage:
  python3 install/pieces.py --list
  python3 install/pieces.py --check
"""
import os
import subprocess
import sys

COLS = ("id", "machines", "stage", "how", "installer", "doc", "sources", "installs", "undo")
OWNED_ROOTS = ("common/", "rp6/", "lib/", "install/")


def repo_root() -> str:
    return os.path.dirname(os.path.dirname(os.path.realpath(__file__)))


def load_pieces(root: str):
    path = os.path.join(root, "install", "pieces.tsv")
    pieces = []
    with open(path, encoding="utf-8") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.rstrip("\n")
            if not line or line.startswith("#") or line.startswith("id\t"):
                continue
            parts = line.split("\t")
            if len(parts) != len(COLS):
                raise ValueError(f"pieces.tsv:{lineno}: expected {len(COLS)} columns, got {len(parts)}")
            row = dict(zip(COLS, parts))
            row["_line"] = lineno
            pieces.append(row)
    return pieces


def expand_sources(root: str, spec: str) -> list[str]:
    if spec == "-":
        return []
    out = []
    for item in spec.split():
        full = os.path.join(root, item)
        if item.endswith("/"):
            if not os.path.isdir(full):
                raise ValueError(f"source directory missing: {item}")
            for d, _, files in os.walk(full):
                for fn in files:
                    if "__pycache__" in d or fn.endswith(".pyc"):
                        continue
                    out.append(os.path.relpath(os.path.join(d, fn), root))
        else:
            if not os.path.isfile(full):
                raise ValueError(f"source file missing: {item}")
            out.append(item)
    return out


def repo_files(root: str) -> list[str]:
    res = subprocess.run(
        ["git", "-C", root, "ls-files", "--cached", "--others", "--exclude-standard"],
        capture_output=True, text=True, check=False,
    )
    if res.returncode == 0 and res.stdout.strip():
        files = res.stdout.splitlines()
    else:
        files = []
        for top in OWNED_ROOTS:
            base = os.path.join(root, top)
            if not os.path.isdir(base):
                continue
            for d, _, fns in os.walk(base):
                for fn in fns:
                    files.append(os.path.relpath(os.path.join(d, fn), root))
    return sorted(f for f in files if f.startswith(OWNED_ROOTS) and "__pycache__" not in f)


def check(root: str) -> int:
    errors = []
    pieces = load_pieces(root)
    seen_ids = set()
    owners: dict[str, str] = {}

    for p in pieces:
        pid = p["id"]
        if pid in seen_ids:
            errors.append(f"duplicate piece id: {pid}")
        seen_ids.add(pid)
        if p["doc"] != "-" and not os.path.isfile(os.path.join(root, p["doc"])):
            errors.append(f"{pid}: missing doc {p['doc']}")
        if p["how"] in ("root", "user"):
            if p["installer"] == "-" or not os.path.isfile(os.path.join(root, p["installer"])):
                errors.append(f"{pid}: missing installer {p['installer']}")
        try:
            srcs = expand_sources(root, p["sources"])
        except ValueError as e:
            errors.append(f"{pid}: {e}")
            continue
        for s in srcs:
            if s in owners:
                errors.append(f"file owned by two pieces: {s} ({owners[s]} and {pid})")
            owners[s] = pid

    for f in repo_files(root):
        if f not in owners:
            errors.append(f"unowned file (add to install/pieces.tsv): {f}")

    if errors:
        for e in errors:
            print(f"!! {e}", file=sys.stderr)
        return 1
    print(f"   ok    pieces.tsv ({len(pieces)} pieces, {len(owners)} tracked files covered)")
    return 0


def main() -> int:
    root = repo_root()
    arg = sys.argv[1] if len(sys.argv) > 1 else "--list"
    if arg == "--check":
        return check(root)
    if arg == "--list":
        for p in load_pieces(root):
            print(f"{p['stage']:>2}  {p['id']:<20} {p['how']:<8} {p['doc']}")
        return 0
    print("usage: pieces.py [--list|--check]", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
