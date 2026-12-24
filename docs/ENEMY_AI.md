# Enemy AI: audit, design and status

## Audit (before this change)

| System | State |
|---|---|
| Rival lord economy / base (`RivalBase`) | Functional: peasants, build order, palisades, gates, towers, siege workshop, garrison, sallies, rebuild. |
| Rival attacks (`RivalLord`) | Scripted: timer + a single `strength` number; every soldier identical; marched straight at the keep; fixed 34 % retreat; 3 numeric difficulty levels. |
| Raid waves (`RaidSystem`) | Scripted: direction `(wave*3+count)%8`, identical raiders, no retreat, no reaction to defences. |
| Combat (`MilitarySystem`) | Functional but flat: no roles, no counters. |
| Not present (at audit time) | Diplomacy, naval AI, extra game modes, morale, dynamic events with choices — all added in the later passes below. |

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

## Diplomacy, decisions, morale, formations, camps, ages, audio (third pass)

* `DiplomacySystem` – each rival lord has a treaty state (war, 30-day ceasefire, 90-day peace, alliance), an attitude, and war weariness. You can gift gold, propose the next treaty (the button shows the lord's mood), demand tribute from a much weaker lord, declare war, or pay to incite one lord against another. Personalities decide temperament; a lord's army recalls and stops attacking while a treaty holds; allies send gold and share maps; lords also feud and make peace among themselves, and a treacherous opportunist may break a treaty when you look weak. Lords make their own offers/demands, shown in a choice dialog. Window: **N** (or the session menu).
* `DecisionEvents` + `ChoiceDialog` – refugees, merchant, bandits, fever rumour, feast, veteran, expedition; at most one every ~9 days, an unanswered one lapses to its default after 4 days. Off in headless runs.
* Morale (`Raider.morale/resolve`) – deaths nearby shake comrades (heavier troops less), being outnumbered by soldiers erodes nerve, a lost group leader hurts the whole group; below the threshold a unit routs for ~9 s (dust cloud, "cry"), does not attack, deserts if it reaches the map edge, otherwise rallies. Higher AI levels have better-disciplined armies. Your own soldiers have morale too: outnumbered by raiders, badly hurt, or seeing comrades fall (less so within ~320 px of the keep) they lose nerve; at the threshold they drop what they are doing and run to the keep for 8 s ("Your soldiers are breaking and fleeing!"), then rally at about half nerve. Soldiers on a garrison post never break; nerve returns when no enemy is near; saved with the game.
* `ArmyFormation` – staging positions by role: shields/heavy/swords in front, archers behind, cavalry on the wings; line, wedge (aggressive/opportunist/expansionist) or box (defensive/siege master).
* Raider camps – from day 22 a strong lord may pitch a temporary camp (tents, fence, pennant) near your keep: it trickles reinforcements, attacks start from it, it is revealed on your map, it lasts ~10 days and can be destroyed.
* Ages – entering a new age plays a fanfare, bursts of sparks over the keep and changes the ambient tint (five tints, kept through day/night).
* Audio – new synthesised fanfare, gong (treaties), cannon (naval gunfire), chime (decisions), plus the existing "cry" for routs.

## Not done (honest list)

No new animation work: no death or special-attack animations beyond the existing corpses, hit effects, rout dust and a short hit recoil (recoil only unit-tested, not watched in a live fight),. Camp sites are chosen near the planner's weakest sector without checking whether the place is attractive on the map. Spanish covers the diplomacy window, decision events, treaty/offer messages, naval and rival-lord notifications and morale alerts (inline `Tx.t("English text")` keys `t:<English text>` in `localization/strings.*.json`); the older notifications and failure reasons (economy, construction, ships, raids, family, training, save/load, seasons and so on) now use the same mechanism. Advisor lines and the standard objectives were already in the catalog; the game-mode goals, age requirements, milestones and the objectives tooltip are now translated too. The building info panel (descriptions for all 52 buildings, "Construir", "Coste", housing/worker lines) and the HUD summary strings that were missing from the catalog are translated. The HUD kingdom/granary/command texts, save/load and settings dialogs and key-binding names are translated too. Still English: any text not reached by the scan that found them (not exhaustively audited), and any message built from non-literal strings. Enemy cavalry rides a low-poly horse (checked in an isolated render and in one live-game screenshot, with the recoil only unit-tested). Role tint/scale, the camp model and the age tint were only checked in screenshots, not judged for balance or art quality.

## Verification

Automated (`tests/unit/test_ai.gd`): counters, profiles, defence map, planner choices, commander retreat/regroup, wave planning, rival launch, save/load incl. old saves, 200-raider tick time (~2 ms headless – not a rendering measurement). Live: a 2-lord Nightmare-level skirmish launched attacks (1–3 groups) and ran 700 frames under xvfb with no script errors. Not verified: how fights *look* or *feel*, balance against real players.

Second-pass verification: `tests/unit/test_modes.gd` (fleet launch/sail/bombard/land/retreat/save, lord pays for fleets, every mode's start and win rule, hill marking and holding, mode save/load incl. old saves). Live (xvfb screenshots): hill banner and objectives panel visible; an enemy fleet sailed to a lake harbour, a ship and landed marine were seen on screen. Not checked: Naval Conquest balance, KOTH feel over a full game, whether fleets look right at other angles; enemy ships reuse the existing viking boat model (scaled), with no cannon/sinking animation.

Third-pass verification: `tests/unit/test_diplomacy.gd`, `test_decisions.gd`, `test_battle.gd` (treaties and their effects, lord initiative, dialogs and key N, every decision's outcomes/lapse/save, formations, morale/rout/rally/desertion/save, leaders, camps incl. attacks from the camp and save, age celebration state, new sounds exist). Full suite 3520 checks. Spanish: `tests/test_catalogs.py` scans every `Tx.t` literal for a key in both catalogs; `test_battle.gd` checks live translation of dialogs/messages. A live screenshot in Spanish showed the diplomacy window and a decision dialog. Live (xvfb screenshots): diplomacy window, merchant decision dialog, a pitched camp, the age-up sparkles. Not verified: whether the sounds are pleasant (audio ran on a dummy driver), balance of treaties/camps/morale over a full playthrough.
