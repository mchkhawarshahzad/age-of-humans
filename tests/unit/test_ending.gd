class_name TestEnding
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Victory and defeat")
	session.start_new_game(9191)
	var ending: EndingSystem = session.ending_system
	a.check(ending != null and not ending.ended, "a new settlement has not ended")
	var results: Array = []
	var listener: Callable = func(won: bool, _progress: Dictionary) -> void: results.append(won)
	EventBus.game_ended.connect(listener)
	# Victory needs population, repelled waves and no raiders.
	ending.victory_population = 1
	ending.victory_waves = 0
	ending.days = 5
	ending.on_day_passed(6, "spring", 1)
	a.check(ending.ended and ending.victory and results == [true], "meeting the goals ends the game in victory")
	ending.reset()
	a.check(not ending.ended, "reset clears the ending")
	# Defeat when nobody is left.
	ending.victory_population = 999
	for villager: Villager in session.population_manager.get_all_nodes():
		session.military_system.kill_villager(villager.data.id)
	ending.days = 3
	ending.on_day_passed(4, "spring", 1)
	a.check(ending.ended and not ending.victory, "losing every villager ends the game in defeat")
	EventBus.game_ended.disconnect(listener)
	session.start_new_game(9191)
