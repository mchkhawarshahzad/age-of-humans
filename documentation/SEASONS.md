# Seasons and Calendar

## Deterministic clock

`SimulationManager` uses real-time microseconds and a fixed 0.1 s step; rendering frame rate is not the clock. `GameClock` converts simulation seconds into whole days with a saved `total_days` and fractional `day_seconds`. `CalendarManager` derives year, season, and day from `total_days` using configurable 30 days/season, 4 seasons/year, and 8 real seconds/day at 1×.

## Season definitions

`data/seasons/seasons.json` defines Spring, Summer, Autumn, and Winter with display names, tints, and modifier dictionaries. `SeasonDefinition` is a typed `Resource`. `SeasonManager` publishes `season_changed` and `day_passed` through `EventBus`.

## Centralized modifiers

`SeasonalEffects` is the single place where season definitions become gameplay modifiers: `food_consumption`, `construction_speed`, `wood_yield`, `warmth_loss`, `agriculture`, and `health_recovery`. Economy, construction, population, and world tint all read `SeasonManager.get_modifier()`; no subsystem hardcodes winter penalties.

## Speed control

Pause / 1× / 2× / 4× are configurable through `simulation.speed_options`. `SimulationManager` has a bounded catch-up step count to avoid a spiral after a stall. Speed and paused state are serialized and restored.

## Verified transitions

Automated tests advance Spring → Summer → Autumn → Winter → Spring of year 2 and verify `season_changed` emissions, calendar serialization, pause, and exact fixed-step tick counts at 1×, 2×, and 4×.

## Status

- **Implemented:** real-time calendar, 120-day year, four seasons, `season_changed`, centralized modifiers, pause/speed, deterministic save/restore, seasonal terrain tint.
- **Partially implemented:** agriculture and health modifiers are readable but only food/construction/warmth/health loops consume them in 0.1.
- **Planned:** weather events, seasonal art variants, configurable calendar presets in UI.
- **Deferred:** historical climate simulation, disasters, campaign time limits.
