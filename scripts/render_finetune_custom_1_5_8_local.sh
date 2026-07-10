#!/usr/bin/env bash
set -euo pipefail

# Local desktop rendering script for the custom 1/5/8 finetuned policy.
# Expected setup:
#   1. Pull this repo with Git LFS enabled.
#   2. Run git lfs pull for the checkpoint and motion dataset.
#   3. Run this script inside an IsaacSim/IsaacLab-capable Python environment.

PYTHON_BIN="${PYTHON_BIN:-python}"
GPU_ID="${GPU_ID:-0}"

CHECKPOINT="${CHECKPOINT:-trained_models/finetuned/sonic_custom_1_5_8_ft_gpu7_676/model_step_000300.pt}"
REPO_MOTION_FILE="datasets/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed"
LEGACY_MOTION_FILE="data/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed"
MOTION_FILE="${MOTION_FILE:-${REPO_MOTION_FILE}}"
SMPL_MOTION_FILE="${SMPL_MOTION_FILE:-dummy}"
SAVE_RENDERING_DIR="${SAVE_RENDERING_DIR:-logs_eval/custom_1_5_8/finetuned/sonic_custom_1_5_8_ft_gpu7_676/renders}"

NUM_ENVS="${NUM_ENVS:-6}"
MAX_RENDER_ENVS="${MAX_RENDER_ENVS:-${NUM_ENVS}}"
MAX_RENDER_STEPS="${MAX_RENDER_STEPS:-500}"
RENDER_FRAME_SKIP="${RENDER_FRAME_SKIP:-2}"
HEADLESS="${HEADLESS:-True}"
USE_WANDB="${USE_WANDB:-false}"

case "${HEADLESS,,}" in
  1|true|yes|on)
    HEADLESS_ARG="true"
    ISAACLAB_HEADLESS_ENV="1"
    ;;
  0|false|no|off)
    HEADLESS_ARG="false"
    ISAACLAB_HEADLESS_ENV="0"
    ;;
  *)
    echo "HEADLESS must be one of true/false/1/0, got: ${HEADLESS}" >&2
    exit 1
    ;;
esac

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ "${MOTION_FILE}" == *$'\n'* || "${MOTION_FILE}" == *$'\r'* ]]; then
  echo "MOTION_FILE contains a newline; keep the Hydra override on one physical line." >&2
  printf 'MOTION_FILE=%q\n' "${MOTION_FILE}" >&2
  exit 1
fi

if [[ ! -f "${CHECKPOINT}" ]]; then
  echo "Missing checkpoint: ${CHECKPOINT}" >&2
  echo "Run: git lfs pull" >&2
  exit 1
fi

if [[ ! -d "${MOTION_FILE}" && "${MOTION_FILE}" == "${REPO_MOTION_FILE}" && -d "${LEGACY_MOTION_FILE}" ]]; then
  MOTION_FILE="${LEGACY_MOTION_FILE}"
fi

if [[ ! -d "${MOTION_FILE}" ]]; then
  echo "Missing motion directory: ${MOTION_FILE}" >&2
  echo "Run: git lfs pull" >&2
  exit 1
fi

mkdir -p "${SAVE_RENDERING_DIR}" "${TMPDIR:-.tmp}"
export TMPDIR="${TMPDIR:-$(pwd)/.tmp}"

if [[ -n "${GPU_ID}" ]]; then
  export CUDA_VISIBLE_DEVICES="${GPU_ID}"
fi
export HEADLESS="${ISAACLAB_HEADLESS_ENV}"

cmd=(
  "${PYTHON_BIN}" gear_sonic/eval_agent_trl.py
  "checkpoint=${CHECKPOINT}"
  "+num_envs=${NUM_ENVS}"
  "+headless=${HEADLESS_ARG}"
  "manager_env/recorders=render"
  "++manager_env.config.render_results=true"
  "++manager_env.config.max_render_envs=${MAX_RENDER_ENVS}"
  "++manager_env.config.render_frame_skip=${RENDER_FRAME_SKIP}"
  "++manager_env.config.save_rendering_dir=${SAVE_RENDERING_DIR}"
  "+max_render_steps=${MAX_RENDER_STEPS}"
  "+run_once=false"
  "+use_wandb=${USE_WANDB}"
  "++use_encoder=g1"
  "++manager_env.observations.policy.enable_corruption=false"
  "++manager_env.observations.tokenizer.enable_corruption=false"
  "++manager_env.commands.motion.motion_lib_cfg.motion_file=${MOTION_FILE}"
  "++manager_env.commands.motion.motion_lib_cfg.smpl_motion_file=${SMPL_MOTION_FILE}"
)

printf 'Repo: %s\n' "$(pwd)"
printf 'Python: %s\n' "${PYTHON_BIN}"
printf 'GPU_ID: %s\n' "${GPU_ID}"
printf 'Checkpoint: %s\n' "${CHECKPOINT}"
printf 'Motion file: %s\n' "${MOTION_FILE}"
printf 'Render dir: %s\n' "${SAVE_RENDERING_DIR}"
printf 'Num envs: %s\n' "${NUM_ENVS}"
printf 'Headless: %s\n' "${HEADLESS_ARG}"
printf 'Max render steps: %s\n' "${MAX_RENDER_STEPS}"
printf 'Command:\n'
printf '  %q' "${cmd[@]}"
printf '\n\n'

exec "${cmd[@]}"
