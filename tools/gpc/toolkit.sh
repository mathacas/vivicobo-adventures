#!/usr/bin/env bash
# GPC Toolkit: installs, updates and checks the GPC tools in a Godot project (headless Godot).
#   bash tools/gpc/toolkit.sh status | verify
#   bash tools/gpc/toolkit.sh install --to <project> [--version X.Y.Z] [--packages a,b]
#   bash tools/gpc/toolkit.sh update [X.Y.Z] [--keep-edits | --save-edits | --discard-edits] [--dry-run]
#   bash tools/gpc/toolkit.sh migrate --from X.Y.Z [--to-version X.Y.Z] [--to <project>]
#   bash tools/gpc/toolkit.sh adopt [--origin a,b]
# Bootstrap (project without the tools): bash <gpc-tools>/tools/gpc/toolkit.sh install --to <project>
# Last line: "TOOLKIT: ok" | "TOOLKIT: N edited" | "TOOLKIT: error ...". Details: toolkit_cli.gd.
# Modes, lock and migrations: addons/gpc_master_tool/toolkit_core.gd.
#
# Godot comes from tools/gpc/qa/godot.sh (GODOT > .gpc/internal/godot_path > PATH > Downloads).
# GPC_TOOLKIT_SOURCE_ONLY=1 source toolkit.sh = only define GODOT and to_os_path (tests/run.sh).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Godot on Windows wants C:/... paths, not Git Bash /c/... ones.
to_os_path() {
  local p="$1"
  [ -d "$p" ] && p="$(cd "$p" && pwd)"
  if command -v cygpath >/dev/null 2>&1; then cygpath -m "$p"; else echo "$p"; fi
}

# Sets GODOT (exits 98 with a message when there is none).
source "$ROOT/tools/gpc/qa/godot.sh"

[ "${GPC_TOOLKIT_SOURCE_ONLY:-}" = "1" ] && return 0 2>/dev/null

ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --to|--source)
      ARGS+=("$1")
      shift
      if [ -d "${1:-}" ]; then ARGS+=("$(to_os_path "$1")"); else ARGS+=("${1:-}"); fi
      ;;
    *) ARGS+=("$1") ;;
  esac
  shift
done

out="$("$GODOT" --headless --path "$(to_os_path "$ROOT")" -s res://addons/gpc_master_tool/toolkit_cli.gd -- "${ARGS[@]}" < /dev/null 2>&1)"
code=$?
# Only the CLI's lines: no engine banner nor exit noise (leaks of the project's autoloads), so the
# last line stays "TOOLKIT: ...".
printf '%s\n' "$out" | tr -d '\r' | grep -v -E "^Godot Engine v|^$|still in use at exit|leaked at exit|^   at: |Unreferenced static"
exit $code
