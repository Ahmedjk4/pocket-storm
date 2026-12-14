extends Node2D

enum MenuAction { RAIN, QUIT, CLEAR_MUSHROOMS }

const drag_threshold := 6

var charge := 0
var mushrooms_cleared_this_storm := false
var holding_cloud := false
var dragging := false
var mouse_at_press := Vector2i.ZERO
var window_at_press := Vector2i.ZERO
var last_click_hole := Rect2i()
var last_window_size := Vector2i.ZERO
const click_hole_radius := 1
const rain_duration := 15.0

@onready var normal_scale: Vector2 = $Cloud.scale
@onready var normal_tint: Color = $Cloud.self_modulate
@onready var rain: AnimatedSprite2D = $Rain
@onready var pet_menu: PopupMenu = $PopupMenu
@onready var click_shape: CollisionShape2D = $Cloud/CloudHitbox/CollisionShape2D
@export_range(0.0, 1.0, 0.05) var lightning_chance := 0.65
@onready var lightning: AnimatedSprite2D = $Lightning

func _on_cloud_hitbox_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and not holding_cloud:
		show_pet_menu(Vector2i(event.position))
	elif event.button_index == MOUSE_BUTTON_LEFT:
		holding_cloud = true
		dragging = false
		window_at_press = DisplayServer.window_get_position()
		# Physics picking can deliver the press after the cursor has moved.
		var press_in_window: Vector2 = get_viewport().get_final_transform() * event.position
		mouse_at_press = window_at_press + Vector2i(press_in_window.round())

func _ready() -> void:
	rain.hide()
	pet_menu.add_item("Rain now", MenuAction.RAIN)
	pet_menu.add_item("Clear mushrooms", MenuAction.CLEAR_MUSHROOMS)
	pet_menu.add_item("Quit Pocket Storm", MenuAction.QUIT)
	pet_menu.id_pressed.connect(_on_pet_menu_pressed)
	lightning.animation_finished.connect(lightning.hide)


func show_pet_menu(click_position: Vector2i) -> void:
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array())
	last_click_hole = Rect2i()
	pet_menu.set_item_disabled(pet_menu.get_item_index(MenuAction.RAIN), charge == 3)
	var clear_index := pet_menu.get_item_index(MenuAction.CLEAR_MUSHROOMS)
	pet_menu.set_item_disabled(clear_index, not get_tree().has_group(&"desktop_mushrooms"))
	pet_menu.popup_on_parent(Rect2i(click_position, pet_menu.size))


func _on_pet_menu_pressed(id: int) -> void:
	match id:
		MenuAction.RAIN:
			charge = 3
			start_rain()
		MenuAction.CLEAR_MUSHROOMS:
			mushrooms_cleared_this_storm = true
			get_tree().call_group(&"desktop_mushrooms", &"queue_free")
		MenuAction.QUIT:
			quit_pet()


func quit_pet() -> void:
	$ChargeSound.stop()
	$RainSound.stop()
	# Let the audio mixer release its streams before closing the game
	await get_tree().create_timer(0.1).timeout
	get_tree().quit()

func _process(_delta: float) -> void:
	if pet_menu.visible:
		return
	update_click_through()
	if not holding_cloud:
		return

	var movement := DisplayServer.mouse_get_position() - mouse_at_press

	if movement.length_squared() >= drag_threshold * drag_threshold:
		dragging = true

	if dragging:
		DisplayServer.window_set_position(window_at_press + movement)

	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		holding_cloud = false
		if not dragging:
			charge_cloud()
	
func charge_cloud() -> void:
	if charge == 3:
		return
	$ChargeSound.pitch_scale = 1.0 + (charge - 1) * 0.12
	$ChargeSound.play()
	charge += 1
	match charge:
		1:
			$Cloud.scale = normal_scale * 1.2
		2:
			$Cloud.self_modulate = Color("#8896b8")
		3:
			start_rain()


func start_rain() -> void:
	mushrooms_cleared_this_storm = false
	$Cloud.scale = normal_scale * 1.2
	$Cloud.self_modulate = Color("#8896b8")
	rain.show()
	rain.play(&"rain")
	$RainSound.play()
	maybe_strike_lightning()
	var sprout_delay := rain_duration * 0.25
	var grow_duration := rain_duration - sprout_delay
	await get_tree().create_timer(sprout_delay).timeout
	if not mushrooms_cleared_this_storm:
		DesktopMushroom.plant_below($Cloud, grow_duration)
	await get_tree().create_timer(grow_duration).timeout
	$RainSound.stop()
	rain.stop()
	rain.hide()
	$Cloud.scale = normal_scale
	$Cloud.self_modulate = normal_tint
	charge = 0

## Click through ye bro

func update_click_through() -> void:
	var window_size := DisplayServer.window_get_size()
	var hole := Rect2i()

	if not holding_cloud:
		var mouse_in_window := DisplayServer.mouse_get_position() - DisplayServer.window_get_position()
		var shape_to_window := get_viewport().get_final_transform() * click_shape.get_global_transform_with_canvas()
		var mouse_in_shape := shape_to_window.affine_inverse() * Vector2(mouse_in_window)
		var shape := click_shape.shape as RectangleShape2D
		var bounds := Rect2(-shape.size * 0.5, shape.size)

		if not bounds.has_point(mouse_in_shape):
			var margin := Vector2i.ONE * click_hole_radius
			hole = Rect2i(mouse_in_window - margin, margin * 2 + Vector2i.ONE)
			hole = hole.intersection(Rect2i(Vector2i.ZERO, window_size))

	if hole == last_click_hole and window_size == last_window_size:
		return
	last_click_hole = hole
	last_window_size = window_size

	if not hole.has_area():
		DisplayServer.window_set_mouse_passthrough(PackedVector2Array())
		return

	var a := Vector2(hole.position)
	var b := Vector2(hole.end)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([
		Vector2.ZERO, Vector2(window_size.x, 0), Vector2(window_size),
		Vector2(0, window_size.y), Vector2.ZERO,
		a, Vector2(a.x, b.y), b, Vector2(b.x, a.y), a,
	]))

func maybe_strike_lightning() -> void:
	if randf() >= lightning_chance:
		return

	var delay := randf_range(0.2, 0.8) * rain_duration
	await get_tree().create_timer(delay).timeout

	if not rain.is_playing():
		return

	lightning.stop()
	$ThunderSound.stop()
	lightning.show()
	lightning.play(&"strike")
	$ThunderSound.play()
