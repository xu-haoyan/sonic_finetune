#!/usr/bin/env bash
set -euo pipefail

# Replay reference motions directly from the SONIC motion library.
# This is for inspecting what the dataset motion itself is doing, not what the
# trained policy has learned to do.

PYTHON_BIN="${PYTHON_BIN:-python}"
GPU_ID="${GPU_ID:-0}"

REPO_MOTION_FILE="datasets/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed"
LEGACY_MOTION_FILE="data/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed"
MOTION_FILE="${MOTION_FILE:-${REPO_MOTION_FILE}}"
SMPL_MOTION_FILE="${SMPL_MOTION_FILE:-dummy}"

NUM_ENVS="${NUM_ENVS:-1}"
HEADLESS="${HEADLESS:-False}"
USE_WANDB="${USE_WANDB:-false}"
REPLAY_LOOP="${REPLAY_LOOP:-false}"
REPLAY_GRID_SPACING="${REPLAY_GRID_SPACING:-2.0}"

# Exact motion key or regex. Example:
#   MOTION_KEY=Take_000_BaiBing_g1_29dof2
#   MOTION_KEY='.*g1_29dof8'
MOTION_KEY="${MOTION_KEY:-}"

# Motion ids are after optional MOTION_KEY filtering. For one exact MOTION_KEY,
# keep the default [0]. For six motions, use MOTION_IDS='[0,1,2,3,4,5]'.
MOTION_IDS="${MOTION_IDS:-[0]}"
ALLOW_FILTERED_MOTION_IDS="${ALLOW_FILTERED_MOTION_IDS:-false}"

SAVE_VIDEO_PATH="${SAVE_VIDEO_PATH:-data/finetune_motion_lib_selected_1_5_8/reports/reference_replay.mp4}"
RENDER_WIDTH="${RENDER_WIDTH:-960}"
RENDER_HEIGHT="${RENDER_HEIGHT:-540}"
RENDER_FRAME_SKIP="${RENDER_FRAME_SKIP:-2}"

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

if [[ ! -d "${MOTION_FILE}" && "${MOTION_FILE}" == "${REPO_MOTION_FILE}" && -d "${LEGACY_MOTION_FILE}" ]]; then
  MOTION_FILE="${LEGACY_MOTION_FILE}"
fi

if [[ ! -d "${MOTION_FILE}" ]]; then
  echo "Missing motion directory: ${MOTION_FILE}" >&2
  echo "Run: git lfs pull" >&2
  exit 1
fi

if [[ -n "${MOTION_KEY}" && "${MOTION_IDS}" != "[0]" && "${ALLOW_FILTERED_MOTION_IDS}" != "true" ]]; then
  echo "MOTION_KEY filters the motion library before replay." >&2
  echo "After filtering, MOTION_IDS are local to the filtered set, not global list ids." >&2
  echo "Use MOTION_IDS='[0]' for a single exact MOTION_KEY, or set ALLOW_FILTERED_MOTION_IDS=true if you really want filtered local ids." >&2
  exit 1
fi

mkdir -p "$(dirname "${SAVE_VIDEO_PATH}")" "${TMPDIR:-.tmp}"
export TMPDIR="${TMPDIR:-$(pwd)/.tmp}"

if [[ -n "${GPU_ID}" ]]; then
  export CUDA_VISIBLE_DEVICES="${GPU_ID}"
fi
export HEADLESS="${ISAACLAB_HEADLESS_ENV}"

printf 'First available motion keys:\n'
{
  find "${MOTION_FILE}" -type f -name '*.pkl' \
    | sed 's#^.*/##; s#\.pkl$##' \
    | sort \
    | head -40 \
    | nl -v 0
} || true
printf '\n'

cmd=(
  "${PYTHON_BIN}" gear_sonic/train_agent_trl.py
  +exp=manager/universal_token/all_modes/sonic_release
  "num_envs=${NUM_ENVS}"
  "headless=${HEADLESS_ARG}"
  "seed=0"
  "use_wandb=${USE_WANDB}"
  "manager_env/recorders=render"
  "++manager_env.config.render_results=true"
  "++manager_env.config.render_width=${RENDER_WIDTH}"
  "++manager_env.config.render_height=${RENDER_HEIGHT}"
  "++manager_env.config.render_frame_skip=${RENDER_FRAME_SKIP}"
  "++manager_env.commands.motion.motion_lib_cfg.motion_file=${MOTION_FILE}"
  "++manager_env.commands.motion.motion_lib_cfg.smpl_motion_file=${SMPL_MOTION_FILE}"
  "+replay=true"
  "+replay_motion_ids=${MOTION_IDS}"
  "+replay_loop_num=${REPLAY_LOOP}"
  "+replay_grid_spacing=${REPLAY_GRID_SPACING}"
  "+replay_save_video=${SAVE_VIDEO_PATH}"
)

if [[ -n "${MOTION_KEY}" ]]; then
  cmd+=("++manager_env.commands.motion.filter_motion_keys=${MOTION_KEY}")
  cmd+=("++manager_env.commands.motion.motion_lib_cfg.filter_motion_keys=${MOTION_KEY}")
fi

printf 'Repo: %s\n' "$(pwd)"
printf 'Python: %s\n' "${PYTHON_BIN}"
printf 'GPU_ID: %s\n' "${GPU_ID}"
printf 'Motion file: %s\n' "${MOTION_FILE}"
printf 'Motion key filter: %s\n' "${MOTION_KEY:-<none>}"
printf 'Motion ids: %s\n' "${MOTION_IDS}"
printf 'Video: %s\n' "${SAVE_VIDEO_PATH}"
printf 'Num envs: %s\n' "${NUM_ENVS}"
printf 'Headless: %s\n' "${HEADLESS_ARG}"
printf 'Command:\n'
printf '  %q' "${cmd[@]}"
printf '\n\n'

exec "${cmd[@]}"
