#!/bin/bash

#01-install_packages.sh
# 패키지 설치 스크립트

sudo apt update

packages=(
    build-essential
    cmake
    git
    ca-certificates
    # Python runtime used by the TDLAS AI setup script.
    python3
    python3-venv
    python3-pip
    libeigen3-dev
    libboost-all-dev
    htop
    ccrypt
    libgpiod-dev
    gpiod
    libncurses-dev
)

for package in "${packages[@]}"; do
    if ! dpkg -l | grep -q "^ii  $package "; then
        echo "Installing $package..."
        sudo DEBIAN_FRONTEND=noninteractive apt install -y "$package"
    else
        echo "$package is already installed."
    fi
done

# Set global Git configuration for user email and name
git config --global user.email "jh.kim@easyrnd.co.kr"
git config --global user.name "jh.kim"