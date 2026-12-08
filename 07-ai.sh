#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${TDLAS_TYPE:-}" != "tdlas" && "${TDLAS_TYPE:-}" != "TDLAS" ]]; then
    echo "Skipping AI setup for ${TDLAS_TYPE:-unspecified} installation."
    exit 0
fi

if [[ "$(uname -m)" != "aarch64" ]]; then
    echo "AI runtime setup requires a 64-bit ARM (aarch64) device; found $(uname -m)." >&2
    exit 1
fi

required_packages=(ca-certificates python3 python3-venv python3-pip)
missing_packages=()
for package in "${required_packages[@]}"; do
    if ! dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null | grep -qx installed; then
        missing_packages+=("$package")
    fi
done

if (( ${#missing_packages[@]} > 0 )); then
    echo "Installing required AI setup packages: ${missing_packages[*]}"
    if (( EUID == 0 )); then
        SUDO=()
    else
        SUDO=(sudo)
    fi
    "${SUDO[@]}" apt-get update
    "${SUDO[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y "${missing_packages[@]}"
fi

AI_VENV="/opt/tdlas/ai/.venvs/tdlas-ai"
TORCH_VERSION="${TDLAS_TORCH_VERSION:-2.12.1}"
TORCH_PACKAGE_VERSION="${TORCH_VERSION/+cpu/}+cpu"
AI_SOURCE_DIR="${SCRIPT_DIR}/torch"
AI_INSTALL_DIR="/opt/tdlas/ai"

mkdir -p "$(dirname "$AI_VENV")"
if [[ ! -x "${AI_VENV}/bin/python" ]]; then
    python3 -m venv "$AI_VENV"
fi

"${AI_VENV}/bin/python" -m pip install \
    --extra-index-url https://download.pytorch.org/whl/cpu \
    "torch==${TORCH_PACKAGE_VERSION}" \
    numpy
"${AI_VENV}/bin/python" -c 'import numpy, torch; print(f"NumPy {numpy.__version__}; PyTorch {torch.__version__} installed; LibTorch CMake prefix: {torch.utils.cmake_prefix_path}")'

for file in export_ai_model.py model.py; do
    if [[ ! -f "${AI_SOURCE_DIR}/${file}" ]]; then
        echo "Required AI source file is missing: ${AI_SOURCE_DIR}/${file}" >&2
        exit 1
    fi
done

install -d "${AI_INSTALL_DIR}"
install -m 0644 "${AI_SOURCE_DIR}/export_ai_model.py" "${AI_INSTALL_DIR}/export_ai_model.py"
install -m 0644 "${AI_SOURCE_DIR}/model.py" "${AI_INSTALL_DIR}/model.py"

echo "AI Python environment: ${AI_VENV}"
echo "AI conversion sources installed in: ${AI_INSTALL_DIR}"
echo "Set TDLAS_TORCH_VERSION to override the pinned version (${TORCH_VERSION})."
