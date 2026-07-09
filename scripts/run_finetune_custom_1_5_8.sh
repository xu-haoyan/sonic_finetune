#!/usr/bin/env bash
set -euo pipefail

# Edit the defaults in this block for most single-GPU finetuning runs.
GPU_ID="${GPU_ID:-7}"
PYTHON_BIN="${PYTHON_BIN:-/data/xhy/conda/envs/sonic_isaaclab/bin/python}"
SONIC_ENV_VARS="${SONIC_ENV_VARS:-/data/xhy/sonic_env_vars.sh}"

CHECKPOINT="${CHECKPOINT:-sonic_release/last.pt}"
MOTION_FILE="${MOTION_FILE:-data/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed}"
SMPL_MOTION_FILE="${SMPL_MOTION_FILE:-dummy}"

EXPERIMENT_NAME="${EXPERIMENT_NAME:-sonic_custom_1_5_8_ft_1gpu_gpu7_4096env}"
PROJECT_NAME="${PROJECT_NAME:-TRL_G1_Track}"
NUM_ENVS="${NUM_ENVS:-4096}"
NUM_LEARNING_ITERATIONS="${NUM_LEARNING_ITERATIONS:-1000}"
NUM_STEPS_PER_ENV="${NUM_STEPS_PER_ENV:-24}"

ACTOR_LR="${ACTOR_LR:-1e-5}"
ADAPTIVE_LR_MIN="${ADAPTIVE_LR_MIN:-2e-6}"
ADAPTIVE_LR_MAX="${ADAPTIVE_LR_MAX:-5e-5}"
SAVE_INTERVAL="${SAVE_INTERVAL:-100}"
EVAL_FREQUENCY="${EVAL_FREQUENCY:-100}"
MODEL_SAVE_FREQUENCY="${MODEL_SAVE_FREQUENCY:-100}"

USE_WANDB="${USE_WANDB:-true}"
WANDB_MODE="${WANDB_MODE:-online}"
WANDB_DIR="${WANDB_DIR:-/data/xhy/sonic_assets/wandb}"
WANDB_GROUP="${WANDB_GROUP:-custom_1_5_8_finetune}"
WANDB_ENTITY="${WANDB_ENTITY:-roboryan}"
FORCE_WANDB_ONLINE="${FORCE_WANDB_ONLINE:-true}"

HEADLESS="${HEADLESS:-True}"
SEED="${SEED:-0}"

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ -f "${SONIC_ENV_VARS}" ]]; then
  # shellcheck disable=SC1090
  source "${SONIC_ENV_VARS}"
fi

if [[ "${USE_WANDB}" == "true" && "${FORCE_WANDB_ONLINE}" == "true" ]]; then
  WANDB_MODE="online"
fi

export CUDA_VISIBLE_DEVICES="${GPU_ID}"
export WANDB_MODE="${WANDB_MODE}"
mkdir -p "${WANDB_DIR}"

cmd=(
  "${PYTHON_BIN}" gear_sonic/train_agent_trl.py
  +exp=manager/universal_token/all_modes/sonic_release
  "checkpoint=${CHECKPOINT}"
  +resume=false
  "project_name=${PROJECT_NAME}"
  "experiment_name=${EXPERIMENT_NAME}"
  "num_envs=${NUM_ENVS}"
  "headless=${HEADLESS}"
  "seed=${SEED}"
  "use_wandb=${USE_WANDB}"
  "wandb.wandb_dir=${WANDB_DIR}"
  "wandb.wandb_group=${WANDB_GROUP}"
  "manager_env.commands.motion.motion_lib_cfg.motion_file=${MOTION_FILE}"
  "manager_env.commands.motion.motion_lib_cfg.smpl_motion_file=${SMPL_MOTION_FILE}"
  "algo.config.num_learning_iterations=${NUM_LEARNING_ITERATIONS}"
  "algo.config.num_steps_per_env=${NUM_STEPS_PER_ENV}"
  "algo.config.actor_learning_rate=${ACTOR_LR}"
  "algo.config.adaptive_lr_min=${ADAPTIVE_LR_MIN}"
  "algo.config.adaptive_lr_max=${ADAPTIVE_LR_MAX}"
  "algo.config.save_interval=${SAVE_INTERVAL}"
  "algo.config.eval_frequency=${EVAL_FREQUENCY}"
  "callbacks.model_save.save_frequency=${MODEL_SAVE_FREQUENCY}"
)

if [[ -n "${WANDB_ENTITY}" ]]; then
  cmd+=("wandb.wandb_entity=${WANDB_ENTITY}")
fi

printf 'Repo: %s\n' "$(pwd)"
printf 'GPU: %s\n' "${GPU_ID}"
printf 'Checkpoint: %s\n' "${CHECKPOINT}"
printf 'Motion file: %s\n' "${MOTION_FILE}"
printf 'Experiment: %s/%s\n' "${PROJECT_NAME}" "${EXPERIMENT_NAME}"
printf 'W&B: use_wandb=%s mode=%s dir=%s group=%s\n' \
  "${USE_WANDB}" "${WANDB_MODE}" "${WANDB_DIR}" "${WANDB_GROUP}"
printf 'Command:\n'
printf '  %q' "${cmd[@]}"
printf '\n\n'

exec "${cmd[@]}"
