#!/usr/bin/env bash
# Quick test (run after each change):
#   bash tools/tests/smoke_rapido.sh
# 1) import with no errors  2) every script compiles  3) cleaning rules on the test room
# 4) the room runs with no ERROR  5) GPC tools intact.
# One line per test; full logs in the logs folder. Exit code 0 = no new regression.
cd "$(dirname "$0")/../.." || exit 99
source tools/gpc/qa/qa_lib.sh

fails=0
qa_import || fails=$((fails + 1))
run compile --headless -s res://tools/tests/compile_check.gd || fails=$((fails + 1))
run clean --headless --fixed-fps 60 -s res://tools/tests/clean_check.gd || fails=$((fails + 1))
run levels --headless --fixed-fps 60 -s res://tools/tests/level_switch_check.gd || fails=$((fails + 1))
run doors --headless --fixed-fps 60 -s res://tools/tests/door_sign_check.gd || fails=$((fails + 1))
if want room; then
  qa_scene_errors room 120 room --headless --quit-after 240 res://scenes/levels/test_room.tscn || fails=$((fails + 1))
  qa_scene_errors casa 120 casa --headless --quit-after 240 res://scenes/levels/casa.tscn || fails=$((fails + 1))
  qa_scene_errors fase1 120 fase1 --headless --quit-after 240 res://scenes/levels/fase1.tscn || fails=$((fails + 1))
fi
if want toolkit; then
  t0=$(date +%s); tk_log="$LOGS/toolkit.log"
  timeout "${TEST_TIMEOUT:-300}" bash tools/gpc/toolkit.sh verify < /dev/null > "$tk_log" 2>&1
  tk_line=$(grep "^TOOLKIT:" "$tk_log" | tail -1)
  tk_secs=$(( $(date +%s) - t0 ))
  if [ "$tk_line" = "TOOLKIT: ok" ]; then
    printf "  ok     %-14s %3ss  %s\n" toolkit "$tk_secs" "$tk_line"; QA_RAN[toolkit]=1
  else
    printf "  FALHA  %-14s %3ss  %s\n" toolkit "$tk_secs" "${tk_line:-sem linha TOOLKIT}"
    qa_fail toolkit "${tk_line:-sem linha TOOLKIT} (log: $tk_log)"; fails=$((fails + 1))
  fi
fi
summary "SMOKE" "$fails" SMOKE ".gpc/internal/smoke_last.txt"
