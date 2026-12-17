#!/usr/bin/env bash
# GPC Tasks for the AI chats (planos/ferramentas-gpc.md 1.3): one command, only what changed.
#   bash tools/gpc/gpc_tasks.sh read [--peek] [--all] [--as <name>]
#   bash tools/gpc/gpc_tasks.sh batch .gpc/internal/batches/<date>.json
#   bash tools/gpc/gpc_tasks.sh fixed <id> "<note>" [--agent <name>]
#   bash tools/gpc/gpc_tasks.sh comment <id> "<text>" [--agent <name>]
# Runs addons/gpc_master_tool/gpc_tasks_cli.gd headless (finds Godot with tools/gpc/qa/godot.sh).
# Local files only: no git, no network. Exit code = the CLI's (0 ok, 1 bad command / missing card).

cd "$(dirname "$0")/../.." || { echo "ERROR: can't find the repo root"; exit 99; }
source tools/gpc/qa/godot.sh
out=$("$GODOT" --headless --path . -s res://addons/gpc_master_tool/gpc_tasks_cli.gd -- "$@" 2>&1)
code=$?
# Only the CLI's lines (no engine banner or exit noise).
printf '%s\n' "$out" | tr -d '\r' | grep -v -E "^Godot Engine v|^$|still in use at exit|leaked at exit|^   at: |Unreferenced static"
exit $code
