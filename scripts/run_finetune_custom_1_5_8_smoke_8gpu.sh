#!/usr/bin/env bash
set -euo pipefail

# 8-GPU distributed smoke test for the custom 1/5/8 finetuning data.
# Edit defaults here, or override with env vars:
#   NUM_ENVS=32 NUM_LEARNING_ITERATIONS=5 bash scripts/run_finetune_custom_1_5_8_smoke_8gpu.sh

CONDA_ROOT="${CONDA_ROOT:-/data/xhy/conda}"
CONDA_ENV="${CONDA_ENV:-/data/xhy/conda/envs/sonic_isaaclab}"
PYTHON_BIN="${PYTHON_BIN:-${CONDA_ENV}/bin/python}"
ACCELERATE_BIN="${ACCELERATE_BIN:-${CONDA_ENV}/bin/accelerate}"
SONIC_ENV_VARS="${SONIC_ENV_VARS:-/data/xhy/sonic_env_vars.sh}"

CUDA_VISIBLE_DEVICES="${CUDA_VISIBLE_DEVICES:-0,1,2,3,4,5,6,7}"
NUM_PROCESSES="${NUM_PROCESSES:-8}"
MASTER_PORT="${MASTER_PORT:-29509}"

CHECKPOINT="${CHECKPOINT:-sonic_release/last.pt}"
MOTION_FILE="${MOTION_FILE:-data/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed}"
SMPL_MOTION_FILE="${SMPL_MOTION_FILE:-dummy}"

EXPERIMENT_NAME="${EXPERIMENT_NAME:-sonic_custom_1_5_8_smoke_8gpu}"
PROJECT_NAME="${PROJECT_NAME:-TRL_G1_Track}"
NUM_ENVS="${NUM_ENVS:-16}"
NUM_LEARNING_ITERATIONS="${NUM_LEARNING_ITERATIONS:-2}"
NUM_STEPS_PER_ENV="${NUM_STEPS_PER_ENV:-8}"

ACTOR_LR="${ACTOR_LR:-1e-5}"
ADAPTIVE_LR_MIN="${ADAPTIVE_LR_MIN:-2e-6}"
ADAPTIVE_LR_MAX="${ADAPTIVE_LR_MAX:-5e-5}"
SAVE_INTERVAL="${SAVE_INTERVAL:-1}"
EVAL_FREQUENCY="${EVAL_FREQUENCY:-1000000}"
MODEL_SAVE_FREQUENCY="${MODEL_SAVE_FREQUENCY:-1}"

USE_WANDB="${USE_WANDB:-false}"
WANDB_MODE="${WANDB_MODE:-disabled}"
WANDB_DIR="${WANDB_DIR:-/data/xhy/sonic_assets/wandb}"
WANDB_GROUP="${WANDB_GROUP:-custom_1_5_8_smoke}"
WANDB_ENTITY="${WANDB_ENTITY:-}"

HEADLESS="${HEADLESS:-True}"
SEED="${SEED:-0}"
RUN_TIMESTAMP="${RUN_TIMESTAMP:-$(date +%Y%m%d_%H%M%S)}"

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ -f "${CONDA_ROOT}/etc/profile.d/conda.sh" ]]; then
  # shellcheck disable=SC1091
  source "${CONDA_ROOT}/etc/profile.d/conda.sh"
  conda activate "${CONDA_ENV}"
fi

if [[ -f "${SONIC_ENV_VARS}" ]]; then
  # shellcheck disable=SC1090
  source "${SONIC_ENV_VARS}"
fi

export PATH="${CONDA_ENV}/bin:${PATH}"
export CUDA_VISIBLE_DEVICES
export WANDB_MODE
export HYDRA_FULL_ERROR="${HYDRA_FULL_ERROR:-1}"
mkdir -p "${WANDB_DIR}"
RUN_DIR="${RUN_DIR:-logs_rl/${PROJECT_NAME}/${EXPERIMENT_NAME}-${RUN_TIMESTAMP}}"
RUN_LOG="${RUN_LOG:-${RUN_DIR}/launcher.log}"
RUN_TMP_DIR="${RUN_TMP_DIR:-${RUN_DIR}/tmp}"
mkdir -p "${RUN_DIR}" "${RUN_TMP_DIR}"
export TMPDIR="${TMPDIR:-${RUN_TMP_DIR}}"

cmd=(
  "${ACCELERATE_BIN}" launch
  --multi_gpu
  --num_machines=1
  "--num_processes=${NUM_PROCESSES}"
  "--main_process_port=${MASTER_PORT}"
  --mixed_precision=no
  --dynamo_backend=no
  gear_sonic/train_agent_trl.py
  +exp=manager/universal_token/all_modes/sonic_release
  "checkpoint=${CHECKPOINT}"
  +resume=false
  "project_name=${PROJECT_NAME}"
  "experiment_name=${EXPERIMENT_NAME}"
  "timestamp='${RUN_TIMESTAMP}'"
  "num_gpus=${NUM_PROCESSES}"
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
printf 'Conda env: %s\n' "${CONDA_ENV}"
printf 'Python: %s\n' "$("${PYTHON_BIN}" -c 'import sys; print(sys.executable)')"
printf 'CUDA_VISIBLE_DEVICES: %s\n' "${CUDA_VISIBLE_DEVICES}"
printf 'Processes: %s port=%s\n' "${NUM_PROCESSES}" "${MASTER_PORT}"
printf 'Checkpoint: %s\n' "${CHECKPOINT}"
printf 'Motion file: %s\n' "${MOTION_FILE}"
printf 'Experiment: %s/%s\n' "${PROJECT_NAME}" "${EXPERIMENT_NAME}"
printf 'Run timestamp: %s\n' "${RUN_TIMESTAMP}"
printf 'Run dir: %s\n' "${RUN_DIR}"
printf 'Run log: %s\n' "${RUN_LOG}"
printf 'TMPDIR: %s\n' "${TMPDIR}"
printf 'W&B: use_wandb=%s mode=%s dir=%s group=%s\n' \
  "${USE_WANDB}" "${WANDB_MODE}" "${WANDB_DIR}" "${WANDB_GROUP}"
printf 'Command:\n'
printf '  %q' "${cmd[@]}"
printf '\n\n'

"${cmd[@]}" 2>&1 | tee "${RUN_LOG}"
