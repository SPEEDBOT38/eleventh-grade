<div align="center">

<img src="docs/img/logo.png" alt="ELEVENTH GRADE" width="520">

### The last pair standing passes. Everyone else repeats eleventh grade. Forever.

**A 2v2 tag fighter and school adventure set in an Indian school, drawn like a printed comic.**

![Engine](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)
![Language](https://img.shields.io/badge/GDScript-39%2C500%20lines-355570)
![Platform](https://img.shields.io/badge/Windows-x64-0078d4)
![Campaign](https://img.shields.io/badge/campaign-96%20steps-e8a33d)
![Status](https://img.shields.io/badge/story-playable%20start%20to%20finish-3fa34d)

![Ashwatthama, the final boss](docs/img/hero.jpg)

</div>

Friday, 3:59 PM. The last class before the final exam. That night, seven students each find a cursed report card on their pillow.

On Monday the school gate locks behind them, and a voice on the PA reads out the rule: *you will fight in pairs, two against two. The last pair standing passes.*

Something old and enormous has climbed out from under the assembly ground. He has one question on his paper, and he won't tell anyone what it is.

<div align="center">

![A fight in motion](docs/img/fight.gif)

</div>

## At a glance

| | |
|---|---|
| **7** playable students, each with their own mechanic | **6** bosses, from a living attendance register to an immortal warrior |
| **16** story fights across **5** acts | **44** comic-panel story scenes built from **75** story panels |
| **18** fight stages and a whole school to walk through | **949** animation frames across **35** characters |
| **16** stage hazards and **11** objects you can kick, throw and ring | English and Hindi sound words, a full soundtrack |

## The fighting

![Two against two](docs/img/fight.jpg)

Every fight is two against two. One of you is on point, the other waits off-screen, and the whole system is built around using both.

- **Chain, launch, juggle.** Light into heavy into special, a launcher into an air combo, a wall splat at the end of it.
- **Tag and assist.** Call your partner in for one hit, or swap them in mid-combo. If your partner is knocked out you can still tag: they come back as the *Backbencher*, a ghost with one last move in them.
- **Supers and cut-ins.** Meter builds as you fight. Spend it and the comic panel takes over the screen.
- **Chits.** One-shot cheat slips you smuggle into a fight: Paper Jet, Ruler Slap, Chalk Bomb.
- **Dares.** The crowd shouts a side goal ("hit him from the air five times") and pays out when you pull it off.
- **The room fights back.** Dustbins to kick, desks to throw, a school bell to ring, chalk raining from the ceiling, walls that close in, and on Parents' Day your own parents watching from the back and commenting on every mistake.

### Seven students, seven ways to fight

| Student | Role | How they fight |
|---|---|---|
| **Adi** | The backbencher nobody notices | Marks pile up as he lands hits and cash out as free specials |
| **Kabir** | The loud one | Throws insults that become literal explosions |
| **Ishaan** | PT captain | Rushdown: the fastest feet in the school |
| **Neel** | Tech kid | Zoner who builds his specials out of lab junk |
| **Golu** | Canteen tycoon | Grappler who cooks mid-fight: eats to heal, feeds his partner |
| **PK** | Pen Fight King | Every pen dropped in the arena joins his army |
| **Dev** | The Duster's wielder | Fights with a living blackboard duster that talks, but only to him |

## The bosses

The school itself is the enemy. Each boss is a piece of school life grown monstrous, with its own rules.

| | |
|---|---|
| ![The Drill Master](docs/img/boss_drill.jpg) | ![Board Results](docs/img/boss_board.jpg) |
| **The Drill Master.** A loudspeaker-chested PT sergeant. His whistle freezes you unless you jump, his punch throws you the length of the ground, and when he leaps off the top of the screen you have one second to get out of the ring on the floor. | **Board Results.** The exam notice board, walking. It marks you while you fight. |
| ![The Register](docs/img/boss_register.jpg) | ![Parents' Day](docs/img/ptm.jpg) |
| **The Register.** The attendance book that has been marking everyone ABSENT. | **Parents' Day.** Not a boss. Worse. Your rivals, with your parents in the audience. |

And under the assembly ground, **Ashwatthama**: cursed to live forever, three phases, a counter for every move he has already seen you use, and no way to beat him by out-fighting him.

## The school

![Walking the school](docs/img/school.jpg)

Between fights you walk the school: corridors, the canteen, labs, the staff room, the water tanks, the roof. Each friend has a skill for getting around, mobs block the corridors, classmates hand out side jobs, and the canteen sells food that you eat on the way into the next fight.

## The story

![A story panel](docs/img/story.jpg)

Five acts, told in comic panels: Friday, Monday, the exam hall, Parents' Day, and the last question.

The knockout stamp says ABSENT, and it means it: lose, and the world stops seeing you. Your name fades from the lockers and the lists. Only one pair can pass, and there are seven friends, and sooner or later somebody does the arithmetic.

It is a story about attendance. About a school, the one place where every morning somebody reads out every name and waits for an answer, and about someone who has been waiting five thousand years for his to be called.

## Play it

**Windows build:** run `EleventhGrade.exe` from the build folder (see [Building the Windows exe](#building-the-windows-exe)). No install, no dependencies.

**From source:**

1. Install **Godot 4.8** (standard build, no .NET needed): `winget install GodotEngine.GodotEngine`
2. Clone the repo, then open `project.godot` and press **F5**, or:

```bash
godot --path .
```

The game renders at a logical 640×360 in a 1600×900 window, using the D3D12 renderer on Windows.

## Controls

| Action | Keys |
|---|---|
| Move / crouch / jump | `A` `D` / `S` / `W` or `Space` (arrow keys also work) |
| Light / Heavy / Special | `J` / `K` / `L` (or `Z` / `X` / `C`) |
| Tag partner | `U` (or `Q`) |
| Assist | `I` (or `E`) |
| Super | `O` (or `V`) |
| Taunt | `P` (or `T`) |
| Pause | `Esc` |

- **Dash:** double-tap a direction.
- **Launcher:** `W` + `K`.
- **Throw:** forward + `K` when you're right next to someone.
- **Block:** hold back to block high, or back + down to block low.
- **In the school:** hold `L` to sprint, `U` swaps who you're walking as, `I` opens the journal, `P` opens the map.
- **In the tutorial:** `Tab` skips a lesson.

## Under the hood

The whole game is GDScript: about 39,500 lines in 136 files, and `main.tscn` is the only scene file. Every screen, fighter, menu and effect is built in code.

- **Fixed-step fight simulation.** Fights step 60 times a second regardless of the display, and the renderer interpolates between steps, so a 144 Hz screen gets 144 smooth frames from 60 logic ticks.
- **Retained drawing.** The HUD, fighters, hazards and props each redraw only when their own picture changes, which keeps the cost of a fight step low.
- **A comic renderer.** Ink outlines, halftone shading, impact frames, speed lines and lettered sound words are drawn by a shared ink library, not baked into the art.
- **A bot that plays the whole game.** One command plays the campaign start to finish, either by steering the simulation or by pressing the same keys a player would, and reports any step it could not finish.
- **A story validator.** It checks every campaign step, cutscene, fight config and walk goal for dead ends before the game ever runs.
- **Built-in profilers.** Frame pacing, cost per fight step, and time spent in every node's drawing, all behind command-line flags.

### Developer flags

Pass these after `--`. For example: `godot --path . -- --fight=act1_bunty`.

| Flag | What it does |
|---|---|
| `--fight=<id>` | Jump straight into a story fight. The ids are in `scripts/story/fights.gd`. |
| `--vs=a,b:c,d` | Start a custom 2v2, for example `--vs=hero,rage:rival_bunty,rival_chintu`. |
| `--step=<n>` | Start the campaign at step *n* (there are 96). |
| `--ai` / `--autopilot` | The game plays your side, in fights / on walks. |
| `--e2e --speed=8` | Play the whole campaign unattended and report steps that got stuck or forced. Add `--human` to use real player controls. |
| `--shot=<s> --shotpath=res://…` | Save a screenshot after *s* seconds. |
| `--perf` / `--pacelog` / `--steplog` / `--drawprof` | Frame times, frame pacing, cost per fight step, and draw cost per node type. |
| `--fresh --nosave` | Ignore the save file and don't write one. |
| `--savepath=user://x.json` | Use a different save file. |

Check the story data:

```bash
godot --headless --path . -- --scene=res://scripts/story/validate.gd --quit=20 --fresh --nosave
```

### Building the Windows exe

```bash
bash tools/build_win.sh
```

This assembles `build/EleventhGrade/` with `EleventhGrade.exe` (the Godot 4.8 release runtime) and only the files the game needs at run time. Zip the folder to share it.

### Project layout

```
scripts/
  autoload/   game state, input map, audio, post-processing
  fight/      arena, fighters, HUD, FX, chits, dares, crowd; chars/ = one file per kit, hazards/, bosses/, mobs/
  world/      the school: rooms, walking, mobs, quests, walk events
  story/      campaign steps, cutscenes, fight configs, validator, playthrough bot
  ui/         menus, duo select, chit pick
  art/        shared ink, halftone and lettering helpers
  dev/        profilers
assets/       character sheets, stages, rooms, story panels, audio
tools/        build and test scripts
docs/         balance notes, README images
```

Design docs: [PRD](PRD.md) · [Architecture](ARCHITECTURE.md) · [Balance](docs/BALANCE.md)

## Notes

- This is a personal, non-commercial project.
- The voice lines are placeholders and will be replaced.
