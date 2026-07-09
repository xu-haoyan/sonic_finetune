# SONIC Custom 1/5/8 Finetune Checkpoint

This directory contains the recommended checkpoint for local visual inspection.

- Source run: `logs_rl/TRL_G1_Track/sonic_custom_1_5_8_ft_1gpu_gpu7_4096env-20260709_135512`
- Checkpoint: `model_step_000300.pt`
- Training data: `datasets/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed`
- Base checkpoint: `sonic_release/last.pt`
- W&B run: `https://wandb.ai/roboryan/TRL_G1_Track/runs/j07yffrd`

`model_step_000300.pt` is saved here because the training metrics looked best around
steps 200-300. The final checkpoint is available in the server run directory but was
not copied here to avoid adding another large LFS object unless needed.

For eval on a machine with working IsaacSim rendering, use this checkpoint path and
keep the custom motion directory available. It is tracked in this repository
through Git LFS, so run `git lfs pull` after cloning or pulling.

```bash
python gear_sonic/eval_agent_trl.py \
  checkpoint=trained_models/sonic_custom_1_5_8_ft_gpu7_676/model_step_000300.pt \
  +num_envs=6 \
  +headless=True \
  manager_env/recorders=render \
  ++manager_env.config.render_results=true \
  ++manager_env.config.max_render_envs=6 \
  ++manager_env.config.render_frame_skip=2 \
  ++manager_env.commands.motion.motion_lib_cfg.motion_file=datasets/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed \
  ++manager_env.commands.motion.motion_lib_cfg.smpl_motion_file=dummy
```
