#!/usr/bin/env python3
"""Create BVH copies with the first motion frame removed."""

from __future__ import annotations

import argparse
from pathlib import Path


def iter_bvh_files(path: Path) -> list[Path]:
    if path.is_file():
        return [path] if path.suffix.lower() == ".bvh" else []
    return sorted(path.rglob("*.bvh"))


def trim_first_frame(src: Path, dst: Path) -> tuple[bool, str]:
    lines = src.read_text(errors="replace").splitlines(keepends=True)
    motion_idx = next((i for i, line in enumerate(lines) if line.strip() == "MOTION"), None)
    if motion_idx is None:
        return False, "missing MOTION"

    frames_idx = None
    frame_time_idx = None
    for i in range(motion_idx + 1, min(len(lines), motion_idx + 10)):
        stripped = lines[i].strip()
        if stripped.startswith("Frames:"):
            frames_idx = i
        elif stripped.startswith("Frame Time:"):
            frame_time_idx = i

    if frames_idx is None or frame_time_idx is None:
        return False, "missing Frames or Frame Time"

    try:
        frames = int(lines[frames_idx].split(":", 1)[1].strip())
    except ValueError:
        return False, "invalid Frames value"

    first_motion_idx = frame_time_idx + 1
    if frames < 2 or first_motion_idx >= len(lines):
        return False, "not enough motion frames"

    new_lines = list(lines)
    newline = "\n" if lines[frames_idx].endswith("\n") else ""
    new_lines[frames_idx] = f"Frames: {frames - 1}{newline}"
    del new_lines[first_motion_idx]

    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_text("".join(new_lines))
    return True, f"{frames}->{frames - 1}"


def main() -> int:
    parser = argparse.ArgumentParser(description="Trim first motion frame from BVH files")
    parser.add_argument("--input", required=True, help="BVH file or directory")
    parser.add_argument("--output", required=True, help="Output file or directory")
    args = parser.parse_args()

    src_root = Path(args.input)
    dst_root = Path(args.output)
    files = iter_bvh_files(src_root)
    if not files:
        print(f"No BVH files found under {src_root}")
        return 1

    ok = 0
    failed = 0
    for src in files:
        if src_root.is_file():
            dst = dst_root
        else:
            dst = dst_root / src.relative_to(src_root)
        success, message = trim_first_frame(src, dst)
        if success:
            ok += 1
            print(f"OK   {src} -> {dst} ({message})")
        else:
            failed += 1
            print(f"FAIL {src}: {message}")

    print(f"Done: {ok} trimmed, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
