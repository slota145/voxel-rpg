class_name FarmBarn
extends Node3D
## The barn of a farm (GDD 5.3): red plank walls with white corners, a big double door with crossed braces,
## a loft door, small windows and a two-step (gambrel) roof. In its second phase the Great Worm bursts up through
## it: wrecked (wreck()), it is a ruin of broken walls and a few roof beams around a hole of dug-up earth, with
## planks lying about; it stays a ruin until the farm comes back (Farm).
## Built from blocks in its own frame (across, up, forward: into the barn from its front), turned by the site's dir.

const RED := Color(0.66, 0.2, 0.16)
const RED_DARK := Color(0.55, 0.16, 0.13)
const TRIM := Color(0.92, 0.88, 0.8)
const ROOF := Color(0.36, 0.3, 0.28)
const PLANK := Color(0.56, 0.4, 0.24)
const SOIL := Color(0.36, 0.25, 0.16)
const HOLE := Color(0.08, 0.05, 0.03)
## Size in blocks: across, the walls' height, forward.
const WIDTH := 17.0
const WALL := 10.0
const DEPTH := 12.0

var dir := Vector2i(0, -1)
var block_size := 0.5
var wrecked := false
var _seed := 0
var _view: MeshInstance3D
var _body: StaticBody3D


## site: the farm; ruined: shown already wrecked.
func setup(site: RegionPlaces.DungeonSite, ruined: bool, bs := 0.5) -> void:
	name = "Barn"
	dir = site.dir
	block_size = bs
	_seed = site.id.hash()
	var front := site.at(RegionPlaces.FARM_BARN.position.x, 0)
	# the middle of the front column's near edge, on the ground
	var c := Vector2(front) + Vector2(0.5, 0.5) - Vector2(dir) * 0.5
	position = Vector3(c.x * bs, site.height * bs, c.y * bs)
	wrecked = ruined
	_rebuild()


## The middle of the barn's floor (world), where the worm comes up through it.
func center() -> Vector3:
	return to_global(_local(Vector3(0, 0, DEPTH * 0.5)))


## The worm bursts up through the barn: planks fly, dust, the walls and roof fall in.
func wreck() -> void:
	if wrecked:
		return
	wrecked = true
	var parent := get_parent()
	var colors: Array[Color] = [RED, RED_DARK, PLANK, ROOF, TRIM]
	for k in 6:
		var a := TAU * k / 6.0
		var at := center() + Vector3(cos(a), 0, sin(a)) * 2.5 + Vector3(0, 2.0 + k % 3, 0)
		FxBits.shatter(parent, at, colors, 2.2, position.y)
		FxBits.dust(parent, at, 8, 2.5, Color(0.55, 0.45, 0.35))
	Sfx.play(self, "wood_break", center() + Vector3(0, 2.0, 0), 0.0, 0.05)
	_rebuild()


func _local(v: Vector3) -> Vector3:
	var d := Vector2(dir)
	var side := Vector2(-d.y, d.x)
	var p := side * v.x + d * v.z
	return Vector3(p.x, v.y, p.y) * block_size


func _rebuild() -> void:
	if _view:
		_view.queue_free()
	if _body:
		_body.queue_free()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var box := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
		var p := _local(a)
		var q := _local(b)
		TreePlanter.add_box(verts, normals, colors, indices, Vector3(minf(p.x, q.x), p.y, minf(p.z, q.z)),
			Vector3(maxf(p.x, q.x), q.y, maxf(p.z, q.z)), color, bottom)
	if wrecked:
		_build_ruin(box)
	else:
		_build_whole(box)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/terrain.gdshader")
	mesh.surface_set_material(0, material)
	_view = MeshInstance3D.new()
	_view.mesh = mesh
	add_child(_view)
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for k in indices.size():
		faces[k] = verts[indices[k]]
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)


