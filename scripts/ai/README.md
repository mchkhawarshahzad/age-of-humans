# ai

`RivalLord` is the computer opponent used by the "Rival lord (vs AI)" skirmish
and the fourth campaign scenario.

- The rival owns one fortress: an enemy of kind `fort` in `MilitarySystem`
  (stationary, 1500 health, shoots villagers within 260 px, repairs 3% a day
  unless player soldiers are within 400 px).
- Its economy is abstract: `strength` grows every day by a difficulty rate. When
  `days_until_attack` reaches zero the strength is turned into an army (at most
  20 fighters, more archers in every third attack) that spawns at the fortress
  and marches on the player's keep through the normal raider logic.
- Raid waves are switched off while a rival exists. Victory is declared when the
  fortress dies (`EndingSystem.declare_victory`); the standard population/waves
  victory is suppressed via `EndingSystem.rival_mode`.
- State is saved under `events.rival` in the session save.

Keys: **O** sends every soldier against the fortress, **I** recalls them, **V**
shows the countdown, army size, fortress health and compass direction.

## Several rival lords (`RivalCouncil`)

`RivalCouncil` owns up to three `RivalLord`s (Skirmish menu: "Rival lords"
1-3). Each lord takes a different map corner (farthest from your keep first)
and has its own name, personality, economy and troop tier:

| Lord | Personality | Attacks | Army | Scouts | Repairs |
|---|---|---|---|---|---|
| Lord Aldric | warlord | -15% interval | +15% | normal | normal |
| Lady Maren | raider | -10% interval | -20% | twice as often | normal |
| Lord Corvin | turtle | +30% interval | +50% | half as often | double |

Every 25 days a lord's new troops gain +20% health (max 3 tiers). With two or
more lords alive, every 35 days they launch a joint offensive. You win only
when every stronghold has fallen (`O` sends your soldiers to the nearest one).
Saves keep all lords (`events.rivals`); older single-rival saves still load.
`session.rival_lord` remains the first lord.

## The lord's working economy (`RivalBase`)

Each lord runs a real base instead of an abstract income, in the manner of
Stronghold and Age of Empires skirmish AIs:

- A stockpile of wood, stone and food and a peasant population limited by
  housing (4 plus 4 per house). Peasants eat half a ration a day; a new peasant
  costs 10 food while there is room.
- A build order: houses as the population nears its limit, then woodcutter,
  farm, quarry, a second woodcutter, **barracks**, a second farm, a **tower**,
  and more as the lord grows. Farms are added whenever food income falls behind
  the mouths. Personalities cap how many barracks (3/2/2) and towers (2/1/5) a
  lord builds (warlord/raider/turtle).
- Buildings cost the same wood and stone as yours, take 2-4 days to build
  (they start as a small half-built site with 10% health) and are placed in a
  spiral around the fortress on free walkable ground; towers on the outer ring.
- Peasants fill the production buildings (2 seats each): woodcutters 4 wood,
  farms 4 food, quarries 3 stone per peasant a day; idle peasants forage a
  little wood.
- Every finished barracks trains soldiers (difficulty-scaled rate) for 8 wood
  and 6 food each; those soldiers raise the lord's `strength`, which becomes the
  next attack. A small levy from the fortress guards always adds 0.25 a day.
- Every building is a real enemy of kind `r_<type>` in `MilitarySystem` (not
  counted as a raider): your soldiers can target and destroy it. Finished rival
  towers shoot villagers within 230 px. Destroying a barracks stops that
  training, destroying farms starves the lord, and a lord rebuilds what you burn.
- When the fortress falls its whole base collapses.
- The base is saved with the lord (`base` key). **V** also prints each lord's
  economy line.

### Walls and gates

Once a lord has a woodcutter, a farm and a barracks (from day 8) it builds a
palisade: a square ring 10 cells (320 px) around the fortress made of 64 px wall
pieces, one **gate** on the side facing your keep and a **tower** in each
corner (44 pieces). Pieces go up nearest your keep first, two per crew per day,
keep a stone reserve for the rest of the economy, and are rebuilt when broken
(never while your soldiers stand within 260 px). Walls cost 5 wood + 2 stone, the
gate 40 wood + 12 stone. Corner towers shoot like the other rival towers.

