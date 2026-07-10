#!/usr/bin/env bash
set -euo pipefail

# Fair metrics comparison on the same 676 custom motions.
# Usage: bash scripts/eval_custom_1_5_8_checkpoints.sh [official|finetuned|all]

TARGET="${1:-all}"
PYTHON_BIN="${PYTHON_BIN:-python}"
GPU_ID="${GPU_ID:-0}"
NUM_ENVS="${NUM_ENVS:-128}"
EVAL_ROOT="${EVAL_ROOT:-logs_eval/custom_1_5_8}"
MOTION_FILE="${MOTION_FILE:-datasets/finetune_motion_lib_selected_1_5_8/robot_filtered_676_trimmed}"
SMPL_MOTION_FILE="${SMPL_MOTION_FILE:-dummy}"
DRY_RUN="${DRY_RUN:-false}"

OFFICIAL_CHECKPOINT="${OFFICIAL_CHECKPOINT:-trained_models/official/sonic_release/last.pt}"
FINETUNED_CHECKPOINT="${FINETUNED_CHECKPOINT:-trained_models/finetuned/sonic_custom_1_5_8_ft_gpu7_676/model_step_000300.pt}"

cd "$(dirname "${BASH_SOURCE[0]}")/.."

case "${TARGET}" in
  official|finetuned|all) ;;
  *)
    echo "Usage: $0 [official|finetuned|all]" >&2
    exit 2
    ;;
esac

for value_name in MOTION_FILE OFFICIAL_CHECKPOINT FINETUNED_CHECKPOINT EVAL_ROOT; do
  value="${!value_name}"
  if [[ "${value}" == *$'\n'* || "${value}" == *$'\r'* ]]; then
    echo "${value_name} contains a newline; keep each Hydra override on one physical line." >&2
    printf '%s=%q\n' "${value_name}" "${value}" >&2
    exit 2
  fi
done

if [[ ! -d "${MOTION_FILE}" ]]; then
  echo "Missing motion directory: ${MOTION_FILE}" >&2
  exit 1
fi

if [[ "${DRY_RUN,,}" != "true" ]]; then
  mkdir -p "${EVAL_ROOT}" "${TMPDIR:-.tmp}"
  export TMPDIR="${TMPDIR:-$(pwd)/.tmp}"
fi
export CUDA_VISIBLE_DEVICES="${GPU_ID}"
export HEADLESS=1
export HYDRA_FULL_ERROR="${HYDRA_FULL_ERROR:-1}"

run_metrics() {
  local label="$1"
  local checkpoint="$2"
  local output_dir="${EVAL_ROOT}/${label}"
  local metrics_dir="${output_dir}/metrics"

  if [[ ! -f "${checkpoint}" ]]; then
    echo "Missing checkpoint: ${checkpoint}" >&2
    exit 1
  fi
  if [[ ! -f "$(dirname "${checkpoint}")/config.yaml" ]]; then
    echo "Missing config beside checkpoint: $(dirname "${checkpoint}")/config.yaml" >&2
    exit 1
  fi

  local cmd=(
    "${PYTHON_BIN}" gear_sonic/eval_agent_trl.py
    "checkpoint=${checkpoint}"
    "+headless=true"
    "+num_envs=${NUM_ENVS}"
    "++use_wandb=false"
    "++eval_callbacks=im_eval"
    "++run_eval_loop=false"
    "++eval_output_dir=${metrics_dir}"
    "++use_encoder=g1"
    "hydra.run.dir=${output_dir}/hydra_metrics"
    "+manager_env/terminations=tracking/eval"
    "++manager_env.commands.motion.motion_lib_cfg.motion_file=${MOTION_FILE}"
    "++manager_env.commands.motion.motion_lib_cfg.smpl_motion_file=${SMPL_MOTION_FILE}"
    "++manager_env.commands.motion.motion_lib_cfg.multi_thread=false"
    "++manager_env.observations.policy.enable_corruption=false"
    "++manager_env.observations.tokenizer.enable_corruption=false"
  )

  printf '\n[%s]\n' "${label}"
  printf '  checkpoint: %s\n' "${checkpoint}"
  printf '  output:     %s\n' "${output_dir}"
  printf '  command:'
  printf ' %q' "${cmd[@]}"
  printf '\n\n'

  if [[ "${DRY_RUN,,}" != "true" ]]; then
    mkdir -p "${metrics_dir}"
    "${cmd[@]}"
  fi
}

case "${TARGET}" in
  official)
    run_metrics "official/sonic_release" "${OFFICIAL_CHECKPOINT}"
    ;;
  finetuned)
    run_metrics "finetuned/sonic_custom_1_5_8_ft_gpu7_676" "${FINETUNED_CHECKPOINT}"
    ;;
  all)
    run_metrics "official/sonic_release" "${OFFICIAL_CHECKPOINT}"
    run_metrics "finetuned/sonic_custom_1_5_8_ft_gpu7_676" "${FINETUNED_CHECKPOINT}"
    ;;
esac

official_metrics="${EVAL_ROOT}/official/sonic_release/metrics/metrics_eval.json"
finetuned_metrics="${EVAL_ROOT}/finetuned/sonic_custom_1_5_8_ft_gpu7_676/metrics/metrics_eval.json"
if [[ "${DRY_RUN,,}" != "true" && -f "${official_metrics}" && -f "${finetuned_metrics}" ]]; then
  "${PYTHON_BIN}" scripts/summarize_custom_1_5_8_eval.py \
    --official "${official_metrics}" \
    --finetuned "${finetuned_metrics}" \
    --output "${EVAL_ROOT}/comparison.md"
fi