## Plank walls: vertical boards in two shades, up to a height (per board, for the ruin's broken tops).
func _wall(box: Callable, a: Vector2, b: Vector2, top: Callable, skip := Vector2(INF, -INF)) -> void:
	var length := a.distance_to(b)
	var step := (b - a) / length
	var k := 0.0
	var i := 0
	while k < length - 0.01:
		var piece := minf(1.0, length - k)
		var p := a + step * k
		var q := a + step * (k + piece)
		var mid := k + piece * 0.5
		var h: float = top.call(i, mid)
		if h > 0.0 and not (mid > skip.x and mid < skip.y):
			var t := Vector2(-step.y, step.x) * 0.5  # thickness, inwards
			box.call(Vector3(minf(p.x, q.x + t.x), 0, minf(p.y, q.y + t.y)), Vector3(maxf(p.x, q.x + t.x), h, maxf(p.y, q.y + t.y)),
				RED if i % 2 == 0 else RED_DARK)
		k += piece
		i += 1


func _build_whole(box: Callable) -> void:
	var w := WIDTH * 0.5
	var full := func(_i: int, _k: float) -> float: return WALL
	# the walls (front with the door left out, filled below by the doors)
	_wall(box, Vector2(-w, 0), Vector2(w, 0), full)
	_wall(box, Vector2(w, DEPTH), Vector2(-w, DEPTH), full)
	_wall(box, Vector2(-w, DEPTH), Vector2(-w, 0), full)
	_wall(box, Vector2(w, 0), Vector2(w, DEPTH), full)
	# white corner posts and a foundation of stone
	for c: Vector2 in [Vector2(-w, 0), Vector2(w, 0), Vector2(-w, DEPTH), Vector2(w, DEPTH)]:
		box.call(Vector3(c.x - 0.35, 0, c.y - 0.35), Vector3(c.x + 0.35, WALL, c.y + 0.35), TRIM)
	box.call(Vector3(-w - 0.2, 0, -0.2), Vector3(w + 0.2, 0.6, DEPTH + 0.2), HouseMesher.STONE)
	# the big double door with crossed braces and a white frame
	box.call(Vector3(-3.4, 0, -0.25), Vector3(3.4, 7.4, -0.05), TRIM)
	for k: float in [-1.0, 1.0]:
		var x0 := minf(0.0, k * 3.0)
		var x1 := maxf(0.0, k * 3.0)
		box.call(Vector3(x0 + 0.05, 0, -0.35), Vector3(x1 - 0.05, 7.0, -0.25), PLANK.darkened(0.1))
		box.call(Vector3(x0 + 0.1, 0.2, -0.45), Vector3(x1 - 0.1, 0.7, -0.35), TRIM)
		box.call(Vector3(x0 + 0.1, 6.3, -0.45), Vector3(x1 - 0.1, 6.8, -0.35), TRIM)
		box.call(Vector3(x0 + 0.1, 3.3, -0.45), Vector3(x1 - 0.1, 3.8, -0.35), TRIM)
		# the diagonal brace as steps
		for s in 6:
			var f := float(s) / 6.0
			var bx := lerpf(x0 + 0.3, x1 - 0.8, f if k > 0 else 1.0 - f)
			box.call(Vector3(bx, 0.7 + f * 5.6, -0.45), Vector3(bx + 0.5, 1.3 + f * 5.6, -0.35), TRIM)
	# the loft door and small windows
	box.call(Vector3(-1.6, 11.0, -0.3), Vector3(1.6, 14.0, -0.1), TRIM)
	box.call(Vector3(-1.2, 11.3, -0.4), Vector3(1.2, 13.7, -0.25), PLANK.darkened(0.2))
	for z: float in [3.0, 8.0]:
		for k: float in [-1.0, 1.0]:
			box.call(Vector3(k * (w + 0.05) - 0.1, 5.0, z - 1.0), Vector3(k * (w + 0.05) + 0.1, 7.0, z + 1.0), TRIM)
			box.call(Vector3(k * (w + 0.1) - 0.1, 5.3, z - 0.7), Vector3(k * (w + 0.1) + 0.1, 6.7, z + 0.7), HouseMesher.WINDOW)
	# the gambrel roof: steep steps, then shallow ones up to the ridge; gables filled with planks
	_roof(box, 1.0)


