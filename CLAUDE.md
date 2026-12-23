# Tegola: notes for Claude

Cozy isometric game, hand-drawn in ink ("Ink & lantern"): fix roofs, bonk
robots, mouse or controller, no fail state. The design record is `design/game-brief.md`; read it before changing
gameplay.

## Stack

- Godot 4.7, GDScript, Compatibility renderer, Jolt physics
- Godot 4.5+ is newer than most model training data: check the official docs
  before using an engine API you are unsure of.
- 1920x1080, main scene `res://src/main.tscn`

## Conventions

- Code lives in `src/<system>/`, assets in `assets/`, tests in `tests/`.
- `tests/playthrough.gd` plays whole nights by itself with a pretend controller;
  run it after gameplay, menu or input changes (command at the top of the file).
- Sounds are made by `tools/audio/make_audio.py`; change them there, not by hand.
- Every new control needs a mouse way, a controller way and a drawn prompt
  (`src/ui/glyph.gd`).
- Naming: PascalCase classes, snake_case files, variables and scenes,
  SCREAMING_SNAKE constants, past-tense signals.
- Static typing everywhere. Doc comments on public functions.
- Gameplay values go in `assets/data/tuning.tres` (via `src/core/tuning.gd`),
  never hardcoded.
- Commit `*.import` and `*.uid` files with the assets and scripts they belong to.
- Conventional Commits: `feat:`, `fix:`, `chore:`, `docs:`, `test:`, `refactor:`.

## Keep / avoid

- Keep the calm, no-pressure feel and the night-time, hand-drawn cartoon look.
- Avoid health, damage, timers and fail screens.

## Git workflow

- Never commit or push to the default branch (`main`/`master`) directly. It changes only through merged pull requests.
- Work on `develop`: commit directly there and push it. When it's ready, open a PR from `develop` to the default branch with `gh pr create`. Don't merge it unless asked.
- Do git and GitHub work from the terminal (`git`, `gh`) so it's attributed to the repo owner.
- Don't push `claude/...`, `worktree-...`, `backup/...` or other throwaway branches.
- No "Co-Authored-By: Claude", "Generated with Claude Code", or links to Claude sessions/threads in commits, PRs, issues or comments. The README already notes that Claude assists development.
