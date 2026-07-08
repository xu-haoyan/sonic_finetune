#!/usr/bin/env python3
"""Check BVH files before SONIC motion retargeting."""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import re
from statistics import mean


COMMON_JOINTS = [
    "Hips",
    "Spine",
    "Head",
    "LeftArm",
    "RightArm",
    "LeftLeg",
    "RightLeg",
    "LeftFoot",
    "RightFoot",
]


def iter_bvh_files(path: Path) -> list[Path]:
    if path.is_file():
        return [path] if path.suffix.lower() == ".bvh" else []
    return sorted(path.rglob("*.bvh"))


def parse_bvh(path: Path) -> dict:
    result = {
        "path": str(path),
        "status": "OK",
        "errors": [],
        "warnings": [],
        "frames_header": None,
        "motion_rows": 0,
        "frame_time": None,
        "fps": None,
        "channel_count": 0,
        "joint_count": 0,
        "joint_names": [],
        "missing_common_joints": [],
        "root_position_min": None,
        "root_position_max": None,
        "root_position_range": None,
        "unit_guess": "unknown",
        "max_root_jump": None,
        "max_root_jump_frame": None,
        "has_nan_or_inf": False,
    }

    try:
        lines = path.read_text(errors="replace").splitlines()
    except Exception as exc:  # noqa: BLE001
        result["errors"].append(f"file_unreadable: {exc}")
        return finish_status(result)

    if not any(line.strip() == "HIERARCHY" for line in lines):
        result["warnings"].append("missing HIERARCHY marker")

    motion_idx = next((i for i, line in enumerate(lines) if line.strip() == "MOTION"), None)
    if motion_idx is None:
        result["errors"].append("missing MOTION marker")
        return finish_status(result)

    header_lines = lines[:motion_idx]
    for line in header_lines:
        stripped = line.strip()
        joint_match = re.match(r"^(ROOT|JOINT)\s+(\S+)", stripped)
        if joint_match:
            result["joint_names"].append(joint_match.group(2))
        if stripped.startswith("CHANNELS"):
            parts = stripped.split()
            if len(parts) >= 2:
                try:
                    result["channel_count"] += int(parts[1])
                except ValueError:
                    result["errors"].append(f"invalid CHANNELS line: {stripped}")

    result["joint_count"] = len(result["joint_names"])
    joint_set = set(result["joint_names"])
    result["missing_common_joints"] = [name for name in COMMON_JOINTS if name not in joint_set]
    if result["missing_common_joints"]:
        result["warnings"].append(
            "missing common joints: " + ", ".join(result["missing_common_joints"])
        )

    frames_idx = None
    frame_time_idx = None
    for i in range(motion_idx + 1, min(len(lines), motion_idx + 10)):
        stripped = lines[i].strip()
        if stripped.startswith("Frames:"):
            frames_idx = i
            try:
                result["frames_header"] = int(stripped.split(":", 1)[1].strip())
            except ValueError:
                result["errors"].append(f"invalid Frames line: {stripped}")
        elif stripped.startswith("Frame Time:"):
            frame_time_idx = i
            try:
                result["frame_time"] = float(stripped.split(":", 1)[1].strip())
                if result["frame_time"] > 0:
                    result["fps"] = 1.0 / result["frame_time"]
                else:
                    result["errors"].append("Frame Time must be positive")
            except ValueError:
                result["errors"].append(f"invalid Frame Time line: {stripped}")

    if frames_idx is None:
        result["errors"].append("missing Frames line")
    if frame_time_idx is None:
        result["errors"].append("missing Frame Time line")
    if result["errors"]:
        return finish_status(result)

    motion_start = frame_time_idx + 1
    motion_lines = [line.strip() for line in lines[motion_start:] if line.strip()]
    result["motion_rows"] = len(motion_lines)
    if result["frames_header"] != result["motion_rows"]:
        result["errors"].append(
            f"frame count mismatch: header={result['frames_header']} rows={result['motion_rows']}"
        )

    root_positions: list[list[float]] = []
    for row_idx, line in enumerate(motion_lines):
        parts = line.split()
        if len(parts) != result["channel_count"]:
            result["errors"].append(
                f"channel count mismatch at row {row_idx}: "
                f"expected={result['channel_count']} actual={len(parts)}"
            )
            continue
        try:
            values = [float(v) for v in parts]
        except ValueError:
            result["errors"].append(f"non numeric motion value at row {row_idx}")
            continue
        if any(math.isnan(v) or math.isinf(v) for v in values):
            result["has_nan_or_inf"] = True
            result["errors"].append(f"NaN/Inf motion value at row {row_idx}")
        if len(values) >= 3:
            root_positions.append(values[:3])

    if root_positions:
        mins = [min(p[i] for p in root_positions) for i in range(3)]
        maxs = [max(p[i] for p in root_positions) for i in range(3)]
        ranges = [maxs[i] - mins[i] for i in range(3)]
        result["root_position_min"] = mins
        result["root_position_max"] = maxs
        result["root_position_range"] = ranges

        max_abs = max(max(abs(v) for v in p) for p in root_positions)
        max_range = max(ranges)
        if max_abs > 20 or max_range > 20:
            result["unit_guess"] = "centimeter_likely"
        elif max_abs < 5 and max_range < 5:
            result["unit_guess"] = "meter_likely"
        else:
            result["unit_guess"] = "ambiguous"

        jumps = []
        for prev, curr in zip(root_positions, root_positions[1:]):
            jumps.append(math.sqrt(sum((curr[i] - prev[i]) ** 2 for i in range(3))))
        if jumps:
            result["max_root_jump"] = max(jumps)
            result["max_root_jump_frame"] = int(jumps.index(result["max_root_jump"]) + 1)
            avg_jump = mean(jumps)
            unit_jump_bad = 100.0 if result["unit_guess"] == "centimeter_likely" else 1.0
            if result["max_root_jump"] > unit_jump_bad and result["max_root_jump"] > avg_jump * 20:
                result["errors"].append(
                    f"large root jump: max={result['max_root_jump']:.6g}, mean={avg_jump:.6g}"
                )

    if result["fps"] is not None:
        common_fps = [24, 25, 30, 50, 60, 100, 120]
        if not any(abs(result["fps"] - fps) < 0.25 for fps in common_fps):
            result["warnings"].append(f"uncommon FPS: {result['fps']:.6g}")

    return finish_status(result)


