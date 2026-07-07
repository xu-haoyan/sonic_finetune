#!/usr/bin/env bash
set -euo pipefail

# Template for syncing code from a local Mac to the server.
# Fill in LOCAL_REPO, SERVER, and REMOTE_REPO before running manually.

LOCAL_REPO="/path/to/local/GR00T-WholeBodyControl/"
SERVER="user@server"
REMOTE_REPO="/data/xhy/GR00T-WholeBodyControl/"

rsync -avh --delete \
  --exclude='.git' \
  --exclude='data' \
  --exclude='sonic_release' \
  --exclude='logs_rl' \
  --exclude='logs_eval' \
  --exclude='wandb' \
  --exclude='outputs' \
  --exclude='runs' \
  --exclude='multirun' \
  --exclude='.cache' \
  --exclude='__pycache__' \
  --exclude='.venv*' \
  --exclude='*.pt' \
  --exclude='*.pth' \
  --exclude='*.pkl' \
  --exclude='*.h5' \
  --exclude='*.hdf5' \
  --exclude='*.npy' \
  --exclude='*.npz' \
  "${LOCAL_REPO}" "${SERVER}:${REMOTE_REPO}"
