# Enemy AI: audit, design and status

## Audit (before this change)

| System | State |
|---|---|
| Rival lord economy / base (`RivalBase`) | Functional: peasants, build order, palisades, gates, towers, siege workshop, garrison, sallies, rebuild. |
| Rival attacks (`RivalLord`) | Scripted: timer + a single `strength` number; every soldier identical; marched straight at the keep; fixed 34 % retreat; 3 numeric difficulty levels. |
| Raid waves (`RaidSystem`) | Scripted: direction `(wave*3+count)%8`, identical raiders, no retreat, no reaction to defences. |
| Combat (`MilitarySystem`) | Functional but flat: no roles, no counters. |
| Not present | Diplomacy, naval AI, extra game modes, morale, dynamic events with choices. |

## What is implemented

* `UnitRoles` – nine fighting roles (militia, spearman, swordsman, archer, crossbow, shield, heavy infantry, light/heavy cavalry) with health/damage/range/speed/cost, unlock rules and counter tables (spears vs cavalry, cavalry vs archers, shields vs arrows …). Damage in `MilitarySystem` uses them.
* `AiProfile` – six skill levels (Very Easy … Nightmare) that change *intelligence* (recon accuracy, counter-picking, number of groups/flanks, retreat threshold, regroup, reaction time, economy) and eight personalities (aggressive, defensive, economic, balanced, expansionist, tactical, opportunist, siege master). Chosen at the menu or derived from the map seed per lord.
* `DefenceMap` – eight-sector reading of the player's towers, walls, gates, soldiers/archers and economic buildings.
* `AttackPlanner` – decides *when* (waits for enough strength for what it saw), *where* (weakest side, blurred by skill, remembered "heat" from earlier bloody defeats that decays) and *what* (troop mix biased to counter your army, cavalry on flanks); splits into 1–3 groups from different directions.
* `AttackCommander` – runs the groups: staging points, synchronised release, retreat when losses pass the level's threshold, regroup at the edge and re-attack from a new side, survivors return to the barracks.
* `RaidSystem` – waves are planned a day ahead (a scout rider appears), come from chosen sides with role mixes and rams/catapults on later waves, fall back/regroup on higher levels; fleeing waves still pay the bounty.
* Save/load: skill level, personality, planner memory, commander groups, unit roles and planned waves are saved; old saves load with levels derived from the legacy difficulty.

## Not done (honest list)

Diplomacy; naval AI and the Naval personality; Survival/Conquest/King of the Hill/etc. game modes; battle animations, morale and formations; world events with player decisions; visible age progression; audio additions; graphics quality presets; temporary raider camps. Cavalry has no horse model (bigger/faster/tinted units only). Role tint/scale in 3D was only checked by running the game headlessly under a software renderer without errors – not judged visually.

## Verification

Automated (`tests/unit/test_ai.gd`): counters, profiles, defence map, planner choices, commander retreat/regroup, wave planning, rival launch, save/load incl. old saves, 200-raider tick time (~2 ms headless – not a rendering measurement). Live: a 2-lord Nightmare-level skirmish launched attacks (1–3 groups) and ran 700 frames under xvfb with no script errors. Not verified: how fights *look* or *feel*, balance against real players.
