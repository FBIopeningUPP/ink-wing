class_name Explosion
extends Node2D

@export var target_scale: float = 1.45

@onready var smoke: Sprite2D = $Smoke
@onready var fire: Sprite2D = $Fire


func _ready() -> void:
	rotation = randf() * TAU
	scale = Vector2.ONE * 0.4

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ONE * target_scale, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(fire, "modulate:a", 0.0, 0.22)
	tween.tween_property(smoke, "modulate:a", 0.0, 0.42).set_delay(0.08)
	tween.chain().tween_callback(queue_free)