Pieces are enemies of kind `r_wall`/`r_wallv`/`r_gate`/`r_gatev` and block
navigation: your soldiers cannot walk through them. When ordered at the fortress
or a building behind the wall, a soldier that stands at the wall breaks through
it (the wall becomes the target) and resumes the original order when it falls.
Destroying a piece frees its cells at once; when the fortress falls the whole
ring is removed. Buildings are placed inside the ring first, then outside where
water or cliffs leave no room. Walls are saved with the lord.

### Towers and siege weapons

- **Towers:** corner towers, two gatehouse towers beside the gate (46 wall
  pieces in all) and ordinary towers inside the base. They shoot villagers and
  soldiers within 230 px, and their range and damage grow 15% per troop tier
  (`Raider.power`).
- **Siege workshop:** from day 22, once two barracks stand, a lord builds one
  (60 wood, 25 stone, 5 days). A finished workshop makes a weapon every 7 days
  (up to 4 waiting): rams (40 wood, 5 stone) and catapults (50 wood, 25 stone)
  alternately.
- **In attacks:** each attack takes up to `1 + tier` waiting siege weapons with
  the army (`The rival ... siege weapons roll out`). A **ram** (240 health, slow,
  melee) has to touch its target and does 45 damage to a building every 2.5 s;
  towers and arrows only do half damage to it, soldiers full damage. A
  **catapult** (100 health) stops 270 px away and lobs 32 damage every 4 s. Both
  go for the nearest building, battering anything in their way. Kill them with
  soldiers before they reach your walls. They are saved with the game, and the
  workshop's output is saved with the lord.

### Defenders and wall archers

Once a lord has a barracks it also drills a **garrison** (one recruit per
barracks per day, paid in wood, food and a little stone):

- **Defenders** (90 health, melee 7 damage, up to 8) stand in two rows behind the
  gate (or in a ring round the fortress while there is no gate). They charge
  anything that comes within 150 px but never chase more than 230 px from their
  post, and walk back when the intruder is gone.
- **Wall archers** (45 health, up to 14) stand on top of the towers (two each) and
  on every fourth wall piece, and shoot villagers and soldiers within 200 px.
  In 3D they are drawn on the wall walk (`Raider.perch`). If their wall piece is
  destroyed they fall to the ground, hurt (30% health), and fight from there.
- Caps grow with the number of barracks. Troops get the lord's tier bonus. Dead
  members are replaced from the barracks (the post is refilled the next day).
- Garrison units are real enemies (`defender`, `wall_archer`) saved with the game
  but not counted as raiders, so they never ring the bell. The garrison is
  disbanded when the fortress falls.

### Blocking and sallies

`RivalLord.on_tick` runs the lord's defence once a second (`RivalBase.update_posture`):

- **Blocking:** when any of your soldiers is within 480 px of the fortress, the
  defenders leave their posts and form a two-row line behind the *choke point*
  nearest the attackers: a breach in the wall if there is one, otherwise the
  gate. When the threat is gone they walk back to their posts.
- **Sally:** if the defenders are strong enough (their number x personality
  threshold >= your soldiers near the walls: warlord 0.5, raider 0.4, turtle
  1.3 - the turtle only sallies against small forces) the gate swings open (its
  cells become walkable, drawn with open leaves), the defenders and up to
  `2 + tier` extra men armed at 8 wood / 6 food / 2 stone each rush out for 40 s
  with a wider reach (320 px aggro, 460 px leash), and a war horn sounds. Then
  the gate closes again and the lord waits 75 s before the next sally. Your
  soldiers can storm through the open gate while it lasts.

### Visible peasants

The lord's workers are on the map. Up to 14 `peasant` units (30 health, saved
with the game, never counted as raiders) walk from the fortress to their jobs:
builders to buildings and wall pieces under construction, workers to woodcutters,
quarries and farms (two per building), the rest loiter by the fort. Gatherers
work for 6 s, then carry the load to the fortress and back (a sack or logs
appears in 3D, a bundle in 2D). Killing a peasant costs the lord a worker (and a
bit of income): raid the farms. Attacks now leave just outside the gate.

