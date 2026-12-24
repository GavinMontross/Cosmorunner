extends Sprite2D
## Cycles frames on horizontal swaying foliage strips (Vegetation pack).

@export var fps: float = 6.5
var _t: float = 0.0


func _ready() -> void:
	_t = randf() * 4.0


func _process(delta: float) -> void:
	if hframes > 1:
		_t += delta * fps
		frame = int(_t) % hframes
