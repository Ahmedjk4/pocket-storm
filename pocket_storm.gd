extends Node2D

const DRAG_THRESHOLD := 6

var charge := 0
var holding_cloud := false
var dragging := false
var mouse_at_press := Vector2i.ZERO
var window_at_press := Vector2i.ZERO

@onready var normal_scale: Vector2 = $Cloud.scale
@onready var normal_tint: Color = $Cloud.self_modulate
@onready var rain: AnimatedSprite2D = $Rain

func _on_cloud_hitbox_input_event(
	_viewport: Node, event: InputEvent, _shape_idx: int
) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		holding_cloud = true
		dragging = false
		mouse_at_press = DisplayServer.mouse_get_position()
		window_at_press = DisplayServer.window_get_position()

func _ready() -> void:
	rain.hide()

func _process(_delta: float) -> void:
	if not holding_cloud:
		return

	var movement := DisplayServer.mouse_get_position() - mouse_at_press

	if movement.length_squared() >= DRAG_THRESHOLD * DRAG_THRESHOLD:
		dragging = true

	if dragging:
		DisplayServer.window_set_position(window_at_press + movement)

	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		holding_cloud = false
		if not dragging:
			charge_cloud()
	
func charge_cloud() -> void:
	if charge == 3:
		return  # Extra clicks during rain leave the timer alone.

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