### Terrain and rivers

Raiders, siege weapons, defenders and peasants no longer walk through water,
mountains or trees: they move in a straight line until the next step would enter
blocked terrain, then follow an A* path around it (through fords). Buildings are
still handled by the siege logic (raiders attack what is in their way). Fords are
short walkable gaps in every river (4 cells in 38) so the land is never cut in two.

Peasants are cowards: any soldier of yours within 170 px makes them drop their
work and run (1.7x speed) for the fortress, or straight away from the soldier if
it stands between them and the fort. They stay scared for 5 s after the soldier
is out of sight, then go back to their job.

Peasants also **repair**: after the builders, damaged finished buildings and wall
pieces (below 98% health, worst first, up to six at once) get a repairing
peasant who walks there and restores 8 health a second (hammering in 3D). It
costs 2 wood per repairing peasant per day, needs at least 20 wood in stock and
is not done while your soldiers are within 260 px. Killing the menders (or
keeping soldiers at the walls) keeps the damage.

### Rebuilding

A destroyed building no longer pops back by itself. It leaves a **ruin** (saved
with the lord; it still counts towards the lord's build order, so it does not
build a copy elsewhere), and a broken wall piece, gate or tower becomes a breach.
Peasants take these as `rebuild` jobs (after builders and menders, up to six at
once, only with the materials in stock and no soldiers within 260 px). A peasant
who stands at the site for 8 seconds (several peasants add up) raises it again
as a new construction site, paying the full cost; other peasants then build it.
Without peasants, nothing is rebuilt: kill the workers and the ruins stay ruins.

## Peasants build and the settlement expands

- New sites are laid out at once (a foundation), but peasants raise them: each
  builder standing at a site adds work, and every `BUILD_STEP_SECONDS` of work is one
  construction step (up to `BUILDERS_PER_SITE` builders per site, one per wall piece).
  A site nobody tends still advances one step after `UNATTENDED_DAYS` days, so a
  lord that lost its peasants slowly recovers. Restoring ruins takes priority over new sites.
- `_check_expansion()` runs daily: when the settlement is nearly full (within 4 of
  `max_structures()`), has enough workers and spare wood and stone, it pays
  `EXPAND_COST` and `expansion` rises (max `MAX_EXPANSIONS`). Each level adds
  `EXPAND_STRUCTURES` building slots, `EXPAND_HOUSES` house slots and two visible
  peasants. `expanded` is emitted and the lord posts a notification. Saved in the game.

## Farms and woodcutters outside the walls

- Farms and woodcutters beyond the first of each are placed on the square ring
  `OUTSIDE_NEAR`..`OUTSIDE_FAR` px from the keep, i.e. outside the palisade. Nothing
  else leaves the walls; the first of each stays inside. The way in from the gate is
  kept free of new buildings.
- Peasants bound for the other side of the palisade go through the standing gate:
  `RivalBase._tell_gate` hands each peasant the two sides of the gate, and
  `MilitarySystem._cross_palisade` walks them to the near side and across. With the
  gate destroyed the cells are free and they simply walk. Terrain (rivers) can still
  cut a site off; those peasants wait instead of wading.

## Raiders burn outlying farms and woodcutters

Raiders (not wolves) with no villager in reach look for the player's finished farms
and woodcutters more than `OUTLYING_FROM_KEEP` px from the keep, within
`OUTLYING_AGGRO` px of themselves, walk up and hit them with siege-strength blows
until they fall. Buildings near the keep are left to the normal march on the keep.
The candidate list is rebuilt once per simulated second (`outlying_buildings`).

Destroyed outside farms and woodcutters leave ruins like any other building; peasants
rebuild them in place, leaving through the gate (covered by a test).

## Border raids between lords

With two or more lords alive, `RivalCouncil.border_raid()` runs every
`BORDER_RAID_EVERY_DAYS` days (from day `BORDER_RAID_FROM_DAY`). The strongest lord
(strength >= 2.5) sends 2-6 raiders (`RivalLord.launch_border_raid`) at the first
neighbour that has finished farms or woodcutters outside its palisade
(`outlying_ids`). Raiders carry `strike_ids`; `MilitarySystem._tick_strike` walks them
(river detours included) to the nearest target, hits it, and removes them when the
targets are gone. The victim's peasants then rebuild the ruins. `strike_ids` is saved.

