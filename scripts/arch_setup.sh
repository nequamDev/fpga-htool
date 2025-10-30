#!/usr/bin/env bash

set -euo pipefail

echo "[arch_setup] Installing Arch Linux dependencies..."

PKGS=(
  base-devel
  git
  make
  python
  python-pip
  curl
  jq
  iverilog
  gtkwave
)

OPTIONAL_PKGS=(
  httpie
)

echo "[arch_setup] Using pacman to install core packages: ${PKGS[*]}"
sudo pacman -S --needed --noconfirm "${PKGS[@]}"

echo "[arch_setup] Installing optional packages (safe to skip if unavailable): ${OPTIONAL_PKGS[*]}"
sudo pacman -S --needed --noconfirm "${OPTIONAL_PKGS[@]}" || true

echo "[arch_setup] Checking for pipx (optional)"
if ! command -v pipx >/dev/null 2>&1; then
  sudo pacman -S --needed --noconfirm pipx || true
  if command -v pipx >/dev/null 2>&1; then
    pipx ensurepath || true
  fi
fi

echo "[arch_setup] Checking for AUR helper (yay or paru)"
if ! command -v yay >/dev/null 2>&1 && ! command -v paru >/dev/null 2>&1; then
  echo "[arch_setup] No AUR helper found. You can install one later if needed (e.g., yay or paru)."
else
  echo "[arch_setup] AUR helper detected."
fi

echo "[arch_setup] Done."


