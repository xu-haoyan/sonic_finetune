#!/usr/bin/env bash
set -euo pipefail

# Interactive W&B authentication for SONIC training.
# The API key is entered by the operator and is never written to this script.
PYTHON_BIN="${PYTHON_BIN:-/data/xhy/conda/envs/sonic_isaaclab/bin/python}"

exec "${PYTHON_BIN}" -m wandb login --relogin "$@"