## Defenders against border raiders

Defenders and wall archers also target raiders carrying `strike_ids` whose
`strike_from` (their lord's fort) is not near the garrison's own home
(`BORDER_FRIEND_RADIUS`), so a lord never fights its own raiding parties. Defenders
turn out `INTRUDER_AGGRO` px away and chase up to `INTRUDER_LEASH` from their post,
leaving and re-entering through the gate (`_cross_palisade`, now used by defenders
too); archers shoot from the wall. The nearer of an intruder and a player villager
is fought first.

## Fog of war and lord intel

- Peasants also flee from another lord's border raiders (`_nearest_intruder`).
- Each lord keeps its own `intel` map (a `FogOfWar` with no texture): its fortress,
  building sites, peasants and units in the field reveal ground. Until `knows_keep`
  (the player's keep lies on explored ground) the lord sends scouts instead of an army
  when an attack is due; after `SEARCH_PATIENCE_DAYS` it marches anyway. Saved with
  the lord (old saves count as knowing the keep).

### Scouting

Scouts (`scout_ids`) no longer march straight at the keep: while the lord does not
know it, `_steer_scouts` gives each one a `scout_goal` from `pick_frontier` - the
nearest unexplored, passable spot, leaning toward the keep - and re-picks whenever it is
reached or has been explored. They move 1.4x faster and walk river detours. Every
unit the lord owns reveals ground on its `intel` map. When the keep is found the scouts
go back to probing it. The V key reports each lord's explored percentage.

### Shared maps

Each day `RivalCouncil.share_maps()` merges every living lord's explored cells into the
others' (`FogOfWar.merge_explored`), so one lord's scouts reveal ground for all and a
lord whose ally found the keep learns it (`knows_keep`, with a warning). Only explored
ground is shared, not what is in sight.

### Trade between lords (caravans)

Each day `RivalCouncil.trade_resources()` looks for a lord short of wood, stone or food
(below `TRADE_SHORT_BELOW`) and the lord with the biggest surplus (above
`TRADE_SURPLUS_ABOVE`). The giver pays up front (up to `TRADE_MAX`, keeping
`TRADE_KEEP`) and a `caravan` unit walks from its gate to the receiver's gate
(`MilitarySystem._tick_caravan`, river detours included). On arrival the council adds
the cargo minus `TRADE_TOLL` (10%); a caravan killed on the road loses everything
(your soldiers can hunt them). One caravan per receiver and resource at a time.
Caravans are in `council.caravans` and saved with the game; they are not counted as
raiders. Needs two living lords.

### Scout limits

At most `MAX_SCOUTS` scouts per lord are out at once, none before `FIRST_SCOUT_DAY`, and
none are sent once the keep is known; scouts that learn it walk home and vanish rather
than staying to attack. (Scout goals use -1 in saves for "none" - `inf` breaks JSON.)

### Army pacing

A lord starts with `START_STRENGTH` 1.0 (household guard) and gains only `LEVY_PER_DAY`
0.08 for free; the rest of its army is soldiers its barracks train for 8 wood + 6 food
each from the stockpile. The first attack comes `FIRST_ATTACK_DELAY` days later than
before and an army under `MIN_ARMY` men stays home (until `SEARCH_PATIENCE_DAYS` pass).
Measured on one map: first attack day 21-26 (was 13-18), with 4-6 raiders.

### Same rules as the player

A rival lord now plays by the player's numbers: it starts with the player's purse
(100 wood, 50 stone, 196 food) and 5 villagers; the keep houses 2 and a house 4; a
villager costs 50 food and 8 s (so at most one a day) and needs a free bed; a soldier
is a villager trained at a barracks for 10 wood in 10 s, a barracks holds 5, and he leaves
the workers. Scouts are single villagers too. `strength` is simply the soldiers waiting
in barracks (no free start strength, no daily levy), an army never exceeds it, men who
march are gone, and the lord never drafts its last 5 workers or trains while food is under
20. The `difficulty` income multiplier is the only handicap left.
