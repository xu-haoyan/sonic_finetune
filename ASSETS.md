# SONIC Assets

This repository is intended to track code, configuration, scripts, and required small assets only.
Git does not track `data`, `sonic_release`, checkpoints, logs, W&B output, or other large training artifacts.

## What Git Tracks

Tracked:

- Source code
- Configuration files
- Helper scripts
- Documentation
- Required official robot assets, including STL/USD/mesh files outside local data/output folders

Not tracked:

- `data`
- `sonic_release`
- `sample_data`
- `bones_seed_smpl`
- `models`
- `checkpoints`
- `logs`, `logs_rl`, `logs_eval`
- `outputs`, `runs`, `multirun`
- `wandb`
- Training/model/data files such as `*.pt`, `*.pth`, `*.ckpt`, `*.pkl`, `*.h5`, `*.npy`, `*.npz`

## Server Layout

Recommended layout:

```text
/data/xhy/GR00T-WholeBodyControl
/data/xhy/sonic_assets/data
/data/xhy/sonic_assets/sonic_release
/data/xhy/sonic_runs
/data/xhy/wandb
/data/xhy/cache
/data/xhy/tmp
```

The repository keeps compatibility with upstream paths by using symlinks:

```text
/data/xhy/GR00T-WholeBodyControl/data -> /data/xhy/sonic_assets/data
/data/xhy/GR00T-WholeBodyControl/sonic_release -> /data/xhy/sonic_assets/sonic_release
```

Create or repair those links with:

```bash
scripts/setup_assets_links.sh /data/xhy/sonic_assets
```

Load local cache/W&B/temp settings with:

```bash
source /data/xhy/sonic_env_vars.sh
```

The official training checkpoint and SMPL data can be downloaded with:

```bash
python download_from_hf.py --training
```

Custom BVH or motion library data should live outside Git, for example:

```text
/data/xhy/sonic_assets/my_bvh
/data/xhy/sonic_assets/motion_lib_custom
```

## Restore On A New Server

Use this flow when the code repository is new, but assets may already exist on the server.

### 1. Clone the code

```bash
cd /data/xhy
git clone git@github.com:<username>/sonic-finetune.git GR00T-WholeBodyControl
cd /data/xhy/GR00T-WholeBodyControl
```

### 2. Prepare asset folders

```bash
mkdir -p /data/xhy/sonic_assets
mkdir -p /data/xhy/sonic_runs /data/xhy/wandb /data/xhy/cache /data/xhy/tmp
```

If the server already has asset folders somewhere else, keep them there and pass that path to `setup_assets_links.sh`.

Example:

```bash
scripts/setup_assets_links.sh /mnt/ssd/sonic_assets
```

Default:

```bash
scripts/setup_assets_links.sh /data/xhy/sonic_assets
```

### 3. Restore required assets

At minimum, finetuning expects:

```text
/data/xhy/sonic_assets/data/smpl_filtered
/data/xhy/sonic_assets/data/motion_lib_bones_seed/robot_filtered
/data/xhy/sonic_assets/sonic_release/last.pt
```

If `sonic_release` and `smpl_filtered` are missing, download official assets:

```bash
python download_from_hf.py --training
```

If `motion_lib_bones_seed/robot_filtered` is missing, copy it from your dataset storage or convert/filter Bones-SEED data following the upstream training guide.

### 4. Configure runtime paths

```bash
source /data/xhy/sonic_env_vars.sh
```

For convenience, add that line to your shell startup file or your job script.

### 5. Verify

```bash
ls -ld data sonic_release
ls -lh sonic_release/last.pt
find data/smpl_filtered -maxdepth 1 -type f | wc -l
find data/motion_lib_bones_seed/robot_filtered -maxdepth 1 -type f | wc -l
git status --short
```

Expected:

- `data` is a symlink to your asset root.
- `sonic_release` is a symlink to your asset root.
- `sonic_release/last.pt` exists.
- `data/smpl_filtered` has files.
- `data/motion_lib_bones_seed/robot_filtered` has files.
- `git status --short` does not show `data`, `sonic_release`, logs, checkpoints, or W&B output.

Check the conda training environment:

```bash
conda activate sonic_isaaclab
source /data/xhy/sonic_env_vars.sh
python -c "import torch; print(torch.cuda.is_available(), torch.cuda.device_count())"
```

CUDA should be available before starting finetuning.

## Existing Server With Local Data In The Repo

If a server already has real directories inside the repository, move them out before connecting Git:

```bash
cd /path/to/GR00T-WholeBodyControl
mkdir -p /data/xhy/sonic_assets

if [ -d data ] && [ ! -L data ]; then
  mv data /data/xhy/sonic_assets/data
fi

if [ -d sonic_release ] && [ ! -L sonic_release ]; then
  mv sonic_release /data/xhy/sonic_assets/sonic_release
fi
```

Then connect the repository and restore links:

```bash
git init
git branch -M main
git remote add origin git@github.com:<username>/sonic-finetune.git
git fetch origin main
git reset --hard origin/main
scripts/setup_assets_links.sh /data/xhy/sonic_assets
```

Do not run `git add data sonic_release`, and do not commit local checkpoints or logs.

## Smoke Test

After assets and CUDA are ready:

```bash
conda activate sonic_isaaclab
scripts/run_smoke_test.sh 0
```

This runs a short headless training sanity check on GPU `0`.

## Common Pitfalls

- If `git status` shows `data` or `sonic_release`, check `.gitignore` and recreate the symlinks.
- If Git LFS reports missing objects for checkpoints, remove those checkpoint pointers from Git and keep checkpoints outside the repository.
- If CUDA is unavailable, fix GPU visibility before debugging training code.
- Do not globally ignore official STL/USD/mesh assets; Isaac Sim may need them.
