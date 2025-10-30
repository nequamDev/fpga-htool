#!/usr/bin/env bash

set -euo pipefail

# Minimal remote Vivado batch build helper
#
# Usage example:
#   REMOTE=user@friend-vivado \
#   REMOTE_PROJECT_DIR=~/heart \
#   TCL_SCRIPT=scripts/vivado_create_project.tcl \
#   PULL_DIR=./artifacts \
#   ./scripts/remote_vivado_build.sh
#
# Variables (env or defaults):
#   REMOTE               - SSH target, e.g., user@host (required)
#   REMOTE_PROJECT_DIR   - Remote project directory (default: ~/heart)
#   TCL_SCRIPT           - TCL script path relative to project root (default: scripts/vivado_create_project.tcl)
#   RSYNC_EXCLUDES       - Additional rsync --exclude patterns (optional)
#   PULL_DIR             - Local directory to store pulled artifacts (default: ./artifacts)

REMOTE=${REMOTE:-}
REMOTE_PROJECT_DIR=${REMOTE_PROJECT_DIR:-"~/heart"}
TCL_SCRIPT=${TCL_SCRIPT:-"scripts/vivado_create_project.tcl"}
PULL_DIR=${PULL_DIR:-"./artifacts"}

if [[ -z "$REMOTE" ]]; then
  echo "[remote_vivado_build] REMOTE is required (e.g., user@host)" >&2
  exit 1
fi

echo "[remote_vivado_build] Syncing project to $REMOTE:$REMOTE_PROJECT_DIR"

# Build rsync exclude list to avoid large or generated dirs
EXCLUDES=(
  "--exclude" ".git/"
  "--exclude" "build/"
  "--exclude" "artifacts/"
  "--exclude" "*.vcd"
)

if [[ -n "${RSYNC_EXCLUDES:-}" ]]; then
  # shellcheck disable=SC2206
  EXCLUDES+=( ${RSYNC_EXCLUDES} )
fi

rsync -az --delete "${EXCLUDES[@]}" ./ "$REMOTE":"$REMOTE_PROJECT_DIR"/

echo "[remote_vivado_build] Running Vivado batch on remote host"
ssh "$REMOTE" "set -e; cd $REMOTE_PROJECT_DIR; vivado -mode batch -source $TCL_SCRIPT"

echo "[remote_vivado_build] Pulling artifacts from remote build directory"
mkdir -p "$PULL_DIR"
rsync -az "$REMOTE":"$REMOTE_PROJECT_DIR"/build/ "$PULL_DIR"/

echo "[remote_vivado_build] Done. Artifacts in: $PULL_DIR"


