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

## Naval AI and game modes (second pass)

* `NavalAi` – rival lords that have built a shipyard (paid from their own wood and stone) send fleets of raider sloops, galleys and transports, paid for in strength points. A fleet picks the least guarded dock (towers, your war galleys, remembered losses), sails to a firing position, bombards your ships and coastal buildings, lands marines from transports, and retreats when it is losing; coastal towers and your galleys shoot back. A new `naval` personality sends bigger fleets more often.
* `ModeSystem` – Custom Skirmish, Survival (60 days), Conquest (two lords), King of the Hill (hold a marked hill with 3+ soldiers for 15 days against warbands that gather there), Fortress Defense (rich start, early waves, repel 12), Economic Victory (50 villagers, 400 gold, a market), Naval Conquest (sink 10 ships) and Free Building (sandbox, no defeat). All selectable in the skirmish menu; goals show in the objectives panel; saved and loaded.

## Not done (honest list)

Diplomacy; battle animations, morale and formations; world events with player decisions; visible age progression; audio additions; graphics quality presets; temporary raider camps. Cavalry has no horse model (bigger/faster/tinted units only). Role tint/scale in 3D was only checked by running the game headlessly under a software renderer without errors – not judged visually.

## Verification

Automated (`tests/unit/test_ai.gd`): counters, profiles, defence map, planner choices, commander retreat/regroup, wave planning, rival launch, save/load incl. old saves, 200-raider tick time (~2 ms headless – not a rendering measurement). Live: a 2-lord Nightmare-level skirmish launched attacks (1–3 groups) and ran 700 frames under xvfb with no script errors. Not verified: how fights *look* or *feel*, balance against real players.

Second-pass verification: `tests/unit/test_modes.gd` (fleet launch/sail/bombard/land/retreat/save, lord pays for fleets, every mode's start and win rule, hill marking and holding, mode save/load incl. old saves). Live (xvfb screenshots): hill banner and objectives panel visible; an enemy fleet sailed to a lake harbour, a ship and landed marine were seen on screen. Not checked: Naval Conquest balance, KOTH feel over a full game, whether fleets look right at other angles; enemy ships reuse the existing viking boat model (scaled), with no cannon/sinking animation.
