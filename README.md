# Refraction's Edge

A first-person game about slipping between two overlapping worlds through portals, made for a Brackeys game jam ("strange places"). Built with Godot 4.7, using the Compatibility renderer so it runs on the web.

## Controls

| Action | Keyboard / mouse | Gamepad |
| --- | --- | --- |
| Move | W A S D | Left stick / D-pad |
| Look | Mouse | Right stick |
| Jump | Space | A |
| Focus mode | Q | Y |
| Open portal | Right mouse button | |
| Interact | E | A / B / X |
| Pause | Esc | Back / Start |

Up arrow gets you unstuck if bad geometry traps you.

## Project layout

| Path | What it holds |
| --- | --- |
| `open-world/` | The game level and its scripts; `terrain/` holds the ground, walls and scatter tools |
| `levels/` | Portals, their shaders and materials, environments, and level widgets (switches, movers) |
| `props/` | Placeable scenes: cabin, chandelier, TV, bonfire, NPCs, strange things |
| `player/` | The player character, skin and sounds |
| `autoloads/` | `GameWorld` (portal and world state) and `DarkWorldView` (the mirror-world viewport) |
| `scenes/` | Menus, game UI, loading screens, opening and credits, copied from Maaack's Game Template and customized |
| `scripts/` | Save state (`GameState`, `LevelState`) and the level manager that records it |
| `addons/maaacks_game_template/` | The template plugin itself: autoloads, base menus, scene loader |

### Maaack's Game Template

Menus, options, pausing, scene loading, credits and saving come from [Maaack's Game Template](https://github.com/Maaack/Godot-Game-Template). Its paths are configured in the `AppConfig` autoload (`addons/maaacks_game_template/base/nodes/autoloads/app_config/app_config.tscn`):

- main menu: `scenes/menus/main_menu/main_menu_with_animations.tscn`
- game scene: `scenes/game_scene/game_ui.tscn`, which loads `open-world/Open-World-Level.tscn`
- ending: `scenes/end_credits/end_credits.tscn`

The level ends the game by calling `win()`; the `LevelManager` in `game_ui.tscn` then loads the ending.

Credits are read from [ATTRIBUTION.md](ATTRIBUTION.md).

## Releasing

Export the **Web** preset, then run `deploy-to-itch.sh`, which uploads the build with [butler](https://itch.io/docs/butler/) and tags it with the version in `VERSION`.
