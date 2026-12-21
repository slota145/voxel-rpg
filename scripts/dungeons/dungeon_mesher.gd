class_name DungeonMesher
extends RefCounted
## The inside of a dungeon (DungeonLayout) as block meshes, one piece per room and per tunnel (so every piece
## is lit by its own few lanterns): floors, ragged rock walls in layers of two shades, the roof, stacks of crates,
## timber frames along the tunnels, rails, carts, lanterns, glowing veins and crystals, scaffolding and daylight at
## the end of the way out. Pure data (safe on worker threads); vertices in metres from the grid's corner.
## Colours with alpha HouseMesher.GLOW_ALPHA shine (terrain shader).

const GLOW := HouseMesher.GLOW_ALPHA
const IRON := Color(0.38, 0.39, 0.43)
const CRATE := Color(0.62, 0.45, 0.27)
const LAMP := Color(1.0, 0.78, 0.4, GLOW)
const DAYLIGHT := Color(1.0, 0.96, 0.82, GLOW)
## Height (blocks) of lanterns on posts and of the light they give.
const POST_HEIGHT := 6.0


## A piece: {"arrays": mesh arrays, "faces": collision triangles, "lights": light positions (m, from the grid's
## corner)}.
static func build(l: DungeonLayout) -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	var count := l.rooms.size() + l.tunnels.size()
	var owner := PackedInt32Array()
	owner.resize(l.size.x * l.size.y)
	owner.fill(-1)
	for z in l.size.y:
		for x in l.size.x:
			var c := Vector2i(x, z)
			if not l.is_open(c):
				continue
			var room := l.room_at(c)
			if room >= 0:
				owner[l.index(c)] = room
				continue
			for k in l.tunnels.size():
				if l.tunnels[k].has_point(c):
					owner[l.index(c)] = l.rooms.size() + k
					break
	var cells: Array = []
	var decos: Array = []
	for k in count:
		cells.append([])
		decos.append([])
	for z in l.size.y:
		for x in l.size.x:
			var o := owner[z * l.size.x + x]
			if o >= 0:
				cells[o].append(Vector2i(x, z))
	for d in l.decos:
		var o := owner[l.index(d.cell)] if l.inside(d.cell) else -1
		decos[maxi(o, 0)].append(d)
	for k in count:
		pieces.append(_piece(l, cells[k], decos[k], k == count - 1))
	return pieces


static func _piece(l: DungeonLayout, cells: Array, decos: Array, way_out: bool) -> Dictionary:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var bs := l.block_size
	var t := l.type
	var face := func(a: Vector3, b: Vector3, n: Vector3i, color: Color) -> void:
		TreePlanter._add_face(verts, normals, colors, indices, a * bs, b * bs, n, color)
	var box := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
		TreePlanter.add_box(verts, normals, colors, indices, a * bs, b * bs, color, bottom)
	for c: Vector2i in cells:
		var h := l.floor_at(c)
		var top := l.ceiling_at(c)
		var x := float(c.x)
		var z := float(c.y)
		var jitter := (float(TerrainGenerator.hash_of(c.x, c.y) % 1000) / 1000.0 - 0.5) * 0.08
		# the floor: darker along the walls; crates on top of their stacks
		var near_rock := 0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			if not l.is_open(c + d):
				near_rock += 1
		var ground: Color = (CRATE.darkened(0.15) if (c.x + c.y) % 3 == 0 else CRATE) if h > 0 \
			else _shade(t.floor_color, jitter).darkened(0.05 * near_rock)
		face.call(Vector3(x, h - 1, z), Vector3(x + 1, h, z + 1), Vector3i.UP, ground)
		face.call(Vector3(x, top, z), Vector3(x + 1, top + 1, z + 1), Vector3i.DOWN, _shade(t.rock_color, jitter).darkened(0.3))
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if not l.is_open(n):
				_rock_wall(face, l, n, -d, h, top)
				continue
			var nh := l.floor_at(n)
			if nh < h:
				# the side of a stack of crates, with a darker band in the middle
				face.call(Vector3(x, nh, z), Vector3(x + 1, h, z + 1), Vector3i(d.x, 0, d.y), CRATE.darkened(0.1))
			var ntop := l.ceiling_at(n)
			if ntop < top:
				_rock_wall(face, l, n, -d, ntop, top)
	var lights: Array[Vector3] = []
	var solid_decos: Array = []
	var loose_decos: Array = []
	for d: DungeonLayout.Deco in decos:
		if d.kind in ["lantern", "support", "cart"]:
			solid_decos.append(d)
		else:
			loose_decos.append(d)
	for d: DungeonLayout.Deco in solid_decos:
		_deco(box, l, d, lights)
	if way_out:
		# daylight at the end of the way out
		var end := Vector2(l.exit_cell.x - DungeonLayout.TUNNEL_WIDTH / 2, l.exit_cell.y + 2)
		box.call(Vector3(end.x, 0, end.y - 0.1), Vector3(end.x + DungeonLayout.TUNNEL_WIDTH, DungeonLayout.TUNNEL_CEILING, end.y), DAYLIGHT)
		lights.append(Vector3(l.exit_cell.x, 4.0, l.exit_cell.y + 1.0) * bs)
	var solid := indices.size()
	for d: DungeonLayout.Deco in loose_decos:
		_deco(box, l, d, lights)
	if verts.is_empty():
		return {"arrays": [], "faces": PackedVector3Array(), "lights": lights}
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var faces := PackedVector3Array()
	faces.resize(solid)
	for k in solid:
		faces[k] = verts[indices[k]]
	return {"arrays": arrays, "faces": faces, "lights": lights}


