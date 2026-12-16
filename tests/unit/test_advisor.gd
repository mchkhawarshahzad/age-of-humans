class_name TestAdvisor
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Advisor")
	session.start_new_game(4242)
	var advisor: AdvisorSystem = session.advisor_system
	a.check(advisor != null, "session owns an advisor")
	a.equal(advisor.on_day_passed(1), "", "no advice on day 1")
	a.equal(advisor.on_day_passed(2), "storage", "advises storage once the keep stands alone")
	a.equal(advisor.on_day_passed(3), "farms", "storage advice is not repeated; food advice follows")
	a.equal(advisor.on_day_passed(3), "", "farm advice is not repeated")
	a.equal(advisor.on_day_passed(45), "defence", "advises a barracks before raids")
	advisor.reset()
	a.equal(advisor.on_day_passed(2), "storage", "reset allows advice again")