## The roof in steps; keep: the share of steps left on (the ruin keeps a few).
func _roof(box: Callable, keep: float) -> void:
	var w := WIDTH * 0.5
	var inset := 0.0
	var y := WALL
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	for s in 10:
		var step_in := 0.45 if s < 5 else 1.15
		var half := w + 0.8 - inset
		if half <= 0.4:
			break
		# the gable under this step
		if keep >= 1.0:
			box.call(Vector3(-half + 0.8, y, 0), Vector3(half - 0.8, y + 1.0, 0.5), RED if s % 2 == 0 else RED_DARK)
			box.call(Vector3(-half + 0.8, y, DEPTH - 0.5), Vector3(half - 0.8, y + 1.0, DEPTH), RED if s % 2 == 0 else RED_DARK)
		for side: float in [-1.0, 1.0]:
			if keep < 1.0 and rng.randf() > keep:
				continue
			var x0 := side * half
			var x1 := side * (half - step_in - 0.6)
			box.call(Vector3(minf(x0, x1), y + 0.6, -0.7), Vector3(maxf(x0, x1), y + 1.2, DEPTH + 0.7),
				ROOF if s % 2 == 0 else ROOF.darkened(0.08), true)
		inset += step_in
		y += 1.0
	if keep >= 1.0:
		box.call(Vector3(-0.6, y + 0.2, -0.8), Vector3(0.6, y + 0.8, DEPTH + 0.8), ROOF.darkened(0.2), true)


func _build_ruin(box: Callable) -> void:
	var w := WIDTH * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed + 7
	var jagged := func(_i: int, _k: float) -> float: return rng.randf_range(2.0, 7.5) if rng.randf() < 0.8 else 0.0
	var tall := func(_i: int, _k: float) -> float: return rng.randf_range(5.0, WALL) if rng.randf() < 0.9 else 2.0
	_wall(box, Vector2(-w, 0), Vector2(w, 0), jagged, Vector2(w - 4.0, w + 4.0))
	_wall(box, Vector2(w, DEPTH), Vector2(-w, DEPTH), tall)
	_wall(box, Vector2(-w, DEPTH), Vector2(-w, 0), jagged)
	_wall(box, Vector2(w, 0), Vector2(w, DEPTH), tall)
	for c: Vector2 in [Vector2(-w, DEPTH), Vector2(w, DEPTH)]:
		box.call(Vector3(c.x - 0.35, 0, c.y - 0.35), Vector3(c.x + 0.35, WALL, c.y + 0.35), TRIM)
	box.call(Vector3(-w - 0.35, 0, -0.35), Vector3(-w + 0.35, 4.5, 0.35), TRIM)
	box.call(Vector3(-w - 0.2, 0, -0.2), Vector3(w + 0.2, 0.6, DEPTH + 0.2), HouseMesher.STONE)
	# what is left of the roof: a few beams at the back
	box.call(Vector3(-w, WALL - 0.4, DEPTH - 1.0), Vector3(w, WALL + 0.2, DEPTH - 0.3), PLANK.darkened(0.2))
	box.call(Vector3(-w + 1.0, WALL - 0.4, DEPTH * 0.5), Vector3(-w + 1.6, WALL + 0.2, DEPTH), PLANK.darkened(0.2))
	# the hole the worm came up through, in a ring of dug-up earth
	var mid := Vector2(0, DEPTH * 0.5)
	box.call(Vector3(mid.x - 3.0, 0.02, mid.y - 3.0), Vector3(mid.x + 3.0, 0.08, mid.y + 3.0), HOLE)
	for k in 14:
		var a := TAU * k / 14.0 + rng.randf() * 0.2
		var p := mid + Vector2(cos(a), sin(a)) * rng.randf_range(3.0, 4.2)
		var s := rng.randf_range(0.7, 1.4)
		box.call(Vector3(p.x - s, 0, p.y - s), Vector3(p.x + s, rng.randf_range(0.6, 1.8), p.y + s), SOIL if k % 2 == 0 else SOIL.darkened(0.12))
	# planks and red boards lying about
	for k in 16:
		var a := rng.randf() * TAU
		var p := mid + Vector2(cos(a), sin(a)) * rng.randf_range(4.5, 12.0)
		var along := rng.randf() < 0.5
		var size := Vector3(rng.randf_range(1.6, 3.2), 0.25, 0.5) if along else Vector3(0.5, 0.25, rng.randf_range(1.6, 3.2))
		var color := [RED, RED_DARK, PLANK, ROOF][k % 4] as Color
		box.call(Vector3(p.x - size.x * 0.5, 0, p.y - size.z * 0.5), Vector3(p.x + size.x * 0.5, size.y + (k % 3) * 0.25, p.y + size.z * 0.5), color)
