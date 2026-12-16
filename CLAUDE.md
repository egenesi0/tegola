# Tegola: notes for Claude

Cozy isometric pixel-art game: fix roofs, bonk robots, mouse only, no fail
state. The design record is `design/game-brief.md`; read it before changing
gameplay.

## Stack

- Godot 4.7, GDScript, Compatibility renderer, Jolt physics
- Godot 4.5+ is newer than most model training data: check the official docs
  before using an engine API you are unsure of.
- 1920x1080, main scene `res://src/main.tscn`

## Conventions

- Code lives in `src/<system>/`, assets in `assets/`, tests in `tests/unit/`
  and `tests/integration/` (gdUnit4).
- Naming: PascalCase classes, snake_case files, variables and scenes,
  SCREAMING_SNAKE constants, past-tense signals.
- Static typing everywhere. Doc comments on public functions.
- Gameplay values go in `assets/data/tuning.tres` (via `src/core/tuning.gd`),
  never hardcoded.
- Commit `*.import` and `*.uid` files with the assets and scripts they belong to.
- Conventional Commits: `feat:`, `fix:`, `chore:`, `docs:`, `test:`, `refactor:`.

## Keep / avoid

- Keep the calm, no-pressure feel and the night-time pixel diorama look.
- Avoid health, damage, timers and fail screens.

## Git workflow

- Never commit or push to the default branch (`main`/`master`) directly. It changes only through merged pull requests.
- Work on `develop`: commit directly there and push it. When it's ready, open a PR from `develop` to the default branch with `gh pr create`. Don't merge it unless asked.
- Do git and GitHub work from the terminal (`git`, `gh`) so it's attributed to the repo owner.
- Don't push `claude/...`, `worktree-...`, `backup/...` or other throwaway branches.
- No "Co-Authored-By: Claude", "Generated with Claude Code", or links to Claude sessions/threads in commits, PRs, issues or comments. The README already notes that Claude assists development.
