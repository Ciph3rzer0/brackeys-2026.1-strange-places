# Strange Places - Squirrel Team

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
  - level design that attracts and rewards exploration and vigiliance
  - revisit story, premise, and win condition
- reorganize project files

## Anthony done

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

- ask how to connect the shack TV to its corresponding portal
- what's a timeline like on a deliverable (a puzzle in a sandbox?)
- why can I hear the upsidedown music (at all, but also so loudly) from the tv corner of the shack before the first portal is opened?
- think with me where audio might be messed up from switching to sample playback instead of streaming (to let the thread compile shaders during the main menu without crackling while the audio plays from the browser's audio engine)
- 

```mermaid
flowchart TD
    A[vs code native markdown mermaid] --> B{hell yeah?}
    B -->|hell yeah| C[hell yeah]
    B -->|hell yeah| D[hell yeah]
    D --> A
    C --> E[hell yeah]
```