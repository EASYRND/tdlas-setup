#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}" )" && pwd)"

if [[ -z "${TDLAS_SOURCE_DIR:-}" ]]; then
    SOURCE_HOME="${HOME}"
    if [[ -n "${SUDO_USER:-}" ]]; then
        SOURCE_HOME="$(getent passwd "${SUDO_USER}" | cut -d: -f6)"
    fi
    TDLAS_SOURCE_DIR="${SOURCE_HOME}/sources/tdlas"
fi

if (( EUID != 0 )); then
    SUDO_ENV=()
    if [[ -n "${TDLAS_TORCH_VERSION:-}" ]]; then
        SUDO_ENV+=("TDLAS_TORCH_VERSION=${TDLAS_TORCH_VERSION}")
    fi
    SUDO_ENV+=("TDLAS_SOURCE_DIR=${TDLAS_SOURCE_DIR}")
    exec sudo env "${SUDO_ENV[@]}" "${SCRIPT_DIR}/setup-ai-env.sh" "$@"
fi

export TDLAS_TYPE=tdlas
"${SCRIPT_DIR}/07-ai.sh"

if [[ ! -f "${TDLAS_SOURCE_DIR}/CMakeLists.txt" ]]; then
    echo "TDLAS source tree not found: ${TDLAS_SOURCE_DIR}" >&2
    exit 1
fi

AI_PYTHON="/opt/tdlas/ai/.venvs/tdlas-ai/bin/python"
TORCH_CMAKE_PREFIX="$("${AI_PYTHON}" -c 'import torch; print(torch.utils.cmake_prefix_path)')"
TORCH_LIB_DIR="$("${AI_PYTHON}" -c 'import pathlib, torch; print(pathlib.Path(torch.__file__).resolve().parent / "lib")')"
cmake -S "${TDLAS_SOURCE_DIR}" -B "${TDLAS_SOURCE_DIR}/build" \
    -DTDLAS_ENABLE_AI=ON \
    -DCMAKE_PREFIX_PATH="${TORCH_CMAKE_PREFIX}" \
    -DCMAKE_BUILD_RPATH="${TORCH_LIB_DIR}" \
    -DCMAKE_INSTALL_RPATH="${TORCH_LIB_DIR}"
cmake --build "${TDLAS_SOURCE_DIR}/build" --target tdlas -j2

BUILT_TDLAS="${TDLAS_SOURCE_DIR}/build/tdlas"
if ldd "${BUILT_TDLAS}" | grep -q 'not found'; then
    echo "Built TDLAS has unresolved shared-library dependencies:" >&2
    ldd "${BUILT_TDLAS}" >&2
    exit 1
fi
TORCH_CPU_LIBRARY="$(ldd "${BUILT_TDLAS}" | awk '$1 == "libtorch_cpu.so" && $2 == "=>" {print $3}')"
if [[ "${TORCH_CPU_LIBRARY}" != "${TORCH_LIB_DIR}/libtorch_cpu.so" ]]; then
    echo "Built TDLAS uses an unexpected LibTorch library: ${TORCH_CPU_LIBRARY:-not found}" >&2
    echo "Expected: ${TORCH_LIB_DIR}/libtorch_cpu.so" >&2
    exit 1
fi

echo "TDLAS AI runtime environment is ready."
echo "AI-enabled executable built at: ${BUILT_TDLAS} (not installed to /opt/tdlas/tdlas)."
echo "Provide the trained .pth checkpoint separately before exporting the TorchScript model."
