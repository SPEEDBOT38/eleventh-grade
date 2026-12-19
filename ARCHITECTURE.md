# ELEVENTH GRADE — architecture contract

Godot 4.8 (4.3+ compatible GDScript), 640x360, everything drawn in code (grey-box pixel art; sprite pass is M3).
No `.tscn` except `main.tscn`. **No `class_name`** — reference scripts by path (`extends "res://..."`, `preload(...)`).
Full design: `PRD.md`.

## Run / test
```
G="/c/Users/divya/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe"
"$G" --headless --path . -- --vs=hero,rage:sports,tech --ai --speed=4 --quit=30 --fresh --nosave   # CPU vs CPU
"$G" --headless --path . -- --fight=<fights.gd id> --ai --quit=30 --fresh --nosave
"$G" --headless --path . -- --scene=res://scripts/world/corridor.gd --quit=5 --fresh --nosave
"$G" --path . -- <args> --shot=6 --quit=7      # windowed; saves shots/shot.png (Read it to look). Use shotpath=res://shots/x.png
```
Flags (after `--`): `--fight=id`, `--vs=a,b:c,d` (`--stage=id`, `--mob=N` = enemies on field), `--scene=path`,
`--step=N` (campaign), `--ai` (CPU drives team 0), `--speed=N`, `--quit=S`, `--shot=S`, `--fresh`, `--nosave`, `--allchem`.
A clean run prints nothing but the banner (+ `FIGHT RESULT ...`). Any `SCRIPT ERROR`/`Parse Error` = broken.
GDScript gotcha: `var x := <Variant expr>` fails to parse ("cannot infer"). Use `var x: float = ...`.

## Files & owners (only edit files you own; core edits = small surgical additive Edit-tool replacements, never Write)
| Path | Owner |
|---|---|
| `scripts/autoload/game.gd` (state, router, campaign, input), `sfx.gd`, `scripts/fight/{arena,fighter,projectile,ai,player_ctl}.gd`, `scripts/art/art.gd` | CORE |
| `scripts/fight/chars/{hero,rage,sports,tech}.gd` | kits-A |
| `scripts/fight/chars/{tycoon,pen,duster,circuit}.gd`, `scripts/fight/mobs/*.gd` | kits-B |
| `scripts/fight/bosses/*.gd`, `scripts/fight/hazards/*.gd` (except ptm.gd) | bosses |
| `scripts/world/*`, `scripts/art/stages.gd` | world |
| `scripts/story/*`, `scripts/ui/*`, `scripts/autoload/music.gd`, `scripts/fight/hazards/ptm.gd` | story-ui |

## Global state (`Game.state`, saved as JSON — only JSON-safe values)
`act, step, move_stats {}, junk (Tech currency + shop), coins, chem {"a+b": 0..3}, flags {}, cards [ids], rooms [ids unlocked],
party [2 char ids], roster [unlocked char ids], insults (Rage's persistent charges), max_hp_penalty (shame, Act 4),
upgrades [ids e.g. "bell_mute"], items [food ids], settings {music, sfx}`.
Helpers: `Game.chem(a,b)`, `Game.add_chem(a,b,n)`, `Game.flag(name)`, `Game.has_upgrade(id)`, `Game.NAMES/TITLES/COLORS/CHARS`,
`Game.event` signal bus `(name, data)` — e.g. `Game.event.emit("insult", {"target":"rage"})`.

Locked names: hero ADI (FULL MARKS), rage KABIR, sports ISHAAN, tech NEEL, tycoon GOLU, pen PK, duster DEV.
PRD open Qs decided: Pen counts ALL writing instruments; free-play is local-only; rivals listed in story/fights.gd.

## Screens & router
Every screen = a script extending Node2D (or Node) with `var params := {}`; open with `Game.goto(path, params)`.
Screens implement `can_pause() -> bool` to allow the Esc pause overlay.
Story screens finish with `Game.step_done()` (advances campaign). Non-story callers pass `params.on_done: Callable`.

Campaign = `scripts/story/campaign.gd` `const STEPS = [...]`, step types:
`{"type":"cutscene","id":..}` `{"type":"fight","fight":id}` `{"type":"corridor","room":id,...}` `{"type":"canteen"}`
`{"type":"select"}` (duo select → sets state.party) `{"type":"map"}` `{"type":"scene","path":..}`
`{"type":"flag","flag":..}` `{"type":"unlock","rooms":[..],"chars":[..]}`; any step may carry `"act": N`.

