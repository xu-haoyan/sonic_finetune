# SONIC Assets

This repository is intended to track code, configuration, scripts, and required small assets only.
Git does not track `data`, `sonic_release`, checkpoints, logs, W&B output, or other large training artifacts.

Recommended server layout:

```text
/data/xhy/GR00T-WholeBodyControl
/data/xhy/sonic_assets/data
/data/xhy/sonic_assets/sonic_release
/data/xhy/sonic_runs
/data/xhy/wandb
/data/xhy/cache
/data/xhy/tmp
```

Use the setup helper to create local links expected by upstream training scripts:

```bash
scripts/setup_assets_links.sh /data/xhy/sonic_assets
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
