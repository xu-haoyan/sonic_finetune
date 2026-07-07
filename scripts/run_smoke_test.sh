#!/usr/bin/env bash
set -euo pipefail

GPU_ID="${1:-0}"

export CUDA_VISIBLE_DEVICES="${GPU_ID}"
source /data/xhy/sonic_env_vars.sh

python gear_sonic/train_agent_trl.py \
  +exp=manager/universal_token/all_modes/sonic_release \
  num_envs=16 headless=True \
  ++algo.config.num_learning_iterations=5 \
  ++use_wandb=false