Paths (constants in game.gd): TITLE `scripts/ui/title.gd`, SELECT `scripts/ui/duo_select.gd`, CUTSCENE `scripts/story/cutscene_player.gd`,
CORRIDOR `scripts/world/corridor.gd`, CANTEEN `scripts/world/canteen.gd`, MAP `scripts/world/map_screen.gd`,
DETENTION `scripts/world/detention.gd` (params.retry = the failed arena params; re-`goto(ARENA, retry)`), FIGHTS `scripts/story/fights.gd`.

Cutscene player params: `{"id": String, "on_done": Callable?}` (no on_done → `Game.step_done()`).
Chemistry scenes: `scripts/story/chemistry.gd` → `static func available() -> Array` of `{"id","a","b","rank","title"}`;
the canteen lists them and plays `Game.goto(CUTSCENE, {"id": id, "on_done": back_to_canteen})`.

## Arena (scripts/fight/arena.gd)
Config (`fights.gd` FIGHTS[id] or `params.config`):
```
{"stage": "classroom", "team0": [specs] (default state.party), "team1": [specs], "max_active1": 1 (mobs: 2-3),
 "ai_level": 0.5, "time": 99, "gaze": false, "hazards": ["hazard_id"], "spectators": [{"name","color","mood","say"}],
 "intro": "text", "win_text", "lose_text", "duo_unlocked": false, "cpu0": false, "music": "id"}
```
Fighter spec = `"kit_id"` or `{"kit":"rage","display_name":"BUNTY","color":"#ff3355","max_hp":900, <any fighter var>}`.
Kit lookup order: `scripts/fight/chars/`, `mobs/`, `bosses/`. Team0 max_hp reduced by `state.max_hp_penalty`.

API: `FLOOR_Y 320, WALL_L 12, WALL_R 628, W 640, H 360, t, cfg, data{}, teams[i].{members,active,meter,assist_cd,combo,gaze_locked}`,
`field()`, `enemies_of(f)`, `allies_of(f)`, `nearest_enemy(f)`, `partner_of(f)`, `team_meter(i)`, `add_meter(i,n)`, `spend_meter(i,n)->bool`,
`apply_hit(att, def, mv, at_pos, src)` (THE damage path; att may be null), `add_projectile(p)`, `add_hazard(node)`,
`taunt(f)`, `callout(text, col, secs)`, `super_flash(f, text)`, `shake_screen(a)`, `screen_flash(a, col)`, `hitstop_frames(n)`,
`spark(pos,tier,col)`, `dust(pos,n)`, `stamp(text,pos,col,life,size)`, `add_fx({"life","pos","draw":Callable(canvas, fx, k)})`
(builtin fx types: spark dust ring text stamp crack), `red_edge` (secs of PT-whistle red border), `darken`, `gaze{on,team,t}`,
`spectators`, `finish(won)`, signals `hit_landed(att,def,dmg,mv)`, `fighter_ko(f)`, `finished(won)`.
`add_fighter(team, spec, pos, minion=true)` spawns extras mid-fight (team wins/loses on non-minions only).
Fighter `locked_buttons` (e.g. ["special"]) revokes powers. Every team-0 hit increments `Game.state.move_stats[move name]` (Ashwatthama P1 reads it).
Fight configs are looked up by id in `scripts/story/fights.gd`, `scripts/fight/bosses/boss_fights.gd`, `scripts/world/mob_fights.gd` (each `const FIGHTS = {}`).
Hazards: Node2D with `func update(arena, d)`, draw themselves via `_draw` + `queue_redraw()` in `_process`. Bosses add them in `setup_arena`.

Rules implemented in core: 2v2 tag (U; incoming enters with tag_in_move), assist (I, 8s cd; I+down = alt assist dir "d"),
duo super (hold I + O, 200 meter, chem>=2), single super (O, 100 meter default; `mv.meter_cost`), tag-out escape in hitstun (100 meter),
push-block (J while blocking, 25 meter), block = hold back, combo scaling -10%/hit past 5, cap 9 (then combo breaker),
air chain 3 + 1 air special/jump, chain cancels light<heavy<special<super after a hit (light→light x3),
hitstop 3/4/6/9f by tier, shake, sparks, KO freeze + "ABSENT" stamp, gaze (cfg.gaze) locks tag 5s, assist breaks gaze,
time-out by HP%. Win clears shame penalty. Lose in story → DETENTION.

