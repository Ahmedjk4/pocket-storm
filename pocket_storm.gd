extends Node2D

const drag_threshold := 6

var charge := 0
var holding_cloud := false
var dragging := false
var mouse_at_press := Vector2i.ZERO
var window_at_press := Vector2i.ZERO
var last_click_hole := Rect2i()
var last_window_size := Vector2i.ZERO
const click_hole_radius := 1

@onready var normal_scale: Vector2 = $Cloud.scale
@onready var normal_tint: Color = $Cloud.self_modulate
@onready var rain: AnimatedSprite2D = $Rain
@onready var click_shape: CollisionShape2D = $Cloud/CloudHitbox/CollisionShape2D

func _on_cloud_hitbox_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		holding_cloud = true
		dragging = false
		window_at_press = DisplayServer.window_get_position()
		# Physics picking can deliver the press after the cursor has moved.
		var press_in_window: Vector2 = get_viewport().get_final_transform() * event.position
		mouse_at_press = window_at_press + Vector2i(press_in_window.round())

func _ready() -> void:
	rain.hide()

func _process(_delta: float) -> void:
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
	rain.show()
	rain.play(&"rain")
	$RainSound.play()
	await get_tree().create_timer(15.0).timeout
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
