# SONIC Custom BVH Data Preprocess

This note records the pre-finetune data path for custom BVH motions.

## Standard Directories

```text
data/custom_bvh/
data/custom_g1_csv/
data/custom_motion_lib/robot/
data/custom_motion_lib/robot_filtered/
data/custom_motion_lib/reports/
tools/
```

`data/` is a symlink to the external asset root, so generated data stays out of Git.

## Repository Capability Check

The repository contains:

- `gear_sonic/data_process/extract_soma_joints_from_bvh.py`
  - BVH -> SOMA-joint PKL.
  - Output fields include `soma_joints`, `soma_root_quat`, `soma_transl`, `fps`.
  - This is for the SOMA encoder route, such as `sonic_bones_seed`, not the preferred small-data `sonic_release` finetune path.

- `gear_sonic/data_process/convert_soma_csv_to_motion_lib.py`
  - G1 CSV / deploy PKL -> SONIC `motion_lib` PKL.
  - Supports flat Bones-SEED-style CSV files and SOMA-style `joint_pos.csv`, `body_pos.csv`, `body_quat.csv` directories.
  - Important args confirmed from source: `--input`, `--output`, `--fps`, `--fps_source`, `--individual`, `--num_workers`.
  - Required output fields for training include `root_trans_offset`, `pose_aa`, `dof`, `root_rot`, `fps`.

- `gear_sonic/data_process/filter_and_copy_bones_data.py`
  - Filters and copies motion-lib PKLs.
  - Important args confirmed from source: `--source`, `--dest`, `--filter-keywords`, `--dry-run`, `--verbose`, `--add-keywords`, `--workers`, `--filter_file`.

The repository does **not** contain a complete BVH -> Unitree G1 29-DoF CSV retargeter.
Use an external retargeter, such as SOMA Retargeter, for:

```text
BVH -> Unitree G1 29-DoF CSV
```

The external retarget output must be acceptable to `convert_soma_csv_to_motion_lib.py`, either:

1. Flat Bones-SEED-style CSVs with:
   - `Frame`
   - `root_translateX`, `root_translateY`, `root_translateZ`
   - `root_rotateX`, `root_rotateY`, `root_rotateZ`
   - 29 `*_dof` columns in G1 MuJoCo actuator order
   - positions in centimeters, angles in degrees

2. SOMA-style per-motion directories with:
   - `joint_pos.csv`
   - `body_pos.csv`
   - `body_quat.csv`

## Current BVH Check Result

Run:

```bash
python tools/check_bvh.py --input data/custom_bvh
```

Report:

```text
data/custom_motion_lib/reports/bvh_check_report.json
```

Current result after trimming the first initialization frame:

```text
total=6
OK=6
WARN=0
BAD=0
```

All six BVH files parse structurally, with:

- `fps` approximately 120
- frame counts matching the header
- 72 motion channels
- 23 skeleton joints
- centimeter-like root translation units
- no missing common joints detected by name

The raw files had a first-frame root jump. The original copies were kept in:

```text
data/custom_bvh_raw_first_frame_jump/
```

The fixed copies are in:

```text
data/custom_bvh/
```

## Retarget And Conversion Result

SOMA Retargeter was run with GPU access and wrote six G1 CSV files to:

```text
data/custom_g1_csv/
```

The converter command used:

```bash
python gear_sonic/data_process/convert_soma_csv_to_motion_lib.py \
  --input data/custom_g1_csv \
  --output data/custom_motion_lib/robot \
  --fps 30 \
  --fps_source 120 \
  --individual \
  --num_workers 8
```

Generated and checked:

```text
data/custom_motion_lib/robot/           6 PKLs, OK
data/custom_motion_lib/robot_filtered/  6 PKLs, OK
```

Reports:

```text
data/custom_motion_lib/reports/bvh_check_report.json
data/custom_motion_lib/reports/motion_lib_check_report.json
data/custom_motion_lib/reports/motion_lib_filtered_check_report.json
data/custom_motion_lib/reports/filter_report.json
```

## Replay Verification

Headless replay video command:

```text
data/custom_motion_lib/reports/replay_command.sh
```

It writes:

```text
/data/xhy/GR00T-WholeBodyControl/data/custom_motion_lib/reports/custom_replay_6env_gpu3.mp4
```

The current command uses GPU 3 by default and records all six custom motions in
one 2x3 tiled replay video (`num_envs=6`). The replay video writer tiles every
environment camera frame, so the output is suitable for checking all custom
motions in one pass. Override `REPLAY_NUM_ENVS`, `REPLAY_CAMERA_OFFSET`, or
`REPLAY_VIDEO` from the shell when a single-motion or alternate-camera check is
needed.

During replay, inspect:

- whether the robot can stand and track the motion
- foot penetration
- root height
- forward/backward direction
- left/right mirroring
- joint jitter
- immediate falling
- severe foot sliding
- joint-limit or impossible postures

## Smoke-Test Finetune Command

Smoke-test command, not executed:

```text
data/custom_motion_lib/reports/finetune_command.sh
```

For `sonic_release/last.pt` finetuning, use:

```text
+manager_env.commands.motion.motion_lib_cfg.motion_file=data/custom_motion_lib/robot_filtered
+manager_env.commands.motion.motion_lib_cfg.smpl_motion_file=data/smpl_filtered
```

Do not set `soma_motion_file` for the `sonic_release` route.

## Next Required Action

Run headless replay manually, then inspect the generated video before starting smoke-test finetuning:

```bash
bash data/custom_motion_lib/reports/replay_command.sh
```
