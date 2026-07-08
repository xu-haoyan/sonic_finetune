#!/usr/bin/env python3
"""Create BVH copies with joint names expected by SOMA Retargeter."""

from __future__ import annotations

import argparse
from pathlib import Path
import re


RENAMES = {
    "Spine3": "Chest",
    "Neck": "Neck1",
    "LeftUpLeg": "LeftLeg",
    "LeftLeg": "LeftShin",
    "RightUpLeg": "RightLeg",
    "RightLeg": "RightShin",
}


def iter_bvh_files(path: Path) -> list[Path]:
    if path.is_file():
        return [path] if path.suffix.lower() == ".bvh" else []
    return sorted(path.rglob("*.bvh"))


def rewrite_joint_names(text: str) -> str:
    pattern = re.compile(r"(?m)^(\s*(?:ROOT|JOINT)\s+)(\S+)(\s*)$")

    def replace(match: re.Match[str]) -> str:
        prefix, name, suffix = match.groups()
        return f"{prefix}{RENAMES.get(name, name)}{suffix}"

    return pattern.sub(replace, text)


def main() -> int:
    parser = argparse.ArgumentParser(description="Make SOMA-compatible BVH joint-name copies")
    parser.add_argument("--input", required=True, help="BVH file or directory")
    parser.add_argument("--output", required=True, help="Output file or directory")
    args = parser.parse_args()

    src_root = Path(args.input)
    dst_root = Path(args.output)
    files = iter_bvh_files(src_root)
    if not files:
        print(f"No BVH files found under {src_root}")
        return 1

    for src in files:
        dst = dst_root if src_root.is_file() else dst_root / src.relative_to(src_root)
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_text(rewrite_joint_names(src.read_text(errors="replace")))
        print(f"OK {src} -> {dst}")

    print(f"Done: {len(files)} BVH files written")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
