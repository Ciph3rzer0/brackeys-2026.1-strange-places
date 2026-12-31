# Refraction's Edge — *Squirrel Team*

`3D` `web` `portal` `exploration` `platformer` `puzzle`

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
| `addons/shader_precompile/` | Compiles the web build's shaders in parallel while it loads; each web export updates its shader list |
| `addons/maaacks_game_template/` | The template plugin itself: autoloads, base menus, scene loader |

## Anthony to-do

- terrain3d
  - finish tunnel through mountain
  - scatter trees and rocks
- modeling/animating
  - remake bush monsters / animations from glbs
  - remake cathedral and cabin from glbs
    - set dressing
  - better foliage for the overworld scatter
  - weird shit for the updside down
  - probably lost the bush monsters .blend?  remake that to add animations
  - code in chase for the upside down
- cabin
  - better set dressing and texturing for the interior
  - improve collision
- cathedral
  - offer salvation for falling after entering upside down
  - improve collision
- audio
  - music: overhaul overworld theme
  - sfx: revisit bush monster sounds (stick cute in the overworld?)
- game loop
  - puzzle design that expands usage of portals, platforming, and gliding
  - level design that encourages exploration and rewards vigiliance
  - revisit story, premise, and win condition
- reorganize project files

## Anthony done

- 12/18 - fixed shack darkworld visibility/collision; added tunnel; fixed some UVs in the blender cabin; updated mixer signal chain to add reverb only in dark world
- 12/17 - new candidate draft for overworld music
- terrain
  - 12/15 - added terrain3d back to project
  - 12/15 - mountain boundaries
  - 12/15 - hilly interior
  - 12/15 - angle-dependent textures
- 12/15 - added new streamers to fall animation
- cabin
  - 12/13 - overhauled collision
  - 12/12 - recreated lost blend file with glb
  - 12/12 - updated table and chair models, leveled indoors and porch floors

## Anthony notes

### addressing the 30+ second load time and initial stuttering in the browser build

- Claude suggested it came from translating shaders to Direct3D 11 which compiles slowly and can't be compiled in advance with Compatibility mode.  The biggest costs were bonfire fire (10s), bonfire sparks (10s), and terrain shader (15s)
- bonfire's fire and sparks no longer have turblulence (cost about 20s of load time)
- hiding the remaining load
  - started loading a stripped copy of the level (no scripts, sound, or collision) in hidden views and reveals one material at a time, with short delays between compiles.  Terrain compiles during splash, everythign else waits for menu, and the copy is removed before the real level arrives
  - added a mouse effect to the load screen to hopefully distract the user for a bit during this new loading
- BETTER BUT STILL PRETTY SHIT LOL

### notes for Josh

- [x] ask how to connect the shack TV to its corresponding portal
- [ ] why can I hear the upsidedown music (at all, but also so loudly) from the tv corner of the shack before the first portal is opened?
- [ ] tuning the portal collision (currently feels like you have to enter and then exit to trigger a portal entry)
- [ ] what are the deliverables, and what is the timeline like on them (puzzle in a sandbox?)
  - 12/18 - got a system for moving the strange object to the location the portal spawns


### misc notes to self

- [ ] do we want to even maintain this as a browser export with all these rendering/loading issues?
- [ ] player may be confused by the portal returning after they look away and look back, thinking it's a new portal...maybe retain some muted visual and/or a text prompt to inform them of the situation
- [x] reverb should probably be on the main channel, but only enabled while in dark world, rather than having a dedicated dark world channel
- [x] 'look mode' would be cool with binocular-view (scroll to zoom, overlay a semi-transparent binocular frame)
- [ ] should consolidate the cathedral and cabin interiors with their exteriors in scenes for easier moving in the overworld
- [ ] seems unnatural to have these buildings really out of nowhere.  add some proximate environment set dressing, like fences, stone/wood piles or beaten/gravel paths from the doors, even if they're short
- [x] dev mode should have speed controls with the mouse cursor or shift = sprint, and ctrl should be the down movement key
- [ ] since I'm using a lightmap probe anyway, can I get some more interesting light effects to bake than the flat area light I was using for simplicity?
- [ ] transpose overworld theme to same key as dark world
- [ ] some kind of visual or audio cue that a 'strange object' is nearby?
- [ ] easy to forget the look button...add an inconspicuous, permanent UI element (same for zooming into binoc mode)
- [ ] record/add 'jiggle doorknob' sound effect
- [ ] add a warning to the splash screen to expect some momentary stuttering on first load (is there an animation that can be decoupled from the game thread?)
- [ ] crazy audio fuckery on game load in browser, even after the thread load should've settled (thought I heard the original overworld theme for sec? can't replicate, maybe I'm crazy)
- [ ] can't rotate camera to the left specifically after interacting with TV in shack rofl wtf
- [ ] don't let the camera leave the shack (can push it out if running face-first towards camera into a wall)
- [ ] replace the shackBlocker with something more visually evocative of the magical world (throbbing, emissive, purple, thorny vines?)

```mermaid
flowchart TD
    A[vs code native markdown mermaid] --> B{hell yeah?}
    B -->|hell yeah| C[hell yeah]
    B -->|hell yeah| D[hell yeah]
    D --> A
    C --> E[hell yeah]
```