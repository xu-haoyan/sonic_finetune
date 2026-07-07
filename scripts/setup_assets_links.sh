#!/usr/bin/env bash
set -euo pipefail

ASSET_ROOT="${1:-/data/xhy/sonic_assets}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

mkdir -p "${ASSET_ROOT}/data" "${ASSET_ROOT}/sonic_release"

cd "${REPO_ROOT}"
ln -sfn "${ASSET_ROOT}/data" data
ln -sfn "${ASSET_ROOT}/sonic_release" sonic_release

ls -ld data sonic_release
