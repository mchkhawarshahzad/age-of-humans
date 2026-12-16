class_name TestTheme
extends RefCounted


func run(a: TestAssertions) -> void:
	a.section("Painted-style HUD theme")
	var panel: StyleBox = ThemeFactory.panel_style()
	a.check(panel is StyleBoxTexture, "panels use the generated ornamental frame")
	var texture: Texture2D = (panel as StyleBoxTexture).texture
	a.check(texture != null and texture.get_width() == ThemeFactory.FRAME_SIZE, "frame texture is generated")
	a.check(
		(ThemeFactory.panel_style() as StyleBoxTexture).texture == (ThemeFactory.panel_style() as StyleBoxTexture).texture,
		"the frame texture is cached"
	)
	a.check(ThemeFactory.dark_panel_style() is StyleBoxTexture, "dark panels use the frame too")
	var image: Image = texture.get_image()
	a.check(image.get_pixel(2, 20).is_equal_approx(Color("#e8c96c")), "frame has a gold trim line")
	a.check(ThemeFactory.inset_style() is StyleBoxFlat, "inset bars stay flat")
	a.check(ThemeFactory.serif_font() != null, "headings have a serif font")
	for id: String in ["farm", "wall", "mill", "granary", "barracks", "sheep_pen", "orchard", "gold_mine"]:
		var icon: Texture2D = BuildingIcons.make(id)
		a.check(icon != null and icon.get_width() == BuildingIcons.SIZE, "generated icon for %s" % id)
	a.check(BuildingIcons.make("house") == null, "buildings with art get no generated icon")