static func _shade(color: Color, j: float) -> Color:
	return Color(color.r + j, color.g + j, color.b + j)


## A rock wall on the side of a rock cell facing n, from y0 to y1 (blocks), in layers of two shades.
static func _rock_wall(face: Callable, l: DungeonLayout, rock: Vector2i, n: Vector2i, y0: int, y1: int) -> void:
	var t := l.type
	var y := y0
	while y < y1:
		var top := mini(y + 2, y1)
		var band := y / 2
		var k := TerrainGenerator.hash_of(rock.x * 31 + band, rock.y * 17 - band)
		var color := t.rock_alt_color if (band + (k % 3)) % 3 == 0 else t.rock_color
		color = _shade(color, (float(k % 1000) / 1000.0 - 0.5) * 0.07)
		if y < 2:
			color = color.darkened(0.12)
		face.call(Vector3(rock.x, y, rock.y), Vector3(rock.x + 1, top, rock.y + 1), Vector3i(n.x, 0, n.y), color)
		y = top


## A box given across (x), up (y) and along (z: along dir) from a point, turned by dir.
static func _turned(box: Callable, at: Vector2, dir: Vector2i, a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
	var d := Vector2(dir)
	var side := Vector2(-d.y, d.x)
	var p := at + side * a.x + d * a.z
	var q := at + side * b.x + d * b.z
	box.call(Vector3(minf(p.x, q.x), a.y, minf(p.y, q.y)), Vector3(maxf(p.x, q.x), b.y, maxf(p.y, q.y)), color, bottom)


static func _deco(box: Callable, l: DungeonLayout, d: DungeonLayout.Deco, lights: Array[Vector3]) -> void:
	var bs := l.block_size
	var timber := l.type.timber_color
	var center := Vector2(d.cell) + Vector2(0.5, 0.5)
	# rails, frames and carts sit on the line between cells (the middle of a tunnel six cells wide)
	var line := Vector2(d.cell) + (Vector2(0.5, 0) if d.dir.x != 0 else Vector2(0, 0.5))
	var t := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
		_turned(box, line, d.dir, a, b, color, bottom)
	match d.kind:
		"lantern":
			if d.height > 0.0:
				# hanging from a tunnel's beam
				var y := float(DungeonLayout.TUNNEL_CEILING)
				box.call(Vector3(center.x - 0.06, y - 2.0, center.y - 0.06), Vector3(center.x + 0.06, y, center.y + 0.06), IRON)
				box.call(Vector3(center.x - 0.4, y - 3.0, center.y - 0.4), Vector3(center.x + 0.4, y - 2.1, center.y + 0.4), LAMP, true)
				box.call(Vector3(center.x - 0.5, y - 2.1, center.y - 0.5), Vector3(center.x + 0.5, y - 1.9, center.y + 0.5), timber)
				lights.append(Vector3(center.x, y - 2.6, center.y) * bs)
			else:
				box.call(Vector3(center.x - 0.2, 0, center.y - 0.2), Vector3(center.x + 0.2, POST_HEIGHT, center.y + 0.2), timber)
				box.call(Vector3(center.x - 0.45, POST_HEIGHT, center.y - 0.45), Vector3(center.x + 0.45, POST_HEIGHT + 1.0, center.y + 0.45), LAMP, true)
				box.call(Vector3(center.x - 0.55, POST_HEIGHT + 1.0, center.y - 0.55), Vector3(center.x + 0.55, POST_HEIGHT + 1.3, center.y + 0.55), timber)
				lights.append(Vector3(center.x, POST_HEIGHT + 0.5, center.y) * bs)
		"support":
			var half := DungeonLayout.TUNNEL_WIDTH / 2.0
			var top := float(DungeonLayout.TUNNEL_CEILING)
			for k: float in [-1.0, 1.0]:
				t.call(Vector3(k * (half - 0.4) - 0.4, 0, -0.4), Vector3(k * (half - 0.4) + 0.4, top, 0.4), timber)
			t.call(Vector3(-half, top - 1.0, -0.45), Vector3(half, top, 0.45), timber.darkened(0.12))
			for k: float in [-1.0, 1.0]:
				t.call(Vector3(k * (half - 1.3) - 0.3, top - 1.8, -0.3), Vector3(k * (half - 1.3) + 0.3, top - 1.0, 0.3), timber.darkened(0.2))
		"rails":
			var length := float(d.length)
			t.call(Vector3(-0.95, 0, 0), Vector3(-0.7, 0.25, length), IRON)
			t.call(Vector3(0.7, 0, 0), Vector3(0.95, 0.25, length), IRON)
			var k := 0.6
			while k < length:
				t.call(Vector3(-1.4, 0, k - 0.3), Vector3(1.4, 0.12, k + 0.3), timber.darkened(0.25))
				k += 1.6
		"cart":
			for w: Vector2 in [Vector2(-1.2, -1.0), Vector2(1.2, -1.0), Vector2(-1.2, 1.0), Vector2(1.2, 1.0)]:
				t.call(Vector3(w.x - 0.15, 0.1, w.y - 0.45), Vector3(w.x + 0.15, 1.0, w.y + 0.45), Color(0.16, 0.14, 0.13))
			t.call(Vector3(-1.1, 0.7, -1.5), Vector3(1.1, 2.3, 1.5), timber)
			t.call(Vector3(-1.15, 0.9, -1.55), Vector3(1.15, 1.15, 1.55), IRON)
			t.call(Vector3(-1.15, 1.9, -1.55), Vector3(1.15, 2.15, 1.55), IRON)
			t.call(Vector3(-0.9, 2.3, -1.3), Vector3(0.9, 2.8, 1.3), l.type.rock_alt_color)
			var glow := l.type.vein_colors[0] if not l.type.vein_colors.is_empty() else Color(1, 0.6, 0.2)
			t.call(Vector3(-0.5, 2.7, -0.6), Vector3(0.1, 3.1, 0.0), Color(glow, GLOW))
			t.call(Vector3(0.2, 2.7, 0.4), Vector3(0.6, 3.0, 0.8), Color(glow, GLOW))
		"vein":
			# glowing ore sticking out of the wall the vein faces
			var wall := center + Vector2(d.dir) * 0.5
			var side := Vector2(-d.dir.y, d.dir.x)
			var glow := Color(d.color, GLOW)
			var ore := l.type.rock_alt_color.darkened(0.15)
			for k in 4:
				var off := side * (float(k) - 1.5) * 0.45
				var lift := d.height + sin(float(k) * 2.3) * 0.6
				var reach := 0.25 + 0.15 * float(k % 2)
				var p := wall + off - Vector2(d.dir) * reach
				var q := wall + off + side * 0.4
				box.call(Vector3(minf(p.x, q.x), lift, minf(p.y, q.y)), Vector3(maxf(p.x, q.x), lift + 0.45, maxf(p.y, q.y)),
					glow if k % 2 == 0 else ore, true)
		"crystal":
			var glow := Color(d.color, GLOW)
			var base := center + Vector2(d.dir) * 0.2
			for k in 3:
				var off := Vector2(cos(k * 2.1), sin(k * 2.1)) * 0.3
				var hgt := 1.2 + float(k) * 0.5
				box.call(Vector3(base.x + off.x - 0.15, 0, base.y + off.y - 0.15), Vector3(base.x + off.x + 0.15, hgt, base.y + off.y + 0.15), glow)
		"scaffold":
			# along the wall (dir points into the rock): posts, a deck high up, a rail and a ladder
			var wall := center + Vector2(d.dir) * 0.5
			var side := Vector2i(-d.dir.y, d.dir.x)
			var half := float(d.length) / 2.0
			for k in range(0, int(d.length) + 1, 3):
				var along := -half + k
				for out: float in [0.3, 2.6]:
					_post(box, wall, d.dir, side, along, out, 7.4, timber)
			_deck(box, wall, d.dir, side, -half, half, 0.0, 3.0, 6.0, 6.5, timber.lightened(0.08))
			_deck(box, wall, d.dir, side, -half, half, 2.7, 2.9, 7.6, 7.9, timber)
			for r in 6:
				_deck(box, wall, d.dir, side, -half - 0.1, -half + 1.1, 3.0, 3.15, 0.8 + r * 1.0, 1.0 + r * 1.0, timber.darkened(0.2))


## A post of scaffolding: `along` the wall, `out` from it, up to a height.
static func _post(box: Callable, wall: Vector2, into: Vector2i, side: Vector2i, along: float, out: float, height: float, color: Color) -> void:
	var p := wall + Vector2(side) * along - Vector2(into) * out
	box.call(Vector3(p.x - 0.18, 0, p.y - 0.18), Vector3(p.x + 0.18, height, p.y + 0.18), color)


## A flat box along a wall between two distances along it and two distances out of it, between two heights.
static func _deck(box: Callable, wall: Vector2, into: Vector2i, side: Vector2i, a0: float, a1: float, o0: float, o1: float,
		y0: float, y1: float, color: Color) -> void:
	var p := wall + Vector2(side) * a0 - Vector2(into) * o0
	var q := wall + Vector2(side) * a1 - Vector2(into) * o1
	box.call(Vector3(minf(p.x, q.x), y0, minf(p.y, q.y)), Vector3(maxf(p.x, q.x), y1, maxf(p.y, q.y)), color, true)
