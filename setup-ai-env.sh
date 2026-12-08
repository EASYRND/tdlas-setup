#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}" )" && pwd)"

if (( EUID != 0 )); then
    SUDO_ENV=()
    if [[ -n "${TDLAS_TORCH_VERSION:-}" ]]; then
        SUDO_ENV+=("TDLAS_TORCH_VERSION=${TDLAS_TORCH_VERSION}")
    fi
    exec sudo env "${SUDO_ENV[@]}" "${SCRIPT_DIR}/setup-ai-env.sh" "$@"
fi

export TDLAS_TYPE=tdlas
"${SCRIPT_DIR}/07-ai.sh"

echo "TDLAS AI runtime environment is ready."
echo "Provide the trained .pth checkpoint separately before exporting the TorchScript model."
