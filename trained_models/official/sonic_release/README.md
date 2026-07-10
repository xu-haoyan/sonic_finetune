# Official SONIC Release Checkpoint

- Checkpoint: `last.pt`
- Training step: 41550
- SHA-256: `e6bdab3f64a39336b3d41877d4f497d05f58af275f288ec0e6746c283ded8909`
- Evaluation dataset in this repository: `datasets/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed`

The adjacent `config.yaml` is the original training config. Its historical data and
module paths are intentionally preserved; `eval_agent_trl.py` handles module-path
compatibility and the comparison script supplies the local motion path.
The checkpoint is tracked through Git LFS; run `git lfs pull` after cloning or pulling.

```bash
bash scripts/eval_custom_1_5_8_checkpoints.sh official
```
