# SONIC Custom 1/5/8 Finetune Checkpoint

This directory contains the recommended checkpoint for local visual inspection.

- Source run: `logs_rl/TRL_G1_Track/sonic_custom_1_5_8_ft_1gpu_gpu7_4096env-20260709_135512`
- Checkpoint: `model_step_000300.pt`
- Training data: `datasets/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed`
- Base checkpoint: `trained_models/official/sonic_release/last.pt`
- W&B run: `https://wandb.ai/roboryan/TRL_G1_Track/runs/j07yffrd`

`model_step_000300.pt` is saved here because the training metrics looked best around
steps 200-300. The final checkpoint is available in the server run directory but was
not copied here to avoid adding another large LFS object unless needed.

The checkpoint and custom motion data are tracked through Git LFS, so run
`git lfs pull` after cloning or pulling.

```bash
# Full metrics on all 676 custom motions
bash scripts/eval_custom_1_5_8_checkpoints.sh finetuned

# Local rendering
bash scripts/render_finetune_custom_1_5_8_local.sh
```

See `trained_models/README.md` for the official-versus-finetuned comparison layout.
