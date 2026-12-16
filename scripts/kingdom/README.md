# kingdom

Settlement-level systems on top of the economy and population:

- `PopularitySystem`: popularity, rations, taxes (scaled by settlement rank).
- `EndingSystem`: victory and defeat, end-screen statistics.
- `ObjectiveManager`, `ResearchSystem`: goals and technologies.
- `RandomEventSystem`: daily luck (gifts, caravan, storm, fire, fever, blight,
  thieves, wanderers).
- `FestivalSystem` (F), `SettlementRank` (Hamlet to City), `AchievementSystem`
  (milestones with gold rewards), `StatsHistory` (60-day record for trend
  warnings and the food forecast).
- `CampaignSystem`: four scenarios played in order; progress is stored in the
  player preferences (`campaign_progress`), not in saves.

Most of their state is saved under the `events` key of the session save.