def finish_status(result: dict) -> dict:
    if result["errors"]:
        result["status"] = "BAD"
    elif result["warnings"]:
        result["status"] = "WARN"
    else:
        result["status"] = "OK"
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description="Check BVH files for SONIC preprocessing")
    parser.add_argument("--input", required=True, help="BVH file or directory")
    parser.add_argument(
        "--report",
        default="data/custom_motion_lib/reports/bvh_check_report.json",
        help="JSON report path",
    )
    args = parser.parse_args()

    input_path = Path(args.input)
    files = iter_bvh_files(input_path)
    results = [parse_bvh(path) for path in files]
    summary = {
        "input": str(input_path),
        "total": len(results),
        "ok": sum(r["status"] == "OK" for r in results),
        "warn": sum(r["status"] == "WARN" for r in results),
        "bad": sum(r["status"] == "BAD" for r in results),
        "files": results,
    }

    report_path = Path(args.report)
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n")

    print(f"BVH files: {summary['total']} OK={summary['ok']} WARN={summary['warn']} BAD={summary['bad']}")
    for item in results:
        fps_text = f"{item['fps']:.3f}" if item["fps"] is not None else "None"
        print(
            f"{item['status']:4} {Path(item['path']).name}: "
            f"frames={item['frames_header']} fps={fps_text} "
            f"joints={item['joint_count']} channels={item['channel_count']} "
            f"unit={item['unit_guess']} max_jump={item['max_root_jump']}"
        )
        for message in item["errors"]:
            print(f"      ERROR: {message}")
        for message in item["warnings"]:
            print(f"      WARN: {message}")
    print(f"Report: {report_path}")
    return 1 if summary["bad"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
