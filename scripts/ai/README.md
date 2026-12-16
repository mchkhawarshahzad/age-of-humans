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
