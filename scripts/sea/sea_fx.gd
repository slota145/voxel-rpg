class_name SeaFx
extends RefCounted
## Bits of the sea battles: water splashes and smoke from the guns (FxBits).


## Water thrown up where something falls into the sea.
static func splash(parent: Node, at: Vector3, size := 1.0) -> void:
	var fx := FxBits.new()
	fx.life = 0.9
	fx.gravity = 13.0
	fx.spin = 3.0
	for i in int(9 * size) + 4:
		var a := randf() * TAU
		var out := randf_range(0.4, 1.8) * size
		fx._add(Vector3(cos(a) * out, randf_range(4.0, 7.5) * sqrt(size), sin(a) * out), randf_range(0.16, 0.34) * size,
			Color(0.88, 0.96, 1.0, 0.9) if i % 3 else Color(0.45, 0.78, 0.95, 0.85), false)
	fx._start(parent, at)
	FxBits.ring(parent, at + Vector3(0, 0.1, 0), 0.6 * size, Color(0.92, 0.98, 1.0))


static func smoke(parent: Node, at: Vector3, dir: Vector3) -> void:
	var fx := FxBits.new()
	fx.life = 0.9
	fx.gravity = -0.9
	fx.drag = 3.2
	fx.spin = 1.5
	for i in 7:
		fx._add(dir * randf_range(1.5, 7.0) + Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.8), randf_range(-0.6, 0.6)),
			randf_range(0.25, 0.5), Color(0.86, 0.86, 0.88, 0.65), false)
	fx._start(parent, at)
	FxBits.sparks(parent, at, Color(1.0, 0.7, 0.25), 6, 0.8)


## Splinters of a hit hull.
static func splinters(parent: Node, at: Vector3, water: float) -> void:
	FxBits.shatter(parent, at, [Color(0.55, 0.36, 0.2), Color(0.74, 0.55, 0.34)], 0.8, water)
	FxBits.sparks(parent, at, Color(1.0, 0.75, 0.3), 8)
