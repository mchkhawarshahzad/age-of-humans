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
