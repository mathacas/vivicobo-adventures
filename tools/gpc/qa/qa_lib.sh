#!/usr/bin/env bash
# GPC QA runner library: source it from the project's runners (smoke, milestone QA), which keep
# only their list of tests. Sources godot.sh (GODOT, LOGS, gd/_gd_cmd) and adds:
#   want <name>                     should this test run (QA_ONLY filter)
#   run <name> <godot args...>      runs one test, one output line, sorts FALHA lines
#   qa_import                       godot --import with no ERROR (name: import)
#   qa_scene_errors <name> <timeout> <label> <godot args...>  runs a scene/script, no ERROR
#   qa_fail <name> <text>           a failure found by the runner itself (always NEW)
#   summary <title> <fails> [<label> <out file>]   final lines; exit code = NEW regressions
# Run from the project root (the runners cd there). Known failures: QA_KNOWN_FILE (default
# tools/tests/known_failures.txt). The pt-BR words RESULTADO / FALHA are what the tests print.
source "$(dirname "${BASH_SOURCE[0]}")/godot.sh"

# --- Known failures and selective runs (used by run/summary) ---
# $QA_KNOWN_FILE (default tools/tests/known_failures.txt): "test | text from the FALHA line | reason". A FALHA line of
# that test containing that text is KNOWN; any other FALHA line (or a failure with no FALHA
# line: crash, timeout, ERROR) is a NEW regression. summary prints one machine-readable line.
# QA_ONLY="name1 name2": run only these tests (run/want skip the others, silently).
declare -a KNOWN_T=() KNOWN_P=() KNOWN_SEEN=() QA_NEW=()
declare -A QA_RAN=() QA_ONLY_HIT=()
_known_file="${QA_KNOWN_FILE:-tools/tests/known_failures.txt}"
if [ -f "$_known_file" ]; then
  while IFS= read -r _l || [ -n "$_l" ]; do
    _l="${_l%$'\r'}"
    [[ -z "${_l// }" || "$_l" == \#* ]] && continue
    _t="${_l%% | *}"; _r="${_l#* | }"; _p="${_r%% | *}"
    KNOWN_T+=("${_t// /}"); KNOWN_P+=("$_p"); KNOWN_SEEN+=(0)
  done < "$_known_file"
fi
# want <name>: true when the test should run (no QA_ONLY, or name listed in it).
want() {
  [ -z "$QA_ONLY" ] && return 0
  local o
  for o in $QA_ONLY; do [ "$o" = "$1" ] && { QA_ONLY_HIT["$o"]=1; return 0; }; done
  return 1
}
# _qa_track <name> <code> <log>: sorts the FALHA lines of a finished test into known / new.
# Returns 0 only when the test failed and every FALHA line is known.
_qa_track() {
  local name="$1" code="$2" log="$3" l i hit all_known=1
  QA_RAN["$name"]=1
  [ "$code" -eq 0 ] && return 1
  local -a lines=()
  [ -f "$log" ] && mapfile -t lines < <(grep "FALHA" "$log" | grep -v "RESULTADO" | sed 's/\r$//; s/^[[:space:]]*//')
  if [ ${#lines[@]} -eq 0 ]; then
    QA_NEW+=("$name: código $code, sem linha FALHA (log: $log)"); return 1
  fi
  for l in "${lines[@]}"; do
    hit=0
    for i in "${!KNOWN_T[@]}"; do
      if [ "${KNOWN_T[$i]}" = "$name" ] && [[ "$l" == *"${KNOWN_P[$i]}"* ]]; then
        KNOWN_SEEN[$i]=1; hit=1; break
      fi
    done
    [ $hit -eq 0 ] && { QA_NEW+=("$name: ${l:0:220}"); all_known=0; }
  done
  return $(( 1 - all_known ))
}
# qa_fail <name> <text>: failure found by the runner itself (import, scenes): always NEW.
qa_fail() { QA_RAN["$1"]=1; QA_NEW+=("$1: $2"); }

# run <nome> <args do godot...>: roda, imprime UMA linha (RESULTADO ou o código de saída) e,
# se falhar, as linhas de FALHA/ERRO (no máx. 15). Log completo em $LOGS/<nome>.log.
# Falhou só com FALHA conhecida (known_failures.txt): uma linha, "(só conhecidas)".
run() {
  local name="$1"; shift
  want "$name" || return 0
  local log="$LOGS/$name.log" t0=$(date +%s)
  _gd_cmd --path . "$@"
  timeout "${TEST_TIMEOUT:-300}" "${GD_CMD[@]}" < /dev/null > "$log" 2>&1
  local code=$?
  local res; res=$(grep -E "RESULTADO|SOBREPOSICAO" "$log" | tail -1)
  case "$res" in *"painel×painel: 0  painel×exemplo: 0"*) ;; SOBREPOSICAO*) code=1 ;; esac
  # Crash ao FECHAR o Godot (código >= 128, ex. 139) depois de um RESULTADO com 0 FALHA: o teste
  # passou, o motor é que caiu na limpeza da saída. Conta como ok, com aviso (sem falso negativo).
  # Timeout (124) e testes sem linha RESULTADO continuam valendo pelo código.
  local note=""
  if [ $code -ge 128 ] && [[ "$res" == RESULTADO*" 0 FALHA"* ]]; then
    note="  (aviso: Godot caiu ao fechar, código $code; teste passou)"
    code=0
  fi
  local secs=$(( $(date +%s) - t0 ))
  if [ $code -eq 0 ]; then
    _qa_track "$name" 0 "$log"
    printf "  ok     %-14s %3ss  %s%s\n" "$name" "$secs" "$res" "$note"
  elif _qa_track "$name" "$code" "$log"; then
    printf "  FALHA  %-14s %3ss  %s (só conhecidas)\n" "$name" "$secs" "$res"
  else
    printf "  FALHA  %-14s %3ss  %s (código %s)\n" "$name" "$secs" "$res" "$code"
    grep -E "FALHA|SCRIPT ERROR|Parse Error|^ERROR" "$log" | grep -v "leaked\|still in use\|Unreferenced static" | head -15 | sed 's/^/         /'
    echo "         log: $log"
  fi
  return $code
}

# summary <title> <fails> [<label> <out file>]: the old line, then the new regressions, the known
# ones that vanished and ONE machine-readable line ("<label>: N REGRESSÕES NOVAS | ..."). With
# <out file>, writes the same there. Exit code = number of NEW regressions (known ones don't fail).
summary() {
  local secs=$(( $(date +%s) - T_START )) i o known=0 gone=0 label="${3:-QA}" out="$4"
  local -a gone_l=()
  if [ "$2" -eq 0 ]; then echo "$1: TUDO OK (${secs}s)"; else echo "$1: $2 TESTE(S) COM FALHA (${secs}s)"; fi
  for i in "${!KNOWN_T[@]}"; do
    [ -n "${QA_RAN[${KNOWN_T[$i]}]}" ] || continue
    if [ "${KNOWN_SEEN[$i]}" = 1 ]; then known=$((known + 1)); else
      gone=$((gone + 1)); gone_l+=("${KNOWN_T[$i]} | ${KNOWN_P[$i]}"); fi
  done
  for o in $QA_ONLY; do
    [ -n "${QA_ONLY_HIT[$o]}" ] || echo "Aviso: teste \"$o\" não existe neste script (nada rodou com esse nome)."
  done
  local line="$label: ${#QA_NEW[@]} REGRESSÕES NOVAS | $known conhecidas | $gone conhecidas que sumiram (pode tirar da lista)"
  local body="$LOGS/_qa_summary_$label.txt"
  {
    [ ${#QA_NEW[@]} -gt 0 ] && { echo "Novas:"; printf '  %s\n' "${QA_NEW[@]}"; }
    [ $gone -gt 0 ] && { echo "Sumiram (tirar de $_known_file):"; printf '  %s\n' "${gone_l[@]}"; }
    echo "$line"
  } > "$body"
  cat "$body"
  if [ -n "$out" ]; then
    mkdir -p "$(dirname "$out")"
    { echo "# $(date '+%Y-%m-%d %H:%M') $1${QA_ONLY:+ (só: $QA_ONLY)} (${secs}s)"; cat "$body"; } > "$out"
  fi
  local n=${#QA_NEW[@]}; [ $n -gt 99 ] && n=99
  exit $n
}

# qa_import: Godot --import must log no ERROR / SCRIPT ERROR (full log in $LOGS/import.log).
# One output line; returns 1 (and records a NEW failure) on errors.
qa_import() {
  want import || return 0
  local log="$LOGS/import.log" n
  "$GODOT" --headless --path . --import < /dev/null > "$log" 2>&1
  n=$(grep -E "^ERROR|SCRIPT ERROR" "$log" | grep -cv "leaked\|still in use\|Unreferenced static")
  if [ "$n" -eq 0 ]; then echo "  ok     import"; QA_RAN[import]=1; return 0; fi
  echo "  FALHA  import: $n erro(s)"; grep -E "^ERROR|SCRIPT ERROR" "$log" | head -10 | sed 's/^/         /'
  qa_fail import "$n erro(s) de import/script (log: $log)"
  return 1
}

# qa_scene_errors <name> <timeout s> <label> <godot args...>: runs Godot (hidden when it renders)
# and fails on any engine/script ERROR except shutdown noise. Does not check QA_ONLY: call
# "want <name>" first (one name can cover several scenes). Log: $LOGS/<label with _>.log.
QA_SCENE_NOISE="leaked|never freed|still in use|PagedAllocator|ObjectDB|static string"
qa_scene_errors() {
  local name="$1" secs="$2" label="$3"; shift 3
  local log="$LOGS/${label//[\/ ]/_}.log" n
  _gd_cmd --path . "$@"
  timeout "$secs" "${GD_CMD[@]}" < /dev/null > "$log" 2>&1
  n=$(grep -E "SCRIPT ERROR|^ERROR|^ *ERROR:" "$log" | grep -cvE "$QA_SCENE_NOISE")
  if [ "$n" -eq 0 ]; then echo "  ok     $label"; QA_RAN["$name"]=1; return 0; fi
  echo "  FALHA  $label: $n erro(s)"
  grep -E "SCRIPT ERROR|ERROR:" "$log" | grep -vE "$QA_SCENE_NOISE" | sort | uniq -c | head -5 | sed 's/^/         /'
  qa_fail "$name" "$label: $n erro(s) (log: $log)"
  return 1
}
