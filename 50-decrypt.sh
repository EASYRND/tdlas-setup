#!/bin/bash

cd "$(dirname "$0")"

if [ -f "51-sources.sh.cpt" ]; then
    echo "Decrypting 51-sources.sh.cpt..."

    if [ "${TDLAS_SETUP}" = "true" ]; then
        echo "Using predefined decryption key..."
        ccrypt -d -c -K "${TDLAS_DECRYPTION_KEY}" 51-sources.sh.cpt >> 51-sources.sh
    else
        echo "Enter password..."
        ccrypt -d -c 51-sources.sh.cpt >> 51-sources.sh
    fi
fi

if [ -f "51-sources.sh" ]; then
    mv -v 51-sources.sh ./temp/
    chmod +x "./temp/51-sources.sh"
    ./temp/51-sources.sh

    if [[ "${TDLAS_TYPE}" = "das" || "${TDLAS_TYPE}" = "DAS" ]]; then
        cd ~/sources/das
        mkdir build
        cd build
        cmake -S .. -B . -D CMAKE_BUILD_TYPE=Release
        make -j4
        sudo make install
        sudo ln -sf /opt/tdlas/das /usr/local/bin/das
        sudo ln -sf /opt/tdlas/broadcast_receiver /usr/local/bin/broadcast_receiver
    fi

    if [[ "${TDLAS_TYPE}" = "wms" || "${TDLAS_TYPE}" = "WMS" ]]; then
        cd ~/sources/cfwms
        mkdir build
        cd build
        cmake -S .. -B . -D CMAKE_BUILD_TYPE=Release
        make -j4
        sudo make install
        sudo ln -sf /opt/tdlas/cfwms /usr/local/bin/cfwms
    fi

    if [[ "${TDLAS_TYPE}" = "tdlas" || "${TDLAS_TYPE}" = "TDLAS" ]]; then
        cd ~/sources/tdlas
        mkdir -p build
        cd build
        AI_PYTHON="/opt/tdlas/ai/.venvs/tdlas-ai/bin/python"
        if [[ ! -x "$AI_PYTHON" ]]; then
            echo "LibTorch environment is missing: $AI_PYTHON" >&2
            echo "Run 07-ai.sh before building the TDLAS application." >&2
            exit 1
        fi
        if ! TORCH_CMAKE_PREFIX="$("$AI_PYTHON" -c 'import torch; print(torch.utils.cmake_prefix_path)')"; then
            echo "Could not locate LibTorch from $AI_PYTHON." >&2
            exit 1
        fi
        if ! TORCH_LIB_DIR="$("$AI_PYTHON" -c 'import pathlib, torch; print(pathlib.Path(torch.__file__).resolve().parent / "lib")')"; then
            echo "Could not locate LibTorch libraries from $AI_PYTHON." >&2
            exit 1
        fi
        cmake -S .. -B . \
            -U '*TORCH*' \
            -U '*Torch*' \
            -U '*torch*' \
            -U '*Caffe2*' \
            -U 'c10_*' \
            -D CMAKE_BUILD_TYPE=Release \
            -D TDLAS_ENABLE_AI=ON \
            -D Torch_DIR="${TORCH_CMAKE_PREFIX}/Torch" \
            -D CMAKE_PREFIX_PATH="$TORCH_CMAKE_PREFIX" \
            -D CMAKE_BUILD_RPATH="$TORCH_LIB_DIR" \
            -D CMAKE_INSTALL_RPATH="$TORCH_LIB_DIR" || exit 1
        cmake --build . --parallel 2 || exit 1
        if ldd ./tdlas | grep -q 'not found'; then
            echo "Built TDLAS has unresolved shared-library dependencies." >&2
            ldd ./tdlas >&2
            exit 1
        fi
        TORCH_CPU_LIBRARY="$(ldd ./tdlas | awk '$1 == "libtorch_cpu.so" && $2 == "=>" {print $3}')"
        if [[ "$TORCH_CPU_LIBRARY" != "${TORCH_LIB_DIR}/libtorch_cpu.so" ]]; then
            echo "Built TDLAS uses an unexpected LibTorch library: ${TORCH_CPU_LIBRARY:-not found}" >&2
            echo "Expected: ${TORCH_LIB_DIR}/libtorch_cpu.so" >&2
            exit 1
        fi
        sudo make install || exit 1
        sudo ln -sf /opt/tdlas/tdlas /usr/local/bin/tdlas
        sudo ln -sf /opt/tdlas/dashboard /usr/local/bin/tdlasinfo
        sudo ln -sf /opt/tdlas/broadcast_receiver /usr/local/bin/tdlasbr
    fi
fi