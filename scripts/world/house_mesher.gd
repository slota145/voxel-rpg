class_name HouseMesher
extends RefCounted
## Village houses and the small things around them as block meshes (pure data, safe on worker threads).
## Houses: a stone foundation, walls with a dark timber frame, a stepped roof with a ridge beam along the
## longer side, a framed door with a step, windows with frames, shutters and flower boxes, a chimney.
## Townhouses have a stone ground floor and an overhanging upper storey; halls are long with a wide door.
## Props: a well, a market stall, street lamps, barrels, crates, garden fences; by a mine its timber-framed tunnel,
## rails, a cart, a crane and a pile of ore; on a farm fences with a gate, haystacks, a cart, scarecrows and
## a wheel. Everything is solid (collides) except crops in the fields (add_crops).
## Colours with alpha GLOW_ALPHA shine (lamps), see the terrain shader.

const DOOR := Color(0.42, 0.27, 0.16)
const WINDOW := Color(0.2, 0.3, 0.46)
const FRAME := Color(0.92, 0.88, 0.8)
const TIMBER := Color(0.33, 0.22, 0.14)
const CHIMNEY := Color(0.55, 0.47, 0.42)
const STONE := Color(0.62, 0.6, 0.58)
const WOOD := Color(0.6, 0.42, 0.24)
const WATER := Color(0.22, 0.45, 0.75)
const FLOWERS: Array[Color] = [Color(0.95, 0.3, 0.35), Color(1.0, 0.85, 0.3), Color(0.85, 0.45, 0.95), Color(1, 1, 1)]
## Alpha that marks glowing colours for the terrain shader.
const GLOW_ALPHA := 0.02
const LAMP_LIGHT := Color(1.0, 0.85, 0.45, GLOW_ALPHA)
const IRON := Color(0.42, 0.43, 0.47)
const DARK := Color(0.03, 0.025, 0.02)
const ORE := Color(0.5, 0.48, 0.47)
const ORE_GLOW := Color(1.0, 0.55, 0.15, GLOW_ALPHA)
const HAY := Color(0.86, 0.72, 0.38)
const SOIL := Color(0.4, 0.28, 0.18)
const CABBAGE := Color(0.42, 0.68, 0.3)
const PUMPKIN := Color(0.92, 0.52, 0.16)
const GRAVE_STONE := Color(0.6, 0.6, 0.62)
const SLATE := Color(0.27, 0.28, 0.32)
const BONE := Color(0.88, 0.85, 0.76)
const MOSS := Color(0.34, 0.48, 0.3)
const DEAD_WOOD := Color(0.3, 0.26, 0.24)
const GHOST_GLOW := Color(0.5, 1.0, 0.75, GLOW_ALPHA)
## How far details stick out of a wall (blocks).
const RELIEF := 0.15


## Houses whose footprint starts inside a rectangle of columns (each house is built by one chunk only).
static func houses_in(gen: TerrainGenerator, rect: Rect2i) -> Array[RegionPlaces.House]:
	var result: Array[RegionPlaces.House] = []
	var center := rect.get_center()
	for s in gen.places.sites_around(gen, center):
		for house in s.houses:
			if rect.has_point(house.rect.position):
				result.append(house)
	return result


## Props standing in a rectangle of columns.
static func props_in(gen: TerrainGenerator, rect: Rect2i) -> Array[RegionPlaces.Prop]:
	var result: Array[RegionPlaces.Prop] = []
	for s in gen.places.sites_around(gen, rect.get_center()):
		for prop in s.props:
			if rect.has_point(prop.column):
				result.append(prop)
	return result


## Adds houses to mesh arrays; origin: the chunk's first column (vertices are relative to it).
static func add_houses(houses: Array[RegionPlaces.House], origin: Vector2i, bs: float, foundation: Color,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var box := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
		TreePlanter.add_box(verts, normals, colors, indices, a * bs, b * bs, color, bottom)
	for house in houses:
		var r := house.rect
		var x0 := float(r.position.x - origin.x)
		var z0 := float(r.position.y - origin.y)
		var x1 := x0 + r.size.x
		var z1 := z0 + r.size.y
		var floor_y := float(house.floor_height)
		var ground_top := floor_y + 1
		var wall_top := ground_top + house.wall_height
		box.call(Vector3(x0 - 0.5, floor_y - 3, z0 - 0.5), Vector3(x1 + 0.5, ground_top, z1 + 0.5), foundation)
		var storey_top := wall_top
		var upper := 0.0  # overhang of the upper storey
		if house.kind == RegionPlaces.TOWNHOUSE:
			storey_top = ground_top + 5
			upper = 0.5
			box.call(Vector3(x0, ground_top, z0), Vector3(x1, storey_top, z1), STONE.lerp(house.wall, 0.25))
			box.call(Vector3(x0 - upper, storey_top, z0 - upper), Vector3(x1 + upper, wall_top, z1 + upper), house.wall, true)
			# the floor beam under the overhang
			box.call(Vector3(x0 - upper - 0.1, storey_top - 0.4, z0 - upper - 0.1),
				Vector3(x1 + upper + 0.1, storey_top + 0.4, z1 + upper + 0.1), TIMBER, true)
		else:
			box.call(Vector3(x0, ground_top, z0), Vector3(x1, wall_top, z1), house.wall)
		_frame(box, x0 - upper, z0 - upper, x1 + upper, z1 + upper, storey_top if upper > 0.0 else ground_top, wall_top)
		_roof(box, house, x0 - upper, z0 - upper, x1 + upper, z1 + upper, wall_top)
		_openings(box, house, x0, z0, x1, z1, ground_top, storey_top, wall_top, upper)


## Dark beams: corner posts, a sill and a top band, and posts along long walls (half-timbering).
static func _frame(box: Callable, x0: float, z0: float, x1: float, z1: float, bottom: float, top: float) -> void:
	var e := RELIEF
	for corner: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		box.call(Vector3(corner.x - 0.5 - e, bottom, corner.y - 0.5 - e), Vector3(corner.x + 0.5 + e, top, corner.y + 0.5 + e), TIMBER)
	box.call(Vector3(x0 - e, top - 0.7, z0 - e), Vector3(x1 + e, top, z1 + e), TIMBER)
	# posts along the walls, about every 4 blocks
	for side in 2:
		var length := (x1 - x0) if side == 0 else (z1 - z0)
		var posts := int(length / 4.0)
		for i in range(1, posts):
			var at := (x0 if side == 0 else z0) + length * i / posts
			if side == 0:
				box.call(Vector3(at - 0.3, bottom, z0 - e), Vector3(at + 0.3, top, z0 + 0.01), TIMBER)
				box.call(Vector3(at - 0.3, bottom, z1 - 0.01), Vector3(at + 0.3, top, z1 + e), TIMBER)
			else:
				box.call(Vector3(x0 - e, bottom, at - 0.3), Vector3(x0 + 0.01, top, at + 0.3), TIMBER)
				box.call(Vector3(x1 - 0.01, bottom, at - 0.3), Vector3(x1 + e, top, at + 0.3), TIMBER)


## Layers stepping in along the shorter side, overhanging by one block, with a dark ridge beam on top.
static func _roof(box: Callable, house: RegionPlaces.House, x0: float, z0: float, x1: float, z1: float, wall_top: float) -> void:
	var along_x := (x1 - x0) >= (z1 - z0)
	var short := minf(x1 - x0, z1 - z0)
	var layer := 0
	while short + 2 - layer * 2 > 0:
		var inset := layer - 1.0
		var a := Vector3(x0 - 1, wall_top + layer, z0 + inset) if along_x else Vector3(x0 + inset, wall_top + layer, z0 - 1)
		var b := Vector3(x1 + 1, wall_top + layer + 1, z1 - inset) if along_x else Vector3(x1 - inset, wall_top + layer + 1, z1 + 1)
		var shade: Color = house.roof if layer % 2 == 0 else house.roof.darkened(0.14)
		box.call(a, b, shade, layer == 0)
		layer += 1
	var ridge_y := wall_top + layer
	var mid := (z0 + z1) / 2.0 if along_x else (x0 + x1) / 2.0
	if along_x:
		box.call(Vector3(x0 - 1.2, ridge_y - 0.6, mid - 0.6), Vector3(x1 + 1.2, ridge_y + 0.3, mid + 0.6), house.roof.darkened(0.35))
	else:
		box.call(Vector3(mid - 0.6, ridge_y - 0.6, z0 - 1.2), Vector3(mid + 0.6, ridge_y + 0.3, z1 + 1.2), house.roof.darkened(0.35))
	if house.chimney:
		var cx := x0 + 2.0 if along_x else x1 - 3.0
		var cz := z1 - 3.0 if along_x else z0 + 2.0
		var top := wall_top + short / 2 + 3
		box.call(Vector3(cx, wall_top, cz), Vector3(cx + 1.4, top, cz + 1.4), CHIMNEY)
		box.call(Vector3(cx - 0.2, top, cz - 0.2), Vector3(cx + 1.6, top + 0.5, cz + 1.6), CHIMNEY.darkened(0.25))


## The door (towards the street) with a frame, a step and maybe a little roof; windows with frames, shutters
## and flower boxes on every wall, on both storeys of a townhouse.
static func _openings(box: Callable, house: RegionPlaces.House, x0: float, z0: float, x1: float, z1: float,
		ground_top: float, storey_top: float, wall_top: float, upper: float) -> void:
	var r := house.rect
	var mid := Vector2((x0 + x1) / 2.0, (z0 + z1) / 2.0)
	var wide := house.kind == RegionPlaces.HALL
	for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var is_door := side == house.door
		var length := float(r.size.y if side.x != 0 else r.size.x)
		var floors: Array[float] = [ground_top]
		if house.kind == RegionPlaces.TOWNHOUSE:
			floors.append(storey_top)
		for level in floors.size():
			var base := floors[level]
			var lift := upper if level > 0 else 0.0
			var spots: Array[float] = []
			if is_door and level == 0:
				spots = [0.0]
			elif length >= 9:
				spots = [-length / 4.0, length / 4.0]
			else:
				spots = [0.0]
			for offset in spots:
				var door := is_door and level == 0
				var w := (3.0 if wide else 2.0) if door else 1.6
				var y0 := base if door else base + 2.0
				var y1 := base + (5.0 if wide else 4.2) if door else base + 4.0
				_on_wall(box, side, x0 - lift, z0 - lift, x1 + lift, z1 + lift, mid, offset, w + 0.8, y0 - (0.0 if door else 0.4),
					y1 + 0.4, RELIEF, TIMBER if door else FRAME)
				_on_wall(box, side, x0 - lift, z0 - lift, x1 + lift, z1 + lift, mid, offset, w, y0, y1, RELIEF * 2.0, DOOR if door else WINDOW)
				if door:
					# a stone step and, now and then, a little roof over the door
					_on_wall(box, side, x0, z0, x1, z1, mid, offset, w + 1.0, base - 1.0, base, 1.2, STONE)
					if house.chimney or wide:
						_on_wall(box, side, x0, z0, x1, z1, mid, offset, w + 1.6, y1 + 0.5, y1 + 1.0, 1.4, house.roof)
				else:
					for s in [-1.0, 1.0]:
						_on_wall(box, side, x0 - lift, z0 - lift, x1 + lift, z1 + lift, mid, offset + s * (w / 2.0 + 0.55), 0.7,
							y0, y1, RELIEF * 1.5, house.shutters)
					if house.flowers:
						_on_wall(box, side, x0 - lift, z0 - lift, x1 + lift, z1 + lift, mid, offset, w + 0.4, y0 - 0.9, y0 - 0.3, 0.7, WOOD)
						var bloom: Color = FLOWERS[(r.position.x + r.position.y + int(offset)) % FLOWERS.size()]
						for f in 3:
							_on_wall(box, side, x0 - lift, z0 - lift, x1 + lift, z1 + lift, mid, offset + (f - 1) * w / 3.0, 0.35,
								y0 - 0.3, y0 + 0.1, 0.55, bloom if f != 1 else Color(0.35, 0.65, 0.3))


## A box on the outside of a wall: centred `offset` along it, `width` wide, from y0 to y1, sticking out `out`.
static func _on_wall(box: Callable, side: Vector2i, x0: float, z0: float, x1: float, z1: float, mid: Vector2,
		offset: float, width: float, y0: float, y1: float, out: float, color: Color) -> void:
	if side.x != 0:
		var x := x1 if side.x > 0 else x0
		var near := x - 0.01 * side.x
		var far := x + out * side.x
		box.call(Vector3(minf(near, far), y0, mid.y + offset - width / 2.0), Vector3(maxf(near, far), y1, mid.y + offset + width / 2.0), color)
	else:
		var z := z1 if side.y > 0 else z0
		var near := z - 0.01 * side.y
		var far := z + out * side.y
		box.call(Vector3(mid.x + offset - width / 2.0, y0, minf(near, far)), Vector3(mid.x + offset + width / 2.0, y1, maxf(near, far)), color)


## Adds the small things of villages; origin: the chunk's first column.
static func add_props(props: Array[RegionPlaces.Prop], origin: Vector2i, bs: float,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var box := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
		TreePlanter.add_box(verts, normals, colors, indices, a * bs, b * bs, color, bottom)
	for prop in props:
		var x := float(prop.column.x - origin.x) + 0.5
		var z := float(prop.column.y - origin.y) + 0.5
		var y := float(prop.height + 1)
		match prop.kind:
			"well":
				box.call(Vector3(x - 2, y, z - 2), Vector3(x + 2, y + 2, z + 2), STONE)
				box.call(Vector3(x - 1.4, y + 1.6, z - 1.4), Vector3(x + 1.4, y + 1.8, z + 1.4), WATER)
				for s in [-1.0, 1.0]:
					box.call(Vector3(x + s * 1.8 - 0.25, y + 2, z - 0.25), Vector3(x + s * 1.8 + 0.25, y + 6, z + 0.25), WOOD)
				box.call(Vector3(x - 2.1, y + 5.4, z - 0.2), Vector3(x + 2.1, y + 5.8, z + 0.2), TIMBER)
				box.call(Vector3(x - 2.5, y + 6, z - 1.6), Vector3(x + 2.5, y + 6.6, z + 1.6), Color(0.7, 0.3, 0.22), true)
				box.call(Vector3(x - 0.3, y + 3.4, z - 0.3), Vector3(x + 0.3, y + 4.2, z + 0.3), WOOD.darkened(0.2))
			"lamp":
				box.call(Vector3(x - 0.2, y, z - 0.2), Vector3(x + 0.2, y + 6, z + 0.2), TIMBER)
				box.call(Vector3(x - 0.45, y + 6, z - 0.45), Vector3(x + 0.45, y + 7, z + 0.45), LAMP_LIGHT, true)
				box.call(Vector3(x - 0.55, y + 7, z - 0.55), Vector3(x + 0.55, y + 7.3, z + 0.55), TIMBER)
			"barrel":
				box.call(Vector3(x - 0.6, y, z - 0.6), Vector3(x + 0.6, y + 1.6, z + 0.6), WOOD)
				box.call(Vector3(x - 0.65, y + 0.3, z - 0.65), Vector3(x + 0.65, y + 0.45, z + 0.65), TIMBER)
				box.call(Vector3(x - 0.65, y + 1.15, z - 0.65), Vector3(x + 0.65, y + 1.3, z + 0.65), TIMBER)
			"crate":
				box.call(Vector3(x - 0.6, y, z - 0.6), Vector3(x + 0.6, y + 1.2, z + 0.6), WOOD.lightened(0.15))
				box.call(Vector3(x - 0.65, y, z - 0.65), Vector3(x + 0.65, y + 0.2, z + 0.65), WOOD.darkened(0.2))
				box.call(Vector3(x - 0.65, y + 1.0, z - 0.65), Vector3(x + 0.65, y + 1.2, z + 0.65), WOOD.darkened(0.2))
			"stall":
				for c: Vector2 in [Vector2(-2, -1.5), Vector2(2, -1.5), Vector2(-2, 1.5), Vector2(2, 1.5)]:
					box.call(Vector3(x + c.x - 0.2, y, z + c.y - 0.2), Vector3(x + c.x + 0.2, y + 5, z + c.y + 0.2), WOOD)
				box.call(Vector3(x - 2.2, y + 1.8, z - 1.7), Vector3(x + 2.2, y + 2.3, z + 1.7), WOOD.lightened(0.1))
				for i in 6:
					var stripe := prop.color if i % 2 == 0 else Color(0.97, 0.95, 0.9)
					box.call(Vector3(x - 2.6 + i * 0.87, y + 5, z - 2.2), Vector3(x - 2.6 + (i + 1) * 0.87, y + 5.5, z + 2.2), stripe, true)
				for i in 3:
					box.call(Vector3(x - 1.5 + i, y + 2.3, z - 0.4), Vector3(x - 0.9 + i, y + 2.8, z + 0.2), FLOWERS[i])
			"mine_entrance", "rails", "cart", "crane", "ore_pile":
				_mine_prop(box, prop, x, z, float(prop.height))
			"hay", "farm_cart", "scarecrow", "wheel":
				_farm_prop(box, prop, x, z, float(prop.height))
			"field_fence":
				_field_fence(box, prop, origin)
			"graveyard_wall":
				_graveyard_wall(box, prop, origin)
			"crypt", "grave", "dead_tree", "grave_lamp":
				_graveyard_prop(box, prop, x, z, float(prop.height))
			"fence":
				var rx0 := float(prop.rect.position.x - origin.x)
				var rz0 := float(prop.rect.position.y - origin.y)
				var rx1 := rx0 + prop.rect.size.x
				var rz1 := rz0 + prop.rect.size.y
				var cx := float(prop.rect.size.x)
				var cz := float(prop.rect.size.y)
				for i in range(0, int(cx) + 1, 2):
					for zz: float in [rz0, rz1]:
						box.call(Vector3(rx0 + i - 0.15, y, zz - 0.15), Vector3(rx0 + i + 0.15, y + 2, zz + 0.15), WOOD)
				for i in range(0, int(cz) + 1, 2):
					for xx: float in [rx0, rx1]:
						box.call(Vector3(xx - 0.15, y, rz0 + i - 0.15), Vector3(xx + 0.15, y + 2, rz0 + i + 0.15), WOOD)
				for rail: float in [0.8, 1.6]:
					box.call(Vector3(rx0, y + rail, rz0 - 0.08), Vector3(rx1, y + rail + 0.2, rz0 + 0.08), WOOD.lightened(0.1))
					box.call(Vector3(rx0, y + rail, rz1 - 0.08), Vector3(rx1, y + rail + 0.2, rz1 + 0.08), WOOD.lightened(0.1))
					box.call(Vector3(rx0 - 0.08, y + rail, rz0), Vector3(rx0 + 0.08, y + rail + 0.2, rz1), WOOD.lightened(0.1))
					box.call(Vector3(rx1 - 0.08, y + rail, rz0), Vector3(rx1 + 0.08, y + rail + 0.2, rz1), WOOD.lightened(0.1))


## A box given across (x), up (y) and forward (z: into the hill) from a column's centre, turned by dir.
static func _turned(box: Callable, x: float, z: float, dir: Vector2i, a: Vector3, b: Vector3, color: Color,
		bottom := false) -> void:
	var d := Vector2(dir)
	var side := Vector2(-d.y, d.x)
	var p := Vector2(x, z) + side * a.x + d * a.z
	var q := Vector2(x, z) + side * b.x + d * b.z
	box.call(Vector3(minf(p.x, q.x), a.y, minf(p.y, q.y)), Vector3(maxf(p.x, q.x), b.y, maxf(p.y, q.y)), color, bottom)


## The things of a mine's yard. The entrance stands on the first column of the hill: its rock face is half a
## block in front of it (forward -0.5).
static func _mine_prop(box: Callable, prop: RegionPlaces.Prop, x: float, z: float, g: float) -> void:
	var t := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
		_turned(box, x, z, prop.dir, a + Vector3(0, g, 0), b + Vector3(0, g, 0), color, bottom)
	match prop.kind:
		"mine_entrance":
			# the dark mouth of the tunnel with a dim rim, as if it went deep in
			t.call(Vector3(-2.6, 0, -0.56), Vector3(2.6, 6.5, -0.5), DARK)
			t.call(Vector3(-2.6, 0, -0.6), Vector3(-2.0, 6.5, -0.56), Color(0.13, 0.1, 0.08))
			t.call(Vector3(2.0, 0, -0.6), Vector3(2.6, 6.5, -0.56), Color(0.13, 0.1, 0.08))
			t.call(Vector3(-2.6, 5.9, -0.6), Vector3(2.6, 6.5, -0.56), Color(0.13, 0.1, 0.08))
			# timber frame: posts, a lintel, corner braces, a plank roof and a sign with crossed picks
			for k: float in [-1.0, 1.0]:
				t.call(Vector3(k * 3.0 - 0.4, 0, -1.4), Vector3(k * 3.0 + 0.4, 7, -0.5), TIMBER)
				t.call(Vector3(k * 2.2 - 0.4, 5.5, -1.3), Vector3(k * 2.2 + 0.4, 6.5, -0.5), TIMBER.darkened(0.15))
				# lanterns on arms
				t.call(Vector3(k * 3.0 - 0.15, 5.6, -2.2), Vector3(k * 3.0 + 0.15, 5.8, -1.4), IRON)
				t.call(Vector3(k * 3.0 - 0.35, 4.6, -2.45), Vector3(k * 3.0 + 0.35, 5.5, -1.95), LAMP_LIGHT, true)
				t.call(Vector3(k * 3.0 - 0.45, 5.5, -2.55), Vector3(k * 3.0 + 0.45, 5.7, -1.85), TIMBER)
			t.call(Vector3(-3.9, 6.5, -1.5), Vector3(3.9, 7.5, -0.5), TIMBER.darkened(0.1))
			t.call(Vector3(-4.4, 7.5, -2.6), Vector3(4.4, 8.0, -0.4), WOOD, true)
			t.call(Vector3(-1.8, 8.0, -1.0), Vector3(1.8, 9.6, -0.8), WOOD.lightened(0.12))
			t.call(Vector3(-1.1, 8.3, -1.1), Vector3(1.1, 8.6, -1.0), IRON)
			t.call(Vector3(-0.15, 8.2, -1.1), Vector3(0.15, 9.4, -1.0), IRON)
		"rails":
			var length := float(prop.rect.size.x)
			t.call(Vector3(-0.95, 0, -length), Vector3(-0.65, 0.3, 0.45), IRON)
			t.call(Vector3(0.65, 0, -length), Vector3(0.95, 0.3, 0.45), IRON)
			var k := 0.2
			while k > -length:
				t.call(Vector3(-1.4, 0, k - 0.3), Vector3(1.4, 0.15, k + 0.3), TIMBER)
				k -= 1.6
		"cart":
			for w: Vector2 in [Vector2(-1.2, -1.0), Vector2(1.2, -1.0), Vector2(-1.2, 1.0), Vector2(1.2, 1.0)]:
				t.call(Vector3(w.x - 0.15, 0.1, w.y - 0.45), Vector3(w.x + 0.15, 1.0, w.y + 0.45), Color(0.18, 0.16, 0.15))
			t.call(Vector3(-1.1, 0.7, -1.5), Vector3(1.1, 2.3, 1.5), WOOD.darkened(0.1))
			t.call(Vector3(-1.15, 0.9, -1.55), Vector3(1.15, 1.15, 1.55), IRON)
			t.call(Vector3(-1.15, 1.9, -1.55), Vector3(1.15, 2.15, 1.55), IRON)
			t.call(Vector3(-0.9, 2.3, -1.3), Vector3(0.9, 2.8, 1.3), ORE)
			t.call(Vector3(-0.5, 2.7, -0.6), Vector3(0.1, 3.1, 0.0), ORE_GLOW)
			t.call(Vector3(0.2, 2.7, 0.4), Vector3(0.6, 3.0, 0.8), ORE_GLOW)
		"crane":
			t.call(Vector3(-1.3, 0, -1.3), Vector3(1.3, 0.6, 1.3), STONE)
			t.call(Vector3(-0.4, 0.6, -0.4), Vector3(0.4, 10.5, 0.4), TIMBER)
			t.call(Vector3(-0.6, 9.8, -0.35), Vector3(6.0, 10.4, 0.35), TIMBER.darkened(0.1))
			for i in 4:
				# a stepped brace under the arm
				t.call(Vector3(0.4 + i * 0.6, 7.6 + i * 0.55, -0.2), Vector3(1.0 + i * 0.6, 8.2 + i * 0.55, 0.2), WOOD)
			t.call(Vector3(-0.7, 3.0, -0.7), Vector3(0.7, 4.2, 0.7), WOOD.lightened(0.1))  # the winch
			t.call(Vector3(5.2, 5.2, -0.06), Vector3(5.32, 9.8, 0.06), Color(0.75, 0.68, 0.5))  # rope
			t.call(Vector3(4.6, 4.0, -0.6), Vector3(5.9, 5.2, 0.6), WOOD.darkened(0.15))  # bucket
			t.call(Vector3(4.55, 4.8, -0.65), Vector3(5.95, 5.0, 0.65), IRON)
			t.call(Vector3(4.8, 5.2, -0.4), Vector3(5.7, 5.5, 0.4), ORE)
		"ore_pile":
			t.call(Vector3(-2.0, 0, -1.6), Vector3(2.0, 1.0, 1.6), ORE)
			t.call(Vector3(-1.4, 1.0, -1.0), Vector3(1.3, 1.9, 1.1), ORE.darkened(0.08))
			t.call(Vector3(-0.6, 1.9, -0.5), Vector3(0.6, 2.6, 0.5), ORE)
			t.call(Vector3(1.2, 0.6, -0.4), Vector3(1.8, 1.2, 0.2), ORE_GLOW)
			t.call(Vector3(-0.9, 1.5, 0.6), Vector3(-0.4, 2.0, 1.1), ORE_GLOW)
			t.call(Vector3(0.1, 2.3, -0.2), Vector3(0.5, 2.8, 0.2), ORE_GLOW)


## A graveyard's low stone wall with an iron railing on top and pillars along it; a gate in the middle of the side
## facing dir between two tall pillars, its iron wings standing open.
static func _graveyard_wall(box: Callable, prop: RegionPlaces.Prop, origin: Vector2i) -> void:
	var y := float(prop.height)
	var x0 := float(prop.rect.position.x - origin.x)
	var z0 := float(prop.rect.position.y - origin.y)
	var x1 := x0 + prop.rect.size.x
	var z1 := z0 + prop.rect.size.y
	var gate := 3.0
	var sides := [[x0, x1, z0, true, prop.dir == Vector2i(0, -1), -1.0], [x0, x1, z1, true, prop.dir == Vector2i(0, 1), 1.0],
		[z0, z1, x0, false, prop.dir == Vector2i(-1, 0), -1.0], [z0, z1, x1, false, prop.dir == Vector2i(1, 0), 1.0]]
	var at := func(along: float, fixed: float, along_x: bool) -> Vector2:
		return Vector2(along, fixed) if along_x else Vector2(fixed, along)
	var piece := func(a: float, b: float, fixed: float, along_x: bool, y0: float, y1: float, half: float, color: Color) -> void:
		var p: Vector2 = at.call(a, fixed - half, along_x)
		var q: Vector2 = at.call(b, fixed + half, along_x)
		box.call(Vector3(minf(p.x, q.x), y0, minf(p.y, q.y)), Vector3(maxf(p.x, q.x), y1, maxf(p.y, q.y)), color)
	for side: Array in sides:
		var a: float = side[0]
		var b: float = side[1]
		var fixed: float = side[2]
		var along_x: bool = side[3]
		var out: float = side[5]
		var parts: Array[Vector2] = [Vector2(a, b)]
		if side[4]:
			var mid := (a + b) * 0.5
			parts = [Vector2(a, mid - gate), Vector2(mid + gate, b)]
			# the gate's pillars with stone balls, and its iron wings standing open outwards
			for k: float in [mid - gate, mid + gate]:
				piece.call(k - 0.7, k + 0.7, fixed, along_x, y, y + 4.2, 0.7, GRAVE_STONE.darkened(0.08))
				piece.call(k - 0.85, k + 0.85, fixed, along_x, y + 4.2, y + 4.5, 0.85, GRAVE_STONE)
				piece.call(k - 0.4, k + 0.4, fixed, along_x, y + 4.5, y + 5.3, 0.4, GRAVE_STONE.lightened(0.08))
				var wing := 2.6
				for bar in 7:
					var o := fixed + out * (0.8 + bar * wing / 6.0)
					var inner := k + (0.75 if k < mid else -0.75)
					piece.call(inner - 0.06, inner + 0.06, o, along_x, y, y + 3.4, 0.06, IRON)
				var inner2 := k + (0.75 if k < mid else -0.75)
				for rail: float in [0.4, 1.7, 3.2]:
					var p: Vector2 = at.call(inner2 - 0.07, fixed + out * 0.8, along_x)
					var q: Vector2 = at.call(inner2 + 0.07, fixed + out * (0.8 + wing), along_x)
					box.call(Vector3(minf(p.x, q.x), y + rail, minf(p.y, q.y)), Vector3(maxf(p.x, q.x), y + rail + 0.18, maxf(p.y, q.y)), IRON)
		for part in parts:
			piece.call(part.x, part.y, fixed, along_x, y, y + 1.4, 0.4, GRAVE_STONE.darkened(0.12))
			piece.call(part.x, part.y, fixed, along_x, y + 1.4, y + 1.6, 0.5, GRAVE_STONE)
			var k := part.x
			while k <= part.y + 0.01:
				piece.call(k - 0.6, k + 0.6, fixed, along_x, y, y + 2.6, 0.6, GRAVE_STONE.darkened(0.05))
				piece.call(k - 0.7, k + 0.7, fixed, along_x, y + 2.6, y + 2.85, 0.7, GRAVE_STONE)
				k += 6.0
			k = part.x + 0.8
			while k < part.y - 0.4:
				piece.call(k - 0.06, k + 0.06, fixed, along_x, y + 1.6, y + 3.0, 0.06, IRON)
				piece.call(k - 0.1, k + 0.1, fixed, along_x, y + 3.0, y + 3.25, 0.1, IRON.darkened(0.2))
				k += 0.8
			piece.call(part.x, part.y, fixed, along_x, y + 2.7, y + 2.85, 0.07, IRON)


## The things of a graveyard (turned by dir: forward towards the crypt's back).
static func _graveyard_prop(box: Callable, prop: RegionPlaces.Prop, x: float, z: float, g: float) -> void:
	var t := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
		_turned(box, x, z, prop.dir, a + Vector3(0, g, 0), b + Vector3(0, g, 0), color, bottom)
	var stone := GRAVE_STONE
	match prop.kind:
		"crypt":
			# the column is the middle of the front: the front wall stands half a block back (forward -0.5)
			var w := float(RegionPlaces.CRYPT_HALF) + 0.5
			var d := float(RegionPlaces.CRYPT_DEPTH) - 0.5
			t.call(Vector3(-w - 0.6, 0, -1.4), Vector3(w + 0.6, 0.6, d + 0.6), stone.darkened(0.2))
			t.call(Vector3(-2.4, 0, -2.4), Vector3(2.4, 0.3, -1.4), stone.darkened(0.15))
			# walls in courses of two shades, a darker foot
			for course in 7:
				var y0 := 0.6 + course * 1.05
				var shade := stone.darkened(0.04 if course % 2 == 0 else 0.1)
				t.call(Vector3(-w, y0, -0.5), Vector3(w, y0 + 1.05, d), shade)
			# moss on the walls' foot
			for k in 5:
				var a := -w + 1.0 + k * 2.7
				t.call(Vector3(a, 0.6, -0.56), Vector3(a + 1.2, 1.2 + (k % 2) * 0.5, -0.5), MOSS)
			# the doorway: dark, steps going down into it
			t.call(Vector3(-1.9, 0.6, -0.58), Vector3(1.9, 5.4, -0.52), DARK)
			for step in 3:
				t.call(Vector3(-1.9, 0.6 + step * 0.01, -0.6), Vector3(1.9, 0.62 + step * 0.01, -0.58), Color(0.12, 0.12, 0.13))
				t.call(Vector3(-1.9, 1.2 + step * 0.6, -0.6), Vector3(1.9, 1.24 + step * 0.6, -0.59), Color(0.09, 0.09, 0.1))
			for k: float in [-1.0, 1.0]:
				t.call(Vector3(k * 2.5 - 0.5, 0.6, -1.3), Vector3(k * 2.5 + 0.5, 6.0, -0.5), stone.lightened(0.06))
				t.call(Vector3(k * 2.5 - 0.6, 0.6, -1.4), Vector3(k * 2.5 + 0.6, 1.0, -0.4), stone.darkened(0.1))
				# corner columns
				t.call(Vector3(k * w - 0.6, 0.6, -1.3), Vector3(k * w + 0.6, 8.0, -0.4), stone.lightened(0.1))
				# green lanterns by the door
				t.call(Vector3(k * 3.4 - 0.08, 3.8, -1.6), Vector3(k * 3.4 + 0.08, 4.2, -0.5), IRON)
				t.call(Vector3(k * 3.4 - 0.35, 3.0, -1.95), Vector3(k * 3.4 + 0.35, 3.9, -1.25), GHOST_GLOW, true)
				t.call(Vector3(k * 3.4 - 0.45, 3.9, -2.05), Vector3(k * 3.4 + 0.45, 4.1, -1.15), IRON)
			t.call(Vector3(-3.3, 6.0, -1.4), Vector3(3.3, 6.8, -0.5), stone.lightened(0.1))
			# a skull over the door
			t.call(Vector3(-0.6, 6.9, -0.75), Vector3(0.6, 7.9, -0.5), BONE)
			t.call(Vector3(-0.45, 6.75, -0.7), Vector3(0.45, 6.95, -0.5), BONE.darkened(0.1))
			t.call(Vector3(-0.42, 7.25, -0.78), Vector3(-0.12, 7.55, -0.74), DARK)
			t.call(Vector3(0.12, 7.25, -0.78), Vector3(0.42, 7.55, -0.74), DARK)
			# the roof: a cornice and a stepped gable from front to back
			t.call(Vector3(-w - 0.8, 8.0, -1.6), Vector3(w + 0.8, 8.5, d + 0.8), stone.darkened(0.15), true)
			var widths: Array[float] = [w + 0.4, w - 1.6, w - 3.6, w - 5.2]
			for k in widths.size():
				t.call(Vector3(-widths[k], 8.5 + k * 0.6, -1.3), Vector3(widths[k], 9.1 + k * 0.6, d + 0.5), SLATE.lightened(0.04 * (k % 2)))
			t.call(Vector3(-0.3, 10.9, -1.35), Vector3(0.3, 12.6, -0.95), stone)
			t.call(Vector3(-0.9, 11.9, -1.35), Vector3(0.9, 12.3, -0.95), stone)
		"grave":
			var soil := SOIL.darkened(0.15)
			t.call(Vector3(-0.9, 0, -1.4), Vector3(0.9, 0.3, 1.4), soil)
			t.call(Vector3(-0.7, 0.3, -1.1), Vector3(0.7, 0.42, 1.1), soil.lightened(0.06))
			var shape := prop.rect.position.x
			var h := TerrainGenerator.hash_of(prop.column.x * 3, prop.column.y * 5)
			stone = GRAVE_STONE.darkened(float(h % 20) / 100.0)
			match shape:
				0:
					t.call(Vector3(-0.8, 0, 1.55), Vector3(0.8, 1.9, 1.95), stone)
					t.call(Vector3(-0.55, 1.9, 1.55), Vector3(0.55, 2.2, 1.95), stone)
					t.call(Vector3(-0.4, 1.1, 1.5), Vector3(0.4, 1.2, 1.55), stone.darkened(0.25))
				1:
					t.call(Vector3(-0.2, 0, 1.6), Vector3(0.2, 2.5, 1.95), stone)
					t.call(Vector3(-0.8, 1.6, 1.6), Vector3(0.8, 2.0, 1.95), stone)
				2:
					t.call(Vector3(-0.9, 0, 1.5), Vector3(0.9, 0.4, 2.1), stone.darkened(0.1))
					t.call(Vector3(-0.55, 0.4, 1.6), Vector3(0.55, 2.7, 2.0), stone)
					t.call(Vector3(-0.3, 2.7, 1.65), Vector3(0.3, 3.1, 1.95), stone.lightened(0.05))
				_:
					t.call(Vector3(-0.8, 0, 1.55), Vector3(0.8, 1.0, 1.95), stone)
					t.call(Vector3(-0.8, 0.3, 0.6), Vector3(0.2, 0.62, 1.1), stone.darkened(0.05))
			if h % 3 == 0:
				t.call(Vector3(-0.8, 0.8, 1.48), Vector3(0.1, 1.1, 1.55), MOSS)
			if h % 4 == 1:
				# a candle burning at the foot of the headstone
				t.call(Vector3(0.35, 0.42, 1.2), Vector3(0.55, 0.9, 1.4), BONE)
				t.call(Vector3(0.39, 0.9, 1.24), Vector3(0.51, 1.12, 1.36), GHOST_GLOW)
		"dead_tree":
			t.call(Vector3(-0.4, 0, -0.4), Vector3(0.4, 6.0, 0.4), DEAD_WOOD)
			t.call(Vector3(-0.6, 0, -0.6), Vector3(0.6, 0.6, 0.6), DEAD_WOOD.darkened(0.15))
			for k in 4:
				var a := Vector2.from_angle(k * 1.7 + 0.4)
				var y := 3.2 + k * 0.8
				var reach := 2.6 - k * 0.4
				var p := Vector3(a.x * 0.3, y, a.y * 0.3)
				var q := Vector3(a.x * reach, y + 0.3, a.y * reach)
				t.call(Vector3(minf(p.x, q.x) - 0.15, y, minf(p.z, q.z) - 0.15), Vector3(maxf(p.x, q.x) + 0.15, y + 0.3, maxf(p.z, q.z) + 0.15), DEAD_WOOD)
				t.call(Vector3(q.x - 0.15, y + 0.3, q.z - 0.15), Vector3(q.x + 0.15, y + 1.3, q.z + 0.15), DEAD_WOOD.lightened(0.05))
		"grave_lamp":
			t.call(Vector3(-0.15, 0, -0.15), Vector3(0.15, 3.6, 0.15), IRON)
			t.call(Vector3(-0.35, 3.6, -0.35), Vector3(0.35, 4.4, 0.35), GHOST_GLOW, true)
			t.call(Vector3(-0.45, 4.4, -0.45), Vector3(0.45, 4.6, 0.45), IRON)
			t.call(Vector3(-0.1, 4.6, -0.1), Vector3(0.1, 4.9, 0.1), IRON)


## A field's fence: posts and two rails, with a gate gap in the middle of the side facing dir.
static func _field_fence(box: Callable, prop: RegionPlaces.Prop, origin: Vector2i) -> void:
	var y := float(prop.height)
	var x0 := float(prop.rect.position.x - origin.x)
	var z0 := float(prop.rect.position.y - origin.y)
	var x1 := x0 + prop.rect.size.x
	var z1 := z0 + prop.rect.size.y
	var gate := 2.5
	# sides as [from, to] along x (at a z) or along z (at an x), each [a, b, fixed, along_x, is_gate]
	var sides := [[x0, x1, z0, true, prop.dir == Vector2i(0, -1)], [x0, x1, z1, true, prop.dir == Vector2i(0, 1)],
		[z0, z1, x0, false, prop.dir == Vector2i(-1, 0)], [z0, z1, x1, false, prop.dir == Vector2i(1, 0)]]
	for side: Array in sides:
		var a: float = side[0]
		var b: float = side[1]
		var fixed: float = side[2]
		var along_x: bool = side[3]
		var pieces: Array[Vector2] = [Vector2(a, b)]
		if side[4]:
			var mid := (a + b) * 0.5
			pieces = [Vector2(a, mid - gate), Vector2(mid + gate, b)]
		for piece in pieces:
			var k := piece.x
			while k <= piece.y + 0.01:
				var c := Vector3(k, y, fixed) if along_x else Vector3(fixed, y, k)
				box.call(c - Vector3(0.18, 0, 0.18), c + Vector3(0.18, 2.2, 0.18), WOOD.darkened(0.1))
				k += 2.0
			for rail: float in [0.8, 1.6]:
				if along_x:
					box.call(Vector3(piece.x, y + rail, fixed - 0.08), Vector3(piece.y, y + rail + 0.22, fixed + 0.08), WOOD.lightened(0.08))
				else:
					box.call(Vector3(fixed - 0.08, y + rail, piece.x), Vector3(fixed + 0.08, y + rail + 0.22, piece.y), WOOD.lightened(0.08))


## The things of a farm (turned by dir, standing on the ground).
static func _farm_prop(box: Callable, prop: RegionPlaces.Prop, x: float, z: float, g: float) -> void:
	var t := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
		_turned(box, x, z, prop.dir, a + Vector3(0, g, 0), b + Vector3(0, g, 0), color, bottom)
	match prop.kind:
		"hay":
			# a stack of bales tied with darker string
			for bale: Vector3 in [Vector3(-1.1, 0, 0), Vector3(1.1, 0, 0), Vector3(0, 1.4, 0)]:
				t.call(bale + Vector3(-1.05, 0, -0.8), bale + Vector3(1.05, 1.4, 0.8), HAY)
				for k: float in [-0.5, 0.5]:
					t.call(bale + Vector3(k - 0.08, -0.02, -0.84), bale + Vector3(k + 0.08, 1.42, 0.84), HAY.darkened(0.25))
				t.call(bale + Vector3(-1.0, 1.4, -0.7), bale + Vector3(-0.4, 1.5, -0.2), HAY.lightened(0.15))
		"farm_cart":
			t.call(Vector3(-1.3, 1.0, -2.2), Vector3(1.3, 1.3, 2.2), WOOD)
			for k: float in [-1.0, 1.0]:
				t.call(Vector3(k * 1.3 - 0.12, 1.3, -2.2), Vector3(k * 1.3 + 0.12, 2.3, 2.2), WOOD.darkened(0.12))
				# a big wheel: a square ring with spokes
				t.call(Vector3(k * 1.55 - 0.12, 0, -0.9), Vector3(k * 1.55 + 0.12, 0.3, 0.9), TIMBER)
				t.call(Vector3(k * 1.55 - 0.12, 1.5, -0.9), Vector3(k * 1.55 + 0.12, 1.8, 0.9), TIMBER)
				t.call(Vector3(k * 1.55 - 0.12, 0, -0.9), Vector3(k * 1.55 + 0.12, 1.8, -0.6), TIMBER)
				t.call(Vector3(k * 1.55 - 0.12, 0, 0.6), Vector3(k * 1.55 + 0.12, 1.8, 0.9), TIMBER)
				t.call(Vector3(k * 1.55 - 0.1, 0.8, -0.6), Vector3(k * 1.55 + 0.1, 1.0, 0.6), WOOD)
				t.call(Vector3(k * 1.55 - 0.1, 0.3, -0.1), Vector3(k * 1.55 + 0.1, 1.5, 0.1), WOOD)
			t.call(Vector3(-0.15, 1.0, -4.2), Vector3(0.15, 1.2, -2.2), WOOD.darkened(0.1))
			t.call(Vector3(-1.0, 1.3, -1.6), Vector3(1.0, 2.0, 0.4), HAY)
		"scarecrow":
			t.call(Vector3(-0.15, 0, -0.15), Vector3(0.15, 5.2, 0.15), WOOD.darkened(0.15))
			t.call(Vector3(-1.8, 3.6, -0.12), Vector3(1.8, 3.85, 0.12), WOOD.darkened(0.15))
			t.call(Vector3(-0.8, 2.4, -0.45), Vector3(0.8, 4.0, 0.45), Color(0.62, 0.28, 0.22))  # shirt
			t.call(Vector3(-0.3, 2.9, -0.5), Vector3(0.2, 3.4, -0.45), Color(0.4, 0.5, 0.7))  # a patch
			t.call(Vector3(-1.7, 3.4, -0.3), Vector3(-1.2, 4.0, 0.3), Color(0.62, 0.28, 0.22).darkened(0.1))
			t.call(Vector3(1.2, 3.4, -0.3), Vector3(1.7, 4.0, 0.3), Color(0.62, 0.28, 0.22).darkened(0.1))
			for k: float in [-1.0, 1.0]:
				t.call(Vector3(k * 2.1 - 0.3, 3.3, -0.2), Vector3(k * 2.1 + 0.3, 3.7, 0.2), HAY)
			t.call(Vector3(-0.55, 4.0, -0.55), Vector3(0.55, 5.1, 0.55), Color(0.78, 0.66, 0.46))  # burlap head
			t.call(Vector3(-0.35, 4.6, -0.6), Vector3(-0.15, 4.8, -0.55), DARK)
			t.call(Vector3(0.15, 4.6, -0.6), Vector3(0.35, 4.8, -0.55), DARK)
			t.call(Vector3(-0.3, 4.25, -0.6), Vector3(0.3, 4.35, -0.55), DARK)
			t.call(Vector3(-1.0, 5.1, -1.0), Vector3(1.0, 5.3, 1.0), HAY.darkened(0.1), true)
			t.call(Vector3(-0.5, 5.3, -0.5), Vector3(0.5, 5.9, 0.5), HAY.darkened(0.1))
		"wheel":
			# leaning on the barn's side
			t.call(Vector3(-0.12, 0, -0.9), Vector3(0.12, 0.3, 0.9), TIMBER)
			t.call(Vector3(-0.12, 1.5, -0.9), Vector3(0.12, 1.8, 0.9), TIMBER)
			t.call(Vector3(-0.12, 0, -0.9), Vector3(0.12, 1.8, -0.6), TIMBER)
			t.call(Vector3(-0.12, 0, 0.6), Vector3(0.12, 1.8, 0.9), TIMBER)
			t.call(Vector3(-0.1, 0.3, -0.1), Vector3(0.1, 1.5, 0.1), WOOD)
			t.call(Vector3(-0.1, 0.8, -0.6), Vector3(0.1, 1.0, 0.6), WOOD)


## Crops in a farm's fields: rows of cabbages, pumpkins and carrot tops (not solid: added after the solid part),
## with holes and heaps of dug-up earth where worms got at them.
static func add_crops(props: Array[RegionPlaces.Prop], origin: Vector2i, bs: float,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var box := func(a: Vector3, b: Vector3, color: Color) -> void:
		TreePlanter.add_box(verts, normals, colors, indices, a * bs, b * bs, color, false)
	for prop in props:
		if prop.kind != "crops":
			continue
		var y := float(prop.height)
		var r := prop.rect
		for cz in range(r.position.y + 1, r.end.y - 1):
			for cx in range(r.position.x + 1, r.end.x - 1):
				if cx % 2 != 0:
					continue  # crops grow on every other row (the darker furrows), see TerrainGenerator.top_color
				var h := (cx * 73856093) ^ (cz * 19349663)
				h = absi(h) % 1000
				if (cz + (cx >> 1)) % 2 != 0:
					continue
				var x := float(cx - origin.x) + 0.5
				var z := float(cz - origin.y) + 0.5
				var kind := h % 10
				if kind < 2:
					# dug up by worms: a heap of earth
					box.call(Vector3(x - 0.45, y, z - 0.45), Vector3(x + 0.45, y + 0.3, z + 0.45), SOIL)
					box.call(Vector3(x - 0.25, y + 0.3, z - 0.2), Vector3(x + 0.2, y + 0.45, z + 0.25), SOIL.darkened(0.1))
				elif kind < 5:
					box.call(Vector3(x - 0.42, y, z - 0.42), Vector3(x + 0.42, y + 0.62, z + 0.42), CABBAGE)
					box.call(Vector3(x - 0.25, y + 0.62, z - 0.25), Vector3(x + 0.25, y + 0.75, z + 0.25), CABBAGE.lightened(0.25))
				elif kind < 7:
					box.call(Vector3(x - 0.45, y, z - 0.4), Vector3(x + 0.45, y + 0.7, z + 0.4), PUMPKIN)
					box.call(Vector3(x - 0.06, y, z - 0.42), Vector3(x + 0.06, y + 0.72, z + 0.42), PUMPKIN.darkened(0.15))
					box.call(Vector3(x - 0.08, y + 0.7, z - 0.08), Vector3(x + 0.08, y + 0.92, z + 0.08), CABBAGE.darkened(0.3))
				else:
					for k: float in [-0.18, 0.18]:
						box.call(Vector3(x + k - 0.06, y, z - 0.06), Vector3(x + k + 0.06, y + 0.55, z + 0.06), CABBAGE.darkened(0.15))
					box.call(Vector3(x - 0.1, y, z - 0.1), Vector3(x + 0.1, y + 0.12, z + 0.1), PUMPKIN.lightened(0.1))
