class_name TestNotifications
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Notification history")
	var hud: HUD = session.hud
	a.check(hud.notification_log != null, "HUD owns a bounded notification log")
	hud.notification_log.clear()
	hud._update_notification_history()
	a.equal(hud.get_notification_history().size(), 0, "notification log starts empty after reset")

	hud.show_notification("First message", GameEnums.NotificationKind.INFO)
	hud.show_notification("Second message", GameEnums.NotificationKind.WARNING)
	var entries: Array[Dictionary] = hud.get_notification_history()
	a.equal(entries.size(), 2, "two notifications are recorded")
	a.equal(String(entries[0]["text"]), "First message", "first entry text is preserved")
	a.equal(int(entries[1]["kind"]), GameEnums.NotificationKind.WARNING, "entry kind is preserved")
	a.check(String(entries[1]["day"]).length() >= 3, "calendar label is recorded with entry")

	var bus: Node = TestAssertions.autoload("EventBus")
	bus.emit_signal("resource_gained", "wood", 3, "Test delivery")
	var after_gain: Array[Dictionary] = hud.get_notification_history()
	a.equal(after_gain.size(), 3, "resource gain notification reaches the history")
	a.check(String(after_gain[2]["text"]).contains("3"), "resource gain entry includes amount")

	for i: int in range(40):
		hud.show_notification("Stress %d" % i, GameEnums.NotificationKind.INFO)
	a.check(hud.get_notification_history().size() <= 32, "history capacity is bounded")
	a.equal(
		String(hud.get_notification_history()[-1]["text"]), "Stress 39", "newest entry is retained"
	)

	hud._on_toggle_notification_history()
	a.check(hud.is_notification_history_visible(), "history panel can be shown")
	a.check(hud.notification_history_label.visible, "history label becomes visible")
	a.check(
		hud.notification_history_label.text.length() > 0, "history label renders recent entries"
	)
	hud._on_toggle_notification_history()
	a.check(not hud.is_notification_history_visible(), "history panel can be hidden")
