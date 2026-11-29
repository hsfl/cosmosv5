#!/usr/bin/env bash
# Initialize cosmosv5 submodules for a specific layer.
# Usage: ./setup.sh [kernel|micro-agent|simulator|agent|modules|ground-station|all]
# Default: agent
# agent and above also initialize realms (example realms, e.g. sttr).
# Use 'all' to also initialize the resources submodule (physics data files, ~21 MB).

set -e

LAYER="${1:-agent}"

case "$LAYER" in
    kernel)          MODULES="kernel" ;;
    micro-agent)     MODULES="kernel micro-agent" ;;
    simulator)       MODULES="kernel micro-agent simulator" ;;
    agent)           MODULES="kernel micro-agent simulator agent realms" ;;
    modules)         MODULES="thirdparty kernel micro-agent simulator agent modules realms" ;;
    ground-station)  MODULES="thirdparty kernel micro-agent simulator agent modules ground-station realms" ;;
    all)             MODULES="thirdparty kernel micro-agent simulator agent modules ground-station realms" ;;
    *)
        echo "Usage: $0 [kernel|micro-agent|simulator|agent|modules|ground-station|all]"
        echo ""
        echo "  kernel          — math, time, JSON, serial (bare-metal safe)"
        echo "  micro-agent     — adds networking, file transfer, hardware drivers"
        echo "  simulator       — adds orbital mechanics (no agent framework)"
        echo "  agent           — full COSMOS: agents, physics, propagation  [default]"
        echo "  modules         — adds pluggable modules (file, websocket, propagator)"
        echo "  ground-station  — adds ground station hardware and agents"
        echo "  all             — everything, including physics resource files (~21 MB extra)"
        exit 1 ;;
esac

echo "Initializing submodules for layer: $LAYER"
# shellcheck disable=SC2086
git submodule update --init $MODULES

# resources is marked update=none in .gitmodules to prevent accidental pulls.
# Override that setting explicitly when the user requests 'all'.
if [ "$LAYER" = "all" ]; then
    echo "Initializing resources submodule..."
    git -c submodule.resources.update=checkout submodule update --init resources
fi

# Refuse workspace pushes that reference unpushed submodule commits
# (otherwise other users' pulls fail with "upload-pack: not our ref").
git config push.recurseSubmodules check
git submodule foreach --quiet 'git config push.recurseSubmodules check'

echo "Done."
