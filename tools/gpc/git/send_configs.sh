#!/usr/bin/env bash
# GPC Git: send the configs the human saved in the debug tools (HUD layout, FX/HUD presets,
# defaults) in one commit, touching nothing else.
#   bash tools/gpc/git/send_configs.sh [--dry-run] [--no-push] [--coauthor]
#     --dry-run   only list what would go
#     --no-push   commit only (no pull, no push)
#     --coauthor  add the Claude Co-Authored-By line (when the AI runs it)
# Anything else already staged stays staged and out of this commit (git commit -- <paths>).
# Exit: 0 = sent or nothing to send; 1 = bad option or no list; 2 = commit failed;
# 3 = pull failed; 4 = push failed.
# The GPC Git panel (addons/gpc_master_tool/gpc_git.gd) runs this same script and reads the
# last line "CONFIGS: N ...".
# The list of paths is the project's: GPC_CONFIG_PATHS (default tools/git/config_paths.txt,
# one git pathspec per line, # = comment).

COAUTHOR_LINE="Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
TITLE="Update saved HUD and FX configs"

cd "$(dirname "$0")" && cd "$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "ERROR: can't find the repo root"; exit 1; }

list_file="${GPC_CONFIG_PATHS:-tools/git/config_paths.txt}"
[ -f "$list_file" ] || { echo "ERROR: no config list at $list_file"; exit 1; }
mapfile -t CONFIG_PATHS < <(sed 's/\r$//; /^[[:space:]]*#/d; /^[[:space:]]*$/d' "$list_file")

dry=0; push=1; coauthor=0
for arg in "$@"; do
	case "$arg" in
		--dry-run) dry=1 ;;
		--no-push) push=0 ;;
		--coauthor) coauthor=1 ;;
		*) echo "ERROR: unknown option '$arg' (use --dry-run, --no-push, --coauthor)"; exit 1 ;;
	esac
done

# Changed, deleted, new (not ignored) or already staged config files.
mapfile -t files < <(
	{
		git ls-files -m -d -o --exclude-standard -- "${CONFIG_PATHS[@]}"
		git diff --cached --name-only -- "${CONFIG_PATHS[@]}"
	} | sort -u
)

if [ "${#files[@]}" -eq 0 ]; then
	echo "nada pra mandar"
	echo "CONFIGS: 0 arquivo(s)"
	exit 0
fi

for f in "${files[@]}"; do echo "  $f"; done

if [ "$dry" -eq 1 ]; then
	echo "CONFIGS: ${#files[@]} arquivo(s) iriam (dry-run)"
	exit 0
fi

# New files must be tracked before "git commit -- <paths>" can take them.
if ! out=$(git add -A -- "${files[@]}" 2>&1); then
	echo "$out"; echo "ERROR: git add failed"; exit 2
fi

msg="$TITLE"$'\n\n'
for f in "${files[@]}"; do msg+="- $f"$'\n'; done
if [ "$coauthor" -eq 1 ]; then msg+=$'\n'"$COAUTHOR_LINE"$'\n'; fi

if ! out=$(printf '%s' "$msg" | git commit -q -F - -- "${files[@]}" 2>&1); then
	echo "$out"; echo "ERROR: commit failed"; exit 2
fi

if [ "$push" -eq 1 ]; then
	if ! out=$(git pull -q --rebase --autostash 2>&1); then
		echo "$out"
		git rebase --abort >/dev/null 2>&1
		echo "ERROR: pull failed (rebase undone); the commit is local, nothing was sent"
		exit 3
	fi
	if ! out=$(git push -q 2>&1); then
		echo "$out"; echo "ERROR: push failed; the commit is local"; exit 4
	fi
	echo "CONFIGS: ${#files[@]} arquivo(s) enviados ($(git rev-parse --short HEAD))"
else
	echo "CONFIGS: ${#files[@]} arquivo(s) no commit, sem push ($(git rev-parse --short HEAD))"
fi
