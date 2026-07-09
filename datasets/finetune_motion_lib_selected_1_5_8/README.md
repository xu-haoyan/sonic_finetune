# Custom 1/5/8 Finetune Motion Dataset

This dataset contains the selected and trimmed G1 motion files used for the
custom SONIC finetuning run.

- Motion directory: `robot_filtered_676_trimmed`
- Motion count: 676 `.pkl` files
- Approximate size: 343 MB
- Source categories: custom action groups 1, 5, and 8
- Notes: zero-frame files were excluded, and large-root-jump motions kept here
  have their trailing reset/jump frames trimmed.

The `.pkl` files are tracked by Git LFS. After cloning or pulling this repo,
run:

```bash
git lfs pull
```

The local render script uses this dataset by default:

```bash
bash scripts/render_finetune_custom_1_5_8_local.sh
```