## Fighter (scripts/fight/fighter.gd) — subclass contract
`_init()`: set `id, display_name, color, max_hp, walk_speed, jump_vel, body (hurtbox), size (art scale), art (Art.kid opts), ai_range, is_boss, is_mob, wall_bound`.
Hooks: `choose_move(btn, dir, air)` (btn light/heavy/special/taunt; dir n/f/b/d/u), `super_move()`, `assist(dir)`, `tag_in_move()`,
`duo_super_move(partner)`, `can_afford(mv)` (spend char resources), `setup_arena(arena)`, `char_process(d)`,
`on_hit_landed(def,dmg,mv)`, `on_hit_taken(att,dmg,mv)` (clean hits only), `on_blocked`, `on_block`, `on_before_hit(att,mv)->bool`,
`on_insulted(by)`, `on_ko()`, `draw_body()`, `draw_extra()`, `hud_text()`, `ai_think(ai, arena)`, `get_damage_mult(target)`, `get_defense_mult()`.
Helpers: `mk(name, startup, active, recovery, dmg, hitbox_rect, kb, hitstun, tier, extra)`, `shoot({...projectile vars, "offset", "vel" forward-relative})`,
`add_buff(name, secs, {"dmg","def","speed","regen"})`, `has_buff`, `clear_buffs`, `freeze(secs)`, `heal(n)`, `enemy()`, `partner()`, `taunt_move()`.
State: `hp, max_hp, state, facing, vel, on_ground, move, move_t, team, arena, buffs, inp{held,pressed}, buffer, invuln, armor, frozen`.
`take_hit` (override for bosses), `die()`, `knockdown()`, `start_move(mv)`, `leave()`, `enter_tag(x, attack)`, `enter_assist(caller, dir)`.
Bosses: `is_boss = true` → no hitstun from normal hits unless `mv.stagger_boss`; HP bar widened.

Move dict (all optional except timing): `name, startup, active, recovery (s), dmg (max_hp≈1000 scale), hitbox Rect2 (x forward, y up negative),
kb Vector2 (x along facing; y<0 launches), hitstun, blockstun, tier 0-3, multi (hits per target), multi_gap, knockdown, wallsplat,
unblockable, lunge Vector2, invuln (s), armor (hits), meter_cost (supers), callout, pose ("high"/"mid"/"low" arm), sfx, spark_color,
stagger_boss, on_start(), on_active_start(), on_active(d), on_update(d), on_end(), on_hit(target, dmg)`.

## Art
`scripts/art/art.gd` (`const Art = preload(...)`): palette consts, `box`, `text(c,pos,s,size,col,align,outline)`, `paragraph`,
`kid(c, feet_pos, accent, facing, pose, t, scale, opts) -> anchors {fist, head, torso, hand}`, `spark`, `stamp`.
Kid opts: shirt pants skin hair wide arm fist glasses blazer hair_style(flat|spiky|side|bald) badge.
Look: warm Indian school palette, bold dark outline, flat fills, big heads. Character accents: Rage orange, Sports yellow,
Tech cyan, Tycoon pink, Pen violet, Duster grey-gold, hero white-grey + ALWAYS-animated gold knuckles.

## Audio
`Sfx.play(name, vol_db, pitch)`; `Sfx.register(name, recipe)`; `Sfx.music(stream)`; `Sfx.make_stream(recipe, loop)`.
Built-ins: hit1-3 block whoosh jump land tag super ko stamp bell select confirm coin blast talk.

## Final engine pass additions
- Fighter vars: `unit_fixed` (stop apply_unit snapping), `rig_tint`/`rig_alpha` (rig.draw opts), `word_set` ("myth|fire|chalk|food|slap", move `word`/`word_set` override), `wide_arena` (camera cap 1.12).
  Hooks: `get_intro_line()` / `get_win_line()` (arena balloons; a kit `func intro_line()` or `var intro_line` wins; mobs that `say()` themselves are skipped).
- Arena cfg: `cam_max_zoom` (1.45), `finish_text` (scripted finish banner, e.g. Ashwatthama "PASSED - BARELY"), `music` (default: boss / ashwatthama / battle2 for rival_* / battle).
  Hazards with `needs_full_view = true` cap the zoom. `arena.finish(won, text := "")`, `arena.bark(f)`, `arena.announce(id, cooldown)`.
- Settings: `Game.state.settings {music, sfx, voice, difficulty (0.75/1.0/1.25), difficulty_label}`; `Game.set_difficulty(label)`. Easy = +15% player dmg, -15% taken.
- Dev flags: `--hitboxes` (global overlay: hurtbox green, hitbox red, name + startup/active/recovery), `--showvs` (keep VS splash + result screen in --ai/--quit runs; they auto-advance).
