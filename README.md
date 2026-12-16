<h1 align="center">
  <img src=".github/assets/tegola-banner.png" alt="Tegola" width="720">
</h1>

*A quiet night of fixing roofs and bonking robots.*

Tegola is a small, cozy isometric game made in Godot. A floating village sits
under the moon, lanterns glowing on every roof, while a few robots pry the tiles
loose. Your mouse pointer is the hammer: bonk the robots, sweep up the scraps
they drop, and patch every roof back up. No health, no timer, no game over.

## Get the game

Ready-to-play builds for Windows, Linux and macOS are on itch.io:
**[egenesio.itch.io/tegola](https://egenesio.itch.io/tegola)**. Buying it there
is the way to support the game. The source code here is public so you can read
it, learn from it or build it yourself.

## How it plays

- **Bonk.** Click a robot to swing the hammer. Scuttlers pop in one hit,
  Pryers take two, Bruisers four. Crates on the roofs break too.
- **Sweep.** Robots and crates burst into purple scraps. Run the cursor over
  them to pick them up.
- **Fix.** Broken roofs flash yellow. Hold the button on one for about a second
  and three scraps patch it.

## Controls

| Input | Action |
|---|---|
| Left click | Swing the hammer; hold on a broken roof to fix it |
| Right-drag, WASD, arrow keys, screen edges | Move the camera |
| Mouse wheel | Zoom |
| Esc | Pause |

## Building from source

You need [Godot 4.7](https://godotengine.org/download) (standard build, not .NET).

1. Clone the repo.
2. Open `project.godot` in the Godot editor, or run `godot --path .` from the
   repo root.
3. Press F5 to play.

## Project layout

| Path | What's there |
|---|---|
| `src/` | GDScript game code, by system (`actors`, `gameplay`, `ui`, `world`, ...) |
| `src/main.tscn` | Main scene |
| `assets/` | Fonts, shaders, and `data/tuning.tres` with every gameplay value |
| `design/game-brief.md` | The design brief: pitch, core loop, scope |
| `production/` | Bug notes and the itch.io page |

## Credits

- Design and development: Elisa
- Fonts: [Shantell Sans](https://github.com/arrowtype/shantell-sans) and
  [Pixelify Sans](https://fonts.google.com/specimen/Pixelify+Sans), both under
  the SIL Open Font License 1.1 (see `assets/fonts/`)

## License

- **Code** (GDScript, shaders, scenes, build scripts): MIT, see [LICENSE](LICENSE).
- **Name, icon, images, itch page and design docs**: all rights reserved.
  Please don't distribute or sell builds under the Tegola name or with its icon.
- **Fonts**: SIL Open Font License 1.1.

The details are in [LICENSE-ASSETS.md](LICENSE-ASSETS.md). Versions up to v1.0
were released under MIT alone.

## Development

[Claude](https://claude.ai), Anthropic's AI assistant, is used to assist in the development of this project.
