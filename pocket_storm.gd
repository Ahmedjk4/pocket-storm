extends Node2D
var charge: int = 0
@onready var normal_scale: Vector2 = $Cloud.scale

func _ready() -> void:
	pass

func _process(delta: float) -> void:
	pass


func _on_cloud_hitbox_input_event(viewport: Node, event: InputEvent, shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		charge += 1
		match charge:
			1:
				$Cloud.scale = normal_scale * 1.2
			2:
				$Cloud.self_modulate = Color("#8896b8")
			3:
				print("Rain goes here")
