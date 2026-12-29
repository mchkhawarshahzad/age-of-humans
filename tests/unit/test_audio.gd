class_name TestAudio
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Synthesised sound effects")
	for name: String in SfxBank.NAMES:
		var stream: AudioStreamWAV = SfxBank.get_stream(name)
		a.check(stream != null and stream.data.size() > 400, "sound '%s' is generated" % name)
	var tune: AudioStreamWAV = SfxBank.music()
	a.check(tune != null and tune.loop_mode == AudioStreamWAV.LOOP_FORWARD and tune.data.size() > 100000, "the music loop is generated")
	a.check(SfxBank.get_stream("thud") == SfxBank.get_stream("thud"), "sounds are cached")
	for fight: String in ["clash", "stab", "shield", "twang", "grunt", "cry", "warcry"]:
		a.check(SfxBank.NAMES.has(fight), "fight sound '%s' is in the bank" % fight)
	var seen: Dictionary = {}
	for step: int in range(40):
		for sound: String in SfxPlayer.fight_sounds("soldier", float(step) / 40.0):
			seen[sound] = true
	a.check(seen.has("clash") and seen.has("stab") and seen.has("shield") and seen.has("grunt"), "soldier blows vary between clash, thrust, shield and grunt")
	a.check(SfxPlayer.fight_sounds("raider", 0.5).has("hit"), "raider blows thud")
	a.equal(SfxPlayer.fight_sounds("villager", 0.5), ["hit"] as Array[String], "villagers only thump")
	a.equal(SfxPlayer.attenuation_db(100.0, 480.0), 0.0, "fights inside the view are at full volume")
	a.check(is_equal_approx(SfxPlayer.attenuation_db(960.0, 480.0), -6.0), "doubling the distance costs 6 dB")
	a.check(SfxPlayer.attenuation_db(480.0 * 40.0, 480.0) < SfxPlayer.SILENT_DB, "far-off fights are silent")
	a.section("Natural ambience")
	a.equal(SfxPlayer.night_voice(0.0, 0.0, 0.0, 0.1), "", "no night animals by day")
	a.equal(SfxPlayer.night_voice(1.0, 0.8, 0.0, 0.1), "", "no night animals in the rain")
	a.equal(SfxPlayer.night_voice(1.0, 0.0, 0.0, 0.1), "cricket", "crickets chirp on a dry night")
	a.equal(SfxPlayer.night_voice(1.0, 0.0, 0.0, 0.6), "owl", "owls hoot now and then")
	a.equal(SfxPlayer.night_voice(1.0, 0.0, 0.6, 0.1), "frog", "frogs call near water")
	a.check(SfxPlayer.bird_chance(0.0, 0.0) == 1.0 and SfxPlayer.bird_chance(1.0, 0.0) == 0.0, "birds sing by day and sleep at night")
	a.check(SfxPlayer.bird_chance(0.0, 1.0) < SfxPlayer.bird_chance(0.0, 0.3), "birds go quiet in heavy rain")
	a.check(SfxPlayer.thunder_delay(680.0) > SfxPlayer.thunder_delay(170.0), "distant thunder arrives later")
	a.check(SfxBank.bed("leaves").loop_mode == AudioStreamWAV.LOOP_FORWARD, "the leaves bed loops")
	a.check(session.sfx.forest_probe.is_valid(), "the session feeds forest nearness to the audio")
	a.check(session.view3d.forest_nearby() >= 0.0 and session.view3d.forest_nearby() <= 1.0, "forest nearness is a 0..1 amount")
	a.section("Adaptive audio")
	var rain_bed: AudioStreamWAV = SfxBank.bed("rain")
	a.check(rain_bed.loop_mode == AudioStreamWAV.LOOP_FORWARD and rain_bed.data.size() > 10000, "the rain bed loops")
	a.check(SfxBank.get_stream("thunder").data.size() > SfxBank.get_stream("thud").data.size() * 5, "thunder is a long rumble")
	a.equal(SfxPlayer.rain_bed_db(-9.0, 0.0), -80.0, "no rain sound when dry")
	a.check(SfxPlayer.rain_bed_db(-9.0, 1.0) > SfxPlayer.rain_bed_db(-9.0, 0.3), "downpours are louder than drizzle")
	a.equal(SfxPlayer.music_adapt_db(0.0, 0.0, 0.0), 0.0, "calm day: music at full level")
	a.check(SfxPlayer.music_adapt_db(1.0, 0.0, 0.0) < SfxPlayer.music_adapt_db(0.0, 1.0, 0.0), "danger ducks the music more than night does")
	a.check(SfxPlayer.music_adapt_db(1.0, 1.0, 1.0) >= -14.1, "the music never drops out entirely")
	a.check(session.sfx != null and session.sfx.weather_probe.is_valid() and session.sfx.danger_probe.is_valid() and session.sfx.night_probe.is_valid(), "the session feeds weather, danger and night to the audio")
	a.check(session.view3d.lightning_struck.is_connected(session.sfx.on_lightning), "lightning is wired to thunder")
	var sfx: SfxPlayer = session.sfx
	a.check(sfx != null, "the session has a sound player")
	if sfx == null:
		return
	sfx.set_levels(0.5, 0.25)
	a.check(sfx.music_db < SfxPlayer.BASE_MUSIC_DB and sfx.volume_db < SfxPlayer.BASE_EFFECTS_DB, "lower slider levels lower the volumes")
	sfx.set_levels(1.0, 1.0)
	sfx.listener_probe = func() -> Vector3: return Vector3(0.0, 0.0, 1.0)
	a.equal(sfx.distance_db(Vector2(100.0, 0.0)), 0.0, "a nearby blow is heard at full volume")
	a.check(sfx.distance_db(Vector2(1500.0, 0.0)) < -8.0, "a distant blow is quieter")
	a.check(sfx.distance_db(Vector2(1500.0, 0.0)) > sfx.distance_db(Vector2(3000.0, 0.0)), "further is quieter still")
	a.check(sfx.distance_db(Vector2(0.0, 0.0)) == 0.0 and sfx.distance_db(Vector2.INF) == 0.0, "unknown position plays at full volume")
	sfx.listener_probe = Callable()
	sfx.muted = true
	var before: int = sfx.played
	sfx.play("hit")
	a.equal(sfx.played, before, "muted sound player stays silent")
	sfx.muted = false
