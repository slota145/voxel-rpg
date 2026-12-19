class_name HouseMesher
extends RefCounted
## Village houses as block meshes (pure data, safe on worker threads): a stone foundation, walls with a door
## and windows, and a stepped roof along the longer side. Houses are solid (they get collision).

const DOOR := Color(0.36, 0.24, 0.16)
const WINDOW := Color(0.2, 0.28, 0.4)
const CHIMNEY := Color(0.5, 0.45, 0.42)
## How far doors and windows stick out of the wall (blocks).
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


## Adds houses to mesh arrays; origin: the chunk's first column (vertices are relative to it).
static func add_houses(houses: Array[RegionPlaces.House], origin: Vector2i, bs: float, foundation: Color,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	for house in houses:
		var r := house.rect
		var x0 := float(r.position.x - origin.x)
		var z0 := float(r.position.y - origin.y)
		var x1 := x0 + r.size.x
		var z1 := z0 + r.size.y
		var floor_y := float(house.floor_height)
		var wall_top := floor_y + 1 + house.wall_height
		var box := func(a: Vector3, b: Vector3, color: Color, bottom := false) -> void:
			TreePlanter.add_box(verts, normals, colors, indices, a * bs, b * bs, color, bottom)
		box.call(Vector3(x0 - 0.5, floor_y - 3, z0 - 0.5), Vector3(x1 + 0.5, floor_y + 1, z1 + 0.5), foundation)
		box.call(Vector3(x0, floor_y + 1, z0), Vector3(x1, wall_top, z1), house.wall)
		# the roof: layers stepping in along the shorter side, overhanging by one block
		var along_x := r.size.x >= r.size.y
		var short := float(mini(r.size.x, r.size.y))
		var layer := 0
		while short + 2 - layer * 2 > 0:
			var inset := layer - 1.0
			var a := Vector3(x0 - 1, wall_top + layer, z0 + inset) if along_x else Vector3(x0 + inset, wall_top + layer, z0 - 1)
			var b := Vector3(x1 + 1, wall_top + layer + 1, z1 - inset) if along_x else Vector3(x1 - inset, wall_top + layer + 1, z1 + 1)
			var shade := house.roof if layer % 2 == 0 else house.roof.darkened(0.12)
			box.call(a, b, shade, layer == 0)
			layer += 1
		if house.chimney:
			var cx := x0 + 2.0 if along_x else x1 - 3.0
			var cz := z1 - 3.0 if along_x else z0 + 2.0
			box.call(Vector3(cx, wall_top, cz), Vector3(cx + 1, wall_top + short / 2 + 2, cz + 1), CHIMNEY)
		# door (towards the square) and windows on the other walls
		var mid := Vector2((x0 + x1) / 2.0, (z0 + z1) / 2.0)
		for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var is_door := side == house.door
			var length := float(r.size.y if side.x != 0 else r.size.x)
			var spots: Array[float] = [0.0]
			if not is_door and length >= 10:
				spots = [-length / 4.0, length / 4.0]
			for offset in spots:
				var w := 2.0 if is_door else 1.5
				var y0 := floor_y + 1 if is_door else floor_y + 3
				var y1 := floor_y + 5 if is_door else floor_y + 5
				var color := DOOR if is_door else WINDOW
				var a: Vector3
				var b: Vector3
				if side.x != 0:
					var x := x1 if side.x > 0 else x0
					a = Vector3(x - RELIEF, y0, mid.y + offset - w / 2.0)
					b = Vector3(x + RELIEF, y1, mid.y + offset + w / 2.0)
				else:
					var z := z1 if side.y > 0 else z0
					a = Vector3(mid.x + offset - w / 2.0, y0, z - RELIEF)
					b = Vector3(mid.x + offset + w / 2.0, y1, z + RELIEF)
				box.call(a, b, color)
