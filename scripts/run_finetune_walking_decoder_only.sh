#!/usr/bin/env bash
set -euo pipefail

# Walking / locomotion-transition specialization.
#
# Start from the prior 300-step custom checkpoint, but do not resume its
# optimizer or trainer state.  This keeps the prior policy weights while the
# new run updates only the G1 dynamics decoder and the critic.

GPU_ID="${GPU_ID:-7}"
PYTHON_BIN="${PYTHON_BIN:-/data/xhy/conda/envs/sonic_isaaclab/bin/python}"
SONIC_ENV_VARS="${SONIC_ENV_VARS:-/data/xhy/sonic_env_vars.sh}"

CHECKPOINT="${CHECKPOINT:-trained_models/finetuned/sonic_custom_1_5_8_ft_gpu7_676/model_step_000300.pt}"
MOTION_FILE="${MOTION_FILE:-datasets/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed/1.2.State_Transition_Category/1.2.1.Speed_Transition(Still_Walk_Run_Stop)/20251227}"
SMPL_MOTION_FILE="${SMPL_MOTION_FILE:-dummy}"
EXPECTED_MOTION_COUNT="${EXPECTED_MOTION_COUNT:-580}"

EXPERIMENT_NAME="${EXPERIMENT_NAME:-sonic_walking_decoder_only_from_ft300}"
PROJECT_NAME="${PROJECT_NAME:-TRL_G1_Track}"
NUM_ENVS="${NUM_ENVS:-4096}"
NUM_LEARNING_ITERATIONS="${NUM_LEARNING_ITERATIONS:-300}"
NUM_STEPS_PER_ENV="${NUM_STEPS_PER_ENV:-24}"

# Decoder-only finetuning starts conservatively.  Override for an ablation if
# needed, but keep the encoder frozen in this run.
ACTOR_LR="${ACTOR_LR:-5e-6}"
ADAPTIVE_LR_MIN="${ADAPTIVE_LR_MIN:-1e-6}"
ADAPTIVE_LR_MAX="${ADAPTIVE_LR_MAX:-1e-5}"
SAVE_INTERVAL="${SAVE_INTERVAL:-50}"
EVAL_FREQUENCY="${EVAL_FREQUENCY:-50}"
MODEL_SAVE_FREQUENCY="${MODEL_SAVE_FREQUENCY:-50}"

USE_WANDB="${USE_WANDB:-true}"
WANDB_MODE="${WANDB_MODE:-online}"
WANDB_DIR="${WANDB_DIR:-/data/xhy/sonic_assets/wandb}"
WANDB_GROUP="${WANDB_GROUP:-walking_decoder_only}"
WANDB_ENTITY="${WANDB_ENTITY:-roboryan}"
FORCE_WANDB_ONLINE="${FORCE_WANDB_ONLINE:-true}"

HEADLESS="${HEADLESS:-True}"
SEED="${SEED:-0}"
DRY_RUN="${DRY_RUN:-false}"

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ -f "${SONIC_ENV_VARS}" ]]; then
  # shellcheck disable=SC1090
  source "${SONIC_ENV_VARS}"
fi

if [[ ! -f "${CHECKPOINT}" ]]; then
  echo "Missing initialization checkpoint: ${CHECKPOINT}" >&2
  exit 1
fi

if [[ ! -d "${MOTION_FILE}" ]]; then
  echo "Missing walking-transition motion directory: ${MOTION_FILE}" >&2
  exit 1
fi

motion_count="$(find "${MOTION_FILE}" -type f -name '*.pkl' ! -name 'metadata.pkl' | wc -l)"
if [[ "${motion_count}" != "${EXPECTED_MOTION_COUNT}" ]]; then
  echo "Expected ${EXPECTED_MOTION_COUNT} walking-transition motions, found ${motion_count}." >&2
  echo "Pass EXPECTED_MOTION_COUNT=<count> only when intentionally using another dataset." >&2
  exit 1
fi

# Hydra treats parentheses in an override value as grammar.  Keep the actual
# filesystem path above, then pass an escaped copy only to Hydra.
HYDRA_MOTION_FILE="${MOTION_FILE//(/\\(}"
HYDRA_MOTION_FILE="${HYDRA_MOTION_FILE//)/\\)}"

if [[ "${USE_WANDB}" == "true" ]]; then
  wandb_status="$(${PYTHON_BIN} -m wandb status 2>&1 || true)"
  if [[ -z "${WANDB_API_KEY:-}" ]] && rg -q '"api_key": null' <<<"${wandb_status}"; then
    echo "W&B is not authenticated. Run: bash scripts/login_wandb.sh" >&2
    echo "Alternatively, export WANDB_API_KEY for this shell and rerun." >&2
    exit 2
  fi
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
  "manager_env.commands.motion.motion_lib_cfg.motion_file=${HYDRA_MOTION_FILE}"
  "manager_env.commands.motion.motion_lib_cfg.smpl_motion_file=${SMPL_MOTION_FILE}"
  "manager_env.commands.motion.encoder_sample_probs.g1=1.0"
  "manager_env.commands.motion.encoder_sample_probs.teleop=0.0"
  "manager_env.commands.motion.encoder_sample_probs.smpl=0.0"
  +algo.config.actor.backbone.freeze_encoders=true
  +algo.config.actor.backbone.freeze_quantizer=true
  +algo.config.actor.backbone.active_encoders=[g1]
  +algo.config.actor.backbone.active_decoders=[g1_dyn]
  +algo.config.compute_aux_loss=false
  +algo.config.freeze_noise_std=true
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

printf 'Initialization checkpoint: %s\n' "${CHECKPOINT}"
printf 'Motion file: %s (%s motions)\n' "${MOTION_FILE}" "${motion_count}"
printf 'Trainable policy module: g1_dyn decoder only (critic remains trainable)\n'
printf 'Experiment: %s/%s\n' "${PROJECT_NAME}" "${EXPERIMENT_NAME}"
printf 'W&B: use_wandb=%s mode=%s group=%s\n' "${USE_WANDB}" "${WANDB_MODE}" "${WANDB_GROUP}"
printf 'Command:\n'
printf '  %q' "${cmd[@]}"
printf '\n\n'

if [[ "${DRY_RUN,,}" == "true" ]]; then
  exit 0
fi

exec "${cmd[@]}"
