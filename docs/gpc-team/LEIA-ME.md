# GPC Team: an AI team in Claude Code

**GPC Team** is a "team" of Claude Code chats, each owning an area of the project, with a coordination in the middle. It came from the GPC World project (a Godot game), but works for any project: swap the names, folders and tests.

**Language:** the kit is written in English (it is instructions for the AI). The human's language is configurable: set it in `CLAUDE-equipe.md` ("human's language: <...>") and in the "Always" line of each agent.

## How it works

- **You talk to a single chat: coordination.** It receives requests, splits them among the specialists, keeps two from touching the same file at once, checks the result and does commit/push (only with your ok).
- **Specialists** (files in `.claude/agents/`): each has a role, area rules and the right model/effort. Coordination calls them as a subagent (`Agent` with `subagent_type: "<name>"`) or opens a new chat using the file as a briefing.
- **Architecture designs first, code implements after.** A new system or a new link between systems goes through the architect (stronger model, high effort) before any code.
- **QA tests before it reaches you.** Minimum test on every change; full battery only at the milestone (before commit).
- **Your decisions** (taste, direction) are noted by the producer; **tasks** live in the backlog.
- **Credit economy** is everyone's rule (`CLAUDE-equipe.md` and `docs/fluxo-economia.md`): few chats at the same time, messages only when finished or blocked, short reports, chats renewed when they get big (handoff in `.gpc/internal/handoff/`).

## Install

1. Copy `.claude/agents/` and `docs/fluxo-economia.md` into your project.
2. Paste the content of `CLAUDE-equipe.md` into the project's `CLAUDE.md` (create it if missing) and fill in the `<...>`.
3. Adjust each agent: name, emoji, area folders, test commands. Delete the roles that make no sense (e.g. no audio = no `audio.md`).
4. Put `.gpc/internal/` in `.gitignore` (handoffs are local).
5. Open Claude Code and say: "You are coordination. Read CLAUDE.md." Done: ask for things normally.

## Tips we learned

- What costs most is waking a big chat: each message rereads the whole history. Group requests into batches.
- Make tests speak by number on a single line ("0 new regressions"), so nobody has to read a log.
- Everything routine (send configs, check names, run tests) becomes a script: the AI calls it in 1 command.
- Ask for a checklist to test, with the scene/screen to open for each item.

## How it looks in GPC World (example)

There each role has a name and emoji (it gives personality and makes it easy to remember who does what). Use your own:

| Role | Kit file | In GPC World |
|---|---|---|
| Coordination | (main chat) | 🧠 Vivicobo |
| Producer | `producer.md` | 🎬 Marina |
| Backlog | `backlog.md` | 📋 Warflin |
| Art | `arte.md` | 🎨 Vivi |
| UI/UX | `ui.md` | ✨ Bruno |
| VFX | `vfx.md` | 🔮 Dodo |
| Level design | `level.md` | 🏗️ Pedro |
| Audio | `audio.md` | 🎵 Vitinho |
| Architecture | `arquitetura.md` | 🏛️ Max |
| Code | `codigo.md` | 💻 Teteu |
| QA | `qa.md` | 🐞 Shuba |
| Optimization | `otimizacao.md` | ⚡ Reges |

To rename: change the `name:` and the file name (both equal) and the "You are ..." in the text.

## Generate the zip

`bash tools/gpc-team/empacotar.sh` generates `exports/gpc-team.zip` (the `exports/` folder does not go to git).
