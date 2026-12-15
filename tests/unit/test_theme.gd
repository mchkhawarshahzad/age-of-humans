class_name TestTheme
extends RefCounted


func run(a: TestAssertions) -> void:
	a.section("Painted-style HUD theme")
	var panel: StyleBox = ThemeFactory.panel_style()
	a.check(panel is StyleBoxTexture, "panels use the generated timber frame")
	var texture: Texture2D = (panel as StyleBoxTexture).texture
	a.check(texture != null and texture.get_width() == ThemeFactory.FRAME_SIZE, "frame texture is generated")
	a.check(
		(ThemeFactory.panel_style() as StyleBoxTexture).texture == (ThemeFactory.panel_style() as StyleBoxTexture).texture,
		"the frame texture is cached"
	)
	a.check(ThemeFactory.dark_panel_style() is StyleBoxTexture, "dark panels use the frame too")
	var image: Image = texture.get_image()
	a.check(image.get_pixel(2, 20).is_equal_approx(Color("#d8b45c")), "frame has a gold trim line")
	a.check(ThemeFactory.inset_style() is StyleBoxFlat, "inset bars stay flat")
	a.check(ThemeFactory.button_theme().default_font != null, "theme sets a serif font")
