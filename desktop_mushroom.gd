class_name DesktopMushroom
extends Window

const WINDOW_SIZE := Vector2i(56, 56)
const FRAME_SIZE := 128
const CLICK_HOLE_RADIUS := 1
const SPLASH_SHEET := preload("res://assets/spritepilot-weather-pack/32px/rain-splash-32px_strip8.png")
const SPRITE_SHEETS := [
	preload("res://assets/Mushrooms/AnimatedMushroomRed.png"),
	preload("res://assets/Mushrooms/AnimatedMushroomPink.png"),
	preload("res://assets/Mushrooms/AnimatedMushroomBlue.png"),
]

var last_click_hole := Rect2i()
var growth_duration := 1.0


static func plant_below(cloud: Node2D, duration: float) -> void:
	var cloud_window := cloud.get_window()
	var desktop := DisplayServer.screen_get_usable_rect(cloud_window.current_screen)
	var slot_count := floori(float(desktop.size.x) / WINDOW_SIZE.x)
	if slot_count == 0 or desktop.size.y < WINDOW_SIZE.y:
		return

	var cloud_in_window := cloud.get_viewport().get_final_transform() * cloud.get_global_transform_with_canvas().origin
	var cloud_x := cloud_window.position.x + roundi(cloud_in_window.x)
	var occupied := {}
	for existing in cloud.get_tree().get_nodes_in_group(&"desktop_mushrooms"):
		occupied[existing.position] = true

	var ground_y := desktop.end.y - WINDOW_SIZE.y
	var best_position := Vector2i.ZERO
	var best_distance := INF
	for slot in range(slot_count):
		var left := desktop.position.x + slot * WINDOW_SIZE.x
		var candidate := Vector2i(left, ground_y)
		var distance := absf(left + WINDOW_SIZE.x * 0.5 - cloud_x)
		if distance < best_distance and not occupied.has(candidate):
			best_position = candidate
			best_distance = distance

	if best_distance == INF:
		return

	var mushroom := DesktopMushroom.new()
	mushroom.position = best_position
	mushroom.growth_duration = duration
	cloud.get_parent().add_child(mushroom)


func _init() -> void:
	visible = false
	force_native = true
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unfocusable = true
	unresizable = true
	size = WINDOW_SIZE


func _ready() -> void:
	add_to_group(&"desktop_mushrooms")
	var mushroom := AnimatedSprite2D.new()
	mushroom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mushroom.centered = false
	# The last visible row is 103, so the stem grows from row 104.
	mushroom.offset = Vector2(-64, -104)
	mushroom.position = Vector2(WINDOW_SIZE.x * 0.5, WINDOW_SIZE.y)
	mushroom.sprite_frames = make_idle_frames(SPRITE_SHEETS.pick_random())
	mushroom.scale = Vector2(0.075, 0.075)
	add_child(mushroom)
	mushroom.play(&"idle")
	var splash := add_rain_splash()
	show()
	var growth := create_tween()
	growth.tween_property(mushroom, "scale", Vector2(0.5, 0.5), growth_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	growth.tween_callback(splash.queue_free)


func add_rain_splash() -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.add_animation(&"splash")
	frames.set_animation_speed(&"splash", 14.0)
	frames.set_animation_loop(&"splash", true)
	for column in range(8):
		var frame := AtlasTexture.new()
		frame.atlas = SPLASH_SHEET
		frame.region = Rect2(column * 32, 0, 32, 32)
		frames.add_frame(&"splash", frame)

	var splash := AnimatedSprite2D.new()
	splash.name = "RainSplash"
	splash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	splash.centered = false
	splash.offset = Vector2(-16, -32)
	splash.position = Vector2(40, WINDOW_SIZE.y)
	splash.sprite_frames = frames
	add_child(splash)
	splash.play(&"splash")
	return splash


func make_idle_frames(sheet: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation(&"idle")
	frames.set_animation_speed(&"idle", 6.0)
	frames.set_animation_loop(&"idle", true)
	for row in range(3):
		for column in range(3):
			if row == 2 and column == 2:
				continue
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(column * FRAME_SIZE, row * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
			frames.add_frame(&"idle", frame)
	return frames


func _process(_delta: float) -> void:
	var mouse_in_window := DisplayServer.mouse_get_position() - position
	var margin := Vector2i.ONE * CLICK_HOLE_RADIUS
	var hole := Rect2i(mouse_in_window - margin, margin * 2 + Vector2i.ONE)
	hole = hole.intersection(Rect2i(Vector2i.ZERO, size))
	if hole == last_click_hole:
		return
	last_click_hole = hole
	if not hole.has_area():
		mouse_passthrough_polygon = PackedVector2Array()
		return

	# Keep the mushroom visible around the same small cursor cutout as the cloud.
	var a := Vector2(hole.position)
	var b := Vector2(hole.end)
	mouse_passthrough_polygon = PackedVector2Array([
		Vector2.ZERO, Vector2(size.x, 0), Vector2(size),
		Vector2(0, size.y), Vector2.ZERO,
		a, Vector2(a.x, b.y), b, Vector2(b.x, a.y), a,
	])
