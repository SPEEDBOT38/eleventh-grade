# BALANCE (final engine pass)

Harness: `matrix.py`-style runs of `--vs=a,b:c,d --ai --ai0=0.5 --ai1=0.5 --ailog --speed=8` (mirror 0.5 vs 0.5). Three partitions of the 8 playables into duos
(hero+rage/sports+tech/tycoon+pen/duster+circuit, hero+sports/rage+tech/tycoon+duster/pen+circuit, hero+tech/rage+sports/tycoon+circuit/pen+duster),
full round-robin per partition, 3 fights per pairing (sides alternated) = 54 fights per run. `--hp=circuit:1200,...` is a dev override for what-if runs.
Combo numbers: `--scene=res://tools/combo_calc.gd` (full auto-combo route with the combo scaling table).

## Global numbers (unchanged, all in range)
DMG_MULT 1.0, scaling table, hitstop, chip 10%, meter gain untouched. Fight length mean 49.7 s (baseline) / 54.4 s (with hp what-if); median 48-52 s;
spread 23-96 s (short ones are one duo snowballing). Team-0 side wins 44% (no side bias to speak of).
Auto-combo % of max HP: hero 26.0, rage 25.6, sports 24.8, tech 26.4, tycoon 20.7, pen 24.1, duster 23.9, circuit 15.7 (target 22-28).

## Roster pass (applied; matrix re-run 4x, 72 real fights each, 0.5 vs 0.5, --speed=8)
Changes: circuit max_hp 1600 -> 1000, watching passive -15%/-25% trimmed to -10%/-20%; tech max_hp 880 -> 1050, walk 115 -> 125, melee +8%, projectiles/zoning +10%;
rage max_hp 1000 -> 1050, every fight starts with >= 4 insults, passive trickle (to 3 charges) now base kit every 4 s (lv8 perk 2.5 s), being taunted +2, own ROAST ME +1;
tycoon light/launcher/air-heavy route numbers +10%; hero lights -8% and OVERHAND 95 -> 90 (was 63-66%).
Iterations (win rate per character): baseline circuit 89 hero 63 tycoon/pen/duster 52 sports 41 rage 26 tech 26 ->
it1 pen/duster 66 circuit 59 hero/tycoon 51 sports 44 rage 37 tech 22 -> it2 (tech buff) circuit 69 hero 58 sports 58 duster 47 rage/tech/tycoon/pen 41 ->
it3 (circuit 1000hp) hero 66 tycoon 55 circuit 52 sports/duster 50 rage/tech/pen 41 -> **it4 final**:
| hero | rage | sports | circuit | pen | duster | tycoon | tech |
|---|---|---|---|---|---|---|---|
| 55% | 55% | 52% | 52% | 50% | 47% | 44% | 41% |
Fight length mean 46.7 s (min 31, max 80). Auto-combo % of own max HP: hero 24.9, rage 24.4, sports 24.8, tech 24.0, tycoon 22.9, pen 24.1, duster 23.9, circuit 24.0
(dmg 236-286 = 21-27% of a 1000 bar). max_hp: 950-1250 (tycoon 1250). Noise is about +-12 points per character at this sample size.

## Rival duos vs playable duos (hero+sports, tycoon+duster, rage+circuit; 0.5 vs 0.5, 24+ fights each; rival win rate)
rival_dmg: bunty/chintu 1.9 (was 1.5), topper/monitor 1.2, twins 2.15 + twin HP 840 -> 950. Final: bunty 37%, topper 41%, twins 45% (avg 31-43 s). Story configs override rival_dmg where a softer fight is wanted (act1_bunty 1.0, act1_prefects 0.9, ptm_topper 1.5).

## Story ramp (CPU player --ai0=0.6, config enemy level; 6-8 runs; win / team HP left in wins)
act1_bunty 6/6, ~75% left | act1_prefects 6/6, ~75% (ai 0.38, rival_dmg 0.9) | pen_duel 6/8 = 75% (ai 0.68) | act3_staff 5/6 (teachers mob_hp 2.2, mob_dmg 3.6) |
ptm_bunty 5/6 (ai 0.62) | ptm_topper 6/8 = 75% (ai 0.55, rival_dmg 1.5) | ptm_twins 5/8 = 63% (ai 0.6) | ptm_seniors 7/8 (mob_hp 3.2/3.6, mob_dmg 5.0; with the PT whistle added 2026-12-18: ai 0.78 lost 3/8, ai 0.68 wins 4/6 first try). Tutorial 3/3.
Act 4 is a little easier than the ~65% target for seniors/bunty; act 3 staff 83%.

## Bosses (--ai0=0.6; stat overrides live in boss_fights.gd specs: max_hp, dmg_bonus)
senior_batch 5/6, 49-74 s (hp 2100 each, dmg 0.8) | attendance_1 4/6, 62-69 s (hp 4800, dmg 0.65) | attendance_2 5/6, 79-143 s (hp 9000, dmg 1.5) |
attendance_3 7/10, 46-119 s (hp 8200, dmg 0.5; march minions only from phase 2, slower whistle/atk cadence) | principal 4/8, 93-110 s (hp 11500) |
board_results 5/6, 43-91 s (hp 7200, dmg 0.75) | ashwatthama 4/8, 126-193 s (hp 14500, dmg 0.6; ending reachable).
Largest non-super hit: 140 (Ashwatthama bow bash, 14%); supers: 280-320 (<= 32%). No hit > 18% outside supers.

## Mob encounters (--ai0=0.6, 3 runs each; mob kit multipliers raised: junior 3.0/2.3, prefect 1.3/1.0, senior 2.0/2.2, bully 1.5/1.5, march 2.7/2.8, paper_plane 0.6/1.0, teachers 1.7-1.9/1.4-1.8 (hp/dmg))
Most fights 12-40 s with 20-40% team HP lost, ~85% win. Duels: bunty/topper/monitor given 1900/1500/1700 HP (15-25 s). mob_chem/mob_exam time limit 60 -> 75 s.
Known leftovers: mob_chem still occasionally runs to the limit (paper_plane kiting), mob_library (2 prefects) wins only ~1/3, mob_banyan/mob_class a touch easy (<15 s).
Raw per-fight numbers vary a lot with 2-3 runs; treat +-1 fight as noise.

## Mobs
ai.gd `_mob()`: blocks less (6%+20%*lvl), attack cadence 14-36 frames * (1.3..0.85), `MOB_PILE_ON = 0.5` (second mob may attack while another holds the token),
token 0.5 s, occasional dash-in. Result with the player AI (0.5): mob_6a_1 / mob_gate / mob_class team HP pool lost 19% / 11% / 7%
(= roughly 38% / 22% / 14% of the point fighter) and fights last 8-15 s. Suggested configs (scripts/world/mob_fights.gd): add `"ai_level": 0.6` to every 3-4 mob fight,
and raise junior/prefect HP ~25% (fights end too quickly for the mobs to matter).

## Difficulty
Options -> DIFFICULTY easy / normal / hard = enemy AI level x0.75 / 1.0 / 1.25 (stored numeric `settings.difficulty` + `difficulty_label`).
Easy also +15% player damage, -15% damage taken (`Game.diff_dmg_mult`).

## Story configs
ai_level ramp: act1 0.3-0.42, pen duel 0.5, staff 0.58, PTM 0.62-0.74, bosses 0.45 (senior batch tutorial boss), 0.5/0.65/0.7 attendance, 0.75 principal / board results, 0.8 Ashwatthama.
