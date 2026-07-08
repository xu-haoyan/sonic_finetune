#!/usr/bin/env python3
"""Check SONIC motion_lib PKL files."""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import joblib
import numpy as np


REQUIRED_FIELDS = ["root_trans_offset", "pose_aa", "dof", "root_rot", "fps"]


def iter_pkl_files(path: Path) -> list[Path]:
    if path.is_file():
        return [path] if path.suffix == ".pkl" else []
    return sorted(path.rglob("*.pkl"))


def as_array(value):
    try:
        return np.asarray(value)
    except Exception:  # noqa: BLE001
        return None


def check_entry(path: Path, data: dict) -> dict:
    result = {
        "path": str(path),
        "status": "OK",
        "errors": [],
        "warnings": [],
        "fields": sorted(data.keys()) if isinstance(data, dict) else [],
        "frames": None,
        "fps": None,
        "shapes": {},
        "max_root_jump": None,
        "root_height_minmax": None,
        "max_abs_dof": None,
    }

    if not isinstance(data, dict):
        result["errors"].append("PKL payload is not a dict")
        return finish_status(result)

    missing = [field for field in REQUIRED_FIELDS if field not in data]
    if missing:
        result["errors"].append("missing fields: " + ", ".join(missing))
        return finish_status(result)

    arrays = {field: as_array(data[field]) for field in REQUIRED_FIELDS if field != "fps"}
    for field, arr in arrays.items():
        if arr is None:
            result["errors"].append(f"{field} cannot be converted to ndarray")
            continue
        result["shapes"][field] = list(arr.shape)
        if not np.isfinite(arr).all():
            result["errors"].append(f"{field} contains NaN/Inf")

    root = arrays.get("root_trans_offset")
    root_rot = arrays.get("root_rot")
    dof = arrays.get("dof")
    pose_aa = arrays.get("pose_aa")

    if root is not None:
        if root.ndim != 2 or root.shape[1] != 3:
            result["errors"].append(f"root_trans_offset shape should be (T, 3), got {root.shape}")
        else:
            result["frames"] = int(root.shape[0])
            if root.shape[0] >= 2:
                jumps = np.linalg.norm(np.diff(root, axis=0), axis=1)
                result["max_root_jump"] = float(np.max(jumps))
                if result["max_root_jump"] > 1.0:
                    result["errors"].append(f"large root jump: {result['max_root_jump']:.6g} m/frame")
            result["root_height_minmax"] = [float(np.min(root[:, 2])), float(np.max(root[:, 2]))]
            if result["root_height_minmax"][0] < -0.2 or result["root_height_minmax"][1] > 3.0:
                result["warnings"].append(
                    f"root height unusual: {result['root_height_minmax']}"
                )

    if root_rot is not None:
        if root_rot.ndim != 2 or root_rot.shape[1] != 4:
            result["errors"].append(f"root_rot shape should be (T, 4), got {root_rot.shape}")
        elif result["frames"] is not None and root_rot.shape[0] != result["frames"]:
            result["errors"].append("root_rot frame count does not match root_trans_offset")
        norms = np.linalg.norm(root_rot, axis=1) if root_rot.ndim == 2 else np.array([])
        if norms.size and np.max(np.abs(norms - 1.0)) > 0.05:
            result["warnings"].append("root_rot quaternion norms deviate from 1")

    if dof is not None:
        if dof.ndim != 2 or dof.shape[1] != 29:
            result["errors"].append(f"dof shape should be (T, 29) for G1, got {dof.shape}")
        elif result["frames"] is not None and dof.shape[0] != result["frames"]:
            result["errors"].append("dof frame count does not match root_trans_offset")
        if dof.size:
            result["max_abs_dof"] = float(np.max(np.abs(dof)))
            if result["max_abs_dof"] > math.pi * 2:
                result["errors"].append(
                    f"dof values look like degrees, max_abs={result['max_abs_dof']:.6g}"
                )

    if pose_aa is not None:
        if pose_aa.shape[0] != result["frames"]:
            result["errors"].append("pose_aa frame count does not match root_trans_offset")

    try:
        result["fps"] = float(data["fps"])
        if not 1 <= result["fps"] <= 240:
            result["errors"].append(f"fps unreasonable: {result['fps']}")
    except Exception:  # noqa: BLE001
        result["errors"].append("fps is not numeric")

    if result["frames"] is not None and result["frames"] < 10:
        result["errors"].append(f"motion too short: {result['frames']} frames")

    return finish_status(result)


def check_file(path: Path) -> list[dict]:
    try:
        payload = joblib.load(path)
    except Exception as exc:  # noqa: BLE001
        return [
            {
                "path": str(path),
                "status": "BAD",
                "errors": [f"failed to load PKL: {exc}"],
                "warnings": [],
            }
        ]

    if isinstance(payload, dict) and all(field in payload for field in REQUIRED_FIELDS):
        return [check_entry(path, payload)]

    if isinstance(payload, dict):
        results = []
        for key, value in payload.items():
            item_path = Path(f"{path}:{key}")
            results.append(check_entry(item_path, value))
        return results

    return [check_entry(path, payload)]


def finish_status(result: dict) -> dict:
    if result["errors"]:
        result["status"] = "BAD"
    elif result["warnings"]:
        result["status"] = "WARN"
    else:
        result["status"] = "OK"
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description="Check SONIC motion_lib PKLs")
    parser.add_argument("--input", required=True, help="PKL file or directory")
    parser.add_argument(
        "--report",
        default="data/custom_motion_lib/reports/motion_lib_check_report.json",
        help="JSON report path",
    )
    args = parser.parse_args()

    files = iter_pkl_files(Path(args.input))
    results = []
    for path in files:
        results.extend(check_file(path))

    summary = {
        "input": args.input,
        "total_entries": len(results),
        "total_files": len(files),
        "ok": sum(r["status"] == "OK" for r in results),
        "warn": sum(r["status"] == "WARN" for r in results),
        "bad": sum(r["status"] == "BAD" for r in results),
        "entries": results,
    }

    report_path = Path(args.report)
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n")

    print(
        f"motion_lib entries: {summary['total_entries']} "
        f"OK={summary['ok']} WARN={summary['warn']} BAD={summary['bad']}"
    )
    for item in results:
        print(
            f"{item['status']:4} {item['path']}: frames={item.get('frames')} "
            f"fps={item.get('fps')} dof={item.get('shapes', {}).get('dof')} "
            f"max_dof={item.get('max_abs_dof')} max_root_jump={item.get('max_root_jump')}"
        )
        for message in item.get("errors", []):
            print(f"      ERROR: {message}")
        for message in item.get("warnings", []):
            print(f"      WARN: {message}")
    print(f"Report: {report_path}")
    return 1 if summary["bad"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
