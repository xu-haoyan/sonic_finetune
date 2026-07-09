#!/usr/bin/env python3
"""Convert G1 radian CSV files to SONIC motion_lib PKLs.

Expected CSV format:
  root_pos_x(m), root_pos_y(m), root_pos_z(m),
  root_rot_w, root_rot_x, root_rot_y, root_rot_z,
  dof_<joint>_joint(rad) for the 29 G1 joints.
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
from scipy.spatial import transform

from gear_sonic.data_process.convert_soma_csv_to_motion_lib import (
    BONES_CSV_JOINT_NAMES,
    DOF_AXIS,
    NUM_BODIES,
)


ROOT_COLS = ["root_pos_x(m)", "root_pos_y(m)", "root_pos_z(m)"]
QUAT_COLS_WXYZ = ["root_rot_w", "root_rot_x", "root_rot_y", "root_rot_z"]
JOINT_COLS = ["dof_" + name.removesuffix("_dof") + "(rad)" for name in BONES_CSV_JOINT_NAMES]


def convert_csv(csv_path: Path, out_path: Path, fps: int) -> dict:
    data = pd.read_csv(csv_path)
    required = [*ROOT_COLS, *QUAT_COLS_WXYZ, *JOINT_COLS]
    missing = [col for col in required if col not in data.columns]
    if missing:
        raise ValueError(f"missing columns: {missing[:8]} total={len(missing)}")

    root_pos = data[ROOT_COLS].to_numpy(dtype=np.float32)
    root_quat_wxyz = data[QUAT_COLS_WXYZ].to_numpy(dtype=np.float32)
    quat_norm = np.linalg.norm(root_quat_wxyz, axis=1, keepdims=True)
    root_quat_wxyz = root_quat_wxyz / np.maximum(quat_norm, 1e-8)
    root_quat_xyzw = root_quat_wxyz[:, [1, 2, 3, 0]]

    dof = data[JOINT_COLS].to_numpy(dtype=np.float32)
    frames = int(dof.shape[0])
    pose_aa = np.zeros((frames, NUM_BODIES, 3), dtype=np.float32)
    pose_aa[:, 1:NUM_BODIES, :] = DOF_AXIS[None, :, :] * dof[:, :, None]
    pose_aa[:, 0, :] = transform.Rotation.from_quat(root_quat_xyzw).as_rotvec().astype(
        np.float32
    )

    entry = {
        "root_trans_offset": root_pos.astype(np.float32),
        "pose_aa": pose_aa.astype(np.float32),
        "dof": dof.astype(np.float32),
        "root_rot": root_quat_xyzw.astype(np.float32),
        "smpl_joints": np.zeros((frames, 24, 3), dtype=np.float32),
        "fps": fps,
    }

    out_path.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump({csv_path.stem: entry}, out_path, compress=True)

    jumps = np.linalg.norm(np.diff(root_pos, axis=0), axis=1) if frames > 1 else np.array([])
    return {
        "csv": str(csv_path),
        "pkl": str(out_path),
        "motion": csv_path.stem,
        "frames": frames,
        "fps": fps,
        "max_root_jump_m": float(jumps.max()) if jumps.size else 0.0,
        "max_root_jump_index": int(jumps.argmax()) if jumps.size else None,
        "max_abs_dof_rad": float(np.max(np.abs(dof))) if dof.size else 0.0,
    }


def iter_csvs(inputs: list[Path]) -> list[Path]:
    csvs: list[Path] = []
    for item in inputs:
        if item.is_file() and item.suffix == ".csv":
            csvs.append(item)
        elif item.is_dir():
            csvs.extend(sorted(item.rglob("*.csv")))
        else:
            raise FileNotFoundError(item)
    return sorted(dict.fromkeys(csvs))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", nargs="+", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--base-dir", type=Path, default=None)
    parser.add_argument("--fps", type=int, default=30)
    parser.add_argument("--report", type=Path, default=None)
    args = parser.parse_args()

    csvs = iter_csvs(args.input)
    if not csvs:
        raise SystemExit("No CSV files found")

    base_dir = (
        args.base_dir.resolve()
        if args.base_dir
        else Path(os.path.commonpath([str(path.resolve()) for path in csvs]))
    )
    results = []
    failures = []
    for csv_path in csvs:
        try:
            rel = csv_path.resolve().relative_to(base_dir)
        except ValueError:
            rel = Path(csv_path.name)
        out_path = args.output / rel.with_suffix(".pkl")
        try:
            results.append(convert_csv(csv_path, out_path, args.fps))
        except Exception as exc:  # noqa: BLE001
            failures.append({"csv": str(csv_path), "error": str(exc)})

    report = {
        "input_count": len(csvs),
        "converted": len(results),
        "failed": len(failures),
        "output": str(args.output),
        "base_dir": str(base_dir),
        "results": results,
        "failures": failures,
    }

    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")

    print(json.dumps({k: report[k] for k in ["input_count", "converted", "failed", "output"]}, indent=2))
    if failures:
        for failure in failures[:20]:
            print(f"FAILED {failure['csv']}: {failure['error']}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
