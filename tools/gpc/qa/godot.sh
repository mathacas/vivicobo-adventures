#!/usr/bin/env bash
# GPC QA: finds the Godot console binary and runs it with no visible window.
# Source it (sets GODOT, LOGS, T_START and the gd/_gd_cmd functions) or run it directly from
# anywhere inside a Godot project (it runs at the project root, so no --path):
#   bash tools/gpc/qa/godot.sh --resolution 640x360 -s res://path/to/some_capture.gd
#
# Godot search order (first hit wins):
#   1. GODOT env var
#   2. <project>/.gpc/internal/godot_path (one line, per machine, never committed)
#   3. godot / godot4 on the PATH
#   4. common names in Downloads ($HOME/Downloads, /d/Downloads), newest version first

# Project root: first folder up from this script holding project.godot.
GPC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
while [ "$GPC_ROOT" != "/" ] && [ ! -f "$GPC_ROOT/project.godot" ]; do GPC_ROOT="$(dirname "$GPC_ROOT")"; done
GPC_QA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

_gpc_find_godot() {
  local g f
  if [ -n "$GODOT" ]; then
    [ -x "$GODOT" ] && return 0
    echo "Warning: GODOT=$GODOT does not exist; looking elsewhere." >&2
    GODOT=""
  fi
  f="$GPC_ROOT/.gpc/internal/godot_path"
  if [ -f "$f" ]; then
    g="$(head -1 "$f" | tr -d '\r')"
    [ -n "$g" ] && [ -x "$g" ] && { GODOT="$g"; return 0; }
    echo "Warning: $f points to a missing Godot ($g); looking elsewhere." >&2
  fi
  for g in "$(command -v godot 2>/dev/null)" "$(command -v godot4 2>/dev/null)"; do
    [ -n "$g" ] && [ -x "$g" ] && { GODOT="$g"; return 0; }
  done
  local d
  for d in "$HOME/Downloads" "/d/Downloads"; do
    [ -d "$d" ] || continue
    g="$(ls -d "$d"/Godot_v4*/Godot_v4*_console.exe "$d"/Godot_v4*_console.exe \
          "$d"/Godot_v4*/Godot_v4*_linux.x86_64 "$d"/Godot_v4*_linux.x86_64 2>/dev/null | sort -rV | head -1)"
    [ -n "$g" ] && [ -x "$g" ] && { GODOT="$g"; return 0; }
  done
  return 1
}
_gpc_find_godot || {
  echo "Godot not found: set GODOT=/path/to/godot_console or write the path in .gpc/internal/godot_path"
  exit 98
}

LOGS="${TMPDIR:-/tmp}/gpc_testes"
mkdir -p "$LOGS"
T_START=$(date +%s)

# Windows NEVER show up on the screen of whoever is at the PC. gd <godot args...> runs Godot:
#  - with --headless: directly (no window);
#  - without --headless (needs rendering: prints, pixels): on a hidden Windows desktop
#    ("gpc_tests", via hidden_desktop.cs next to this script). The window exists and renders
#    normally (GPU, get_image, prints) but is not shown, does not flash in the taskbar, never
#    steals focus.
#  - GPC_VISIBLE=1 shows the real window (only with the ok of whoever is at the PC).
# --position off-screen does NOT work: Godot 4.7 brings the window back on screen.
HIDDEN_EXE="$LOGS/hidden_desktop.exe"
_hidden_ready() {
  [ "$GPC_VISIBLE" = "1" ] && return 1
  command -v cygpath > /dev/null 2>&1 || return 1  # not Windows: nothing to hide
  local src="$GPC_QA_DIR/hidden_desktop.cs"
  if [ ! -x "$HIDDEN_EXE" ] || [ "$src" -nt "$HIDDEN_EXE" ]; then
    local csc="/c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe" tmp="$LOGS/hidden_desktop.$$.exe"
    [ -x "$csc" ] || { echo "Warning: no csc.exe; the window will show." >&2; return 1; }
    "$csc" -nologo -out:"$(cygpath -w "$tmp")" "$(cygpath -w "$src")" > /dev/null 2>&1 \
      && mv -f "$tmp" "$HIDDEN_EXE" || { rm -f "$tmp"; echo "Warning: hidden_desktop did not compile; the window will show." >&2; return 1; }
  fi
  return 0
}
# _gd_cmd <args>: builds in GD_CMD the command (direct or hidden); gd <args>: builds and runs.
_gd_cmd() {
  local a
  GD_CMD=("$GODOT" "$@")
  for a in "$@"; do [ "$a" = "--headless" ] && return; done
  _hidden_ready && GD_CMD=("$HIDDEN_EXE" "$(cygpath -w "$GODOT")" "$@")
}
gd() { _gd_cmd "$@"; "${GD_CMD[@]}"; }

# Run directly (not sourced): runs Godot hidden at the project root.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  cd "$GPC_ROOT" || exit 99
  gd --path . "$@"
  exit $?
fi
