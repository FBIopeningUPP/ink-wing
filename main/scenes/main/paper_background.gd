extends ColorRect

@export var minor_step: float = 40
@export var major_step: float = 200
@export var minor_color: Color = Color(0.32, 0.45, 0.56, 0.10)
@export var major_color: Color = Color(0.32, 0.45, 0.56, 0.20)
@export var border_color: Color = Color(0.17, 0.18, 0.26, 0.35)

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	
	var x: float = 0
	while x <= w:
		var is_major: bool = is_zero_approx(fmod(x, major_step))
		draw_line(Vector2(x, 0), Vector2(x, h), major_color if is_major else minor_color, 1.5 if is_major else 1)
		x += minor_step
	
	var y: float = 0
	while y <= h:
		var is_major: bool = is_zero_approx(fmod(y, major_step))
		draw_line(Vector2(0, y), Vector2(w, y), major_color if is_major else minor_color, 1.5 if is_major else 1)
		y += minor_step
	
	draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), border_color, false, 2)
