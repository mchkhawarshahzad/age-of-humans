# Villager daily-life AI

`DailyLifeSystem` is the single owner of the villager routine (sleep, meals, water, the fire, going home).
Jobs (gathering, building, work areas, workplaces) belong to their own systems; the routine only borrows
a villager and hands the job back (`resume`).

## Root cause of "villagers keep entering and leaving houses"

Found by logging every routine change in a multi-day simulation (the log is now permanent: `transition_log`):

1. **Bedtime was decided at the start of the walk, never checked on arrival.** A day lasted 8 s (now 24 s) and the walk
   home from a work area takes up to half a day, so villagers who set off in the evening arrived in daytime and
   went in anyway.
2. **Three different definitions of "night"** (`_is_asleep_hour`, `is_night`, the fatigue test in `_sleeping`)
   disagreed around dusk, so someone who had just gone in was woken straight away ("rested and not yet night").
3. **Nothing scheduled the departure**: people left when bedtime struck, so far workers always arrived late and
   spent the next morning walking home.

## What changed

- One shared window, `_in_sleep_window`, used for leaving, going in and waking. Arrival is validated
  (`_may_sleep`): if the reason is gone the villager turns round and resumes the job.
- Departure = bedtime minus the walk (straight-line estimate, then the commute actually measured the night
  before), capped at 0.3 of a day. Per-villager bedtimes/waking hours spread the village out.
- Every state change goes through `_set_state(data, state, reason)`; the villager keeps `previous_state` and
  `transition_reason` (saved), the system keeps the last 400 entries in `transition_log`.
- `phase_of(progress)` gives the schedule (morning, work, meal, afternoon, evening, night) and
  `next_activity()` the next scheduled step.
- Needs are met where the villager stands (workers, gatherers, builders) so meals and water never send a
  working villager home; free villagers take trips and return to the fire. Orders override routines, raiders
  near the settlement override everything.
- Dev panel: press **F9** (debug builds) with a villager selected: state, previous state, reason, phase, next
  activity, job, workplace, home, destination, task owner.

## Tests

`tests/unit/test_schedule.gd`: six simulated days (no daytime entries, no in-and-out, one night at home per
night, every change has a reason), meals and water, orders/emergencies, save/load of the routine fields.
