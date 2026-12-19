class_name MapPainter
extends RefCounted
## Flat map pictures for the minimap (pure logic, safe on worker threads):
## - terrain tiles: TILE_PX x TILE_PX pixels, one pixel = PIXEL columns, hills shaded as if lit from the north-west,
##   the sea darker where it is deeper,
## - the fog picture: one pixel per ExplorationMap cell, transparent where discovered.
## Map orientation: north is -Z, so picture x = world x and picture y = world z.

const TILE_PX := 64
## Columns per pixel (2 columns = 1 m).
const PIXEL := 2
const SHALLOW_WATER := Color(0.3, 0.6, 0.85)
const DEEP_WATER := Color(0.12, 0.27, 0.55)
const FOG := Color(0.07, 0.09, 0.16, 1.0)
## How strongly slopes are shaded.
const SHADE := 0.07


## Columns covered by one terrain tile side.
static func tile_columns() -> int:
	return TILE_PX * PIXEL


static func tile_of(column: Vector2i) -> Vector2i:
	return Vector2i(floori(float(column.x) / tile_columns()), floori(float(column.y) / tile_columns()))


static func paint_tile(gen: TerrainGenerator, tile: Vector2i) -> Image:
	var origin := tile * tile_columns()
	var size := TILE_PX + 1
	var heights := PackedInt32Array()
	heights.resize(size * size)
	for j in size:
		for i in size:
			heights[j * size + i] = gen.height_at(origin.x + (i - 1) * PIXEL, origin.y + (j - 1) * PIXEL)
	var img := Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
	var sea := gen.config.sea_level
	for j in TILE_PX:
		for i in TILE_PX:
			var h := heights[(j + 1) * size + i + 1]
			var color: Color
			if h <= sea:
				var depth := clampf(float(sea - h) / gen.config.ocean_depth, 0.0, 1.0)
				color = SHALLOW_WATER.lerp(DEEP_WATER, depth)
			else:
				var nw := heights[j * size + i]
				var drop := maxi(maxi(h - heights[j * size + i + 1], h - heights[(j + 1) * size + i]), 0)
				color = gen.top_color(origin.x + i * PIXEL, origin.y + j * PIXEL, h, drop)
				var shade := clampf(1.0 + (h - nw) * SHADE, 0.72, 1.3)
				color = Color(color.r * shade, color.g * shade, color.b * shade)
			img.set_pixel(i, j, color)
	# village houses: roofs seen from above
	var tile_rect := Rect2i(origin, Vector2i.ONE * tile_columns())
	for sites in gen.places.sites_around(gen, tile_rect.get_center()):
		for house in sites.houses:
			if not house.rect.intersects(tile_rect):
				continue
			var a := (house.rect.position - origin) / PIXEL
			var b := (house.rect.end - origin) / PIXEL
			for j in range(maxi(0, a.y), mini(TILE_PX, b.y)):
				for i in range(maxi(0, a.x), mini(TILE_PX, b.x)):
					var edge := i == a.x or j == a.y or i == b.x - 1 or j == b.y - 1
					img.set_pixel(i, j, house.roof.darkened(0.3) if edge else house.roof)
	# tree tops as round blobs (crowns of trees standing just outside the tile can reach in)
	var reach := 18
	for tree in TreePlanter.trees_in(gen, Rect2i(origin - Vector2i(reach, reach), Vector2i.ONE * (tile_columns() + 2 * reach))):
		for k in range(0, tree.balls.size(), 4):
			var c := (Vector2(tree.column - origin) + Vector2(tree.balls[k] + 0.5, tree.balls[k + 2] + 0.5)) / PIXEL
			var r := (tree.balls[k + 3] + 0.5) / PIXEL
			for j in range(maxi(0, floori(c.y - r)), mini(TILE_PX, ceili(c.y + r) + 1)):
				for i in range(maxi(0, floori(c.x - r)), mini(TILE_PX, ceili(c.x + r) + 1)):
					var d := Vector2(i + 0.5, j + 0.5) - c
					if d.length() > r:
						continue
					# lit from the north-west: brighter on that side
					var light := clampf(1.0 - (d.x + d.y) / (r * 2.5), 0.75, 1.25)
					var leaf := tree.canopy
					img.set_pixel(i, j, Color(leaf.r * light, leaf.g * light, leaf.b * light))
	return img


## Fog over cells: first_cell is the top-left cell, size cells per side.
static func paint_fog(exploration: ExplorationMap, first_cell: Vector2i, size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for j in size:
		for i in size:
			var seen := exploration.is_discovered(first_cell + Vector2i(i, j))
			img.set_pixel(i, j, Color(FOG, 0.0) if seen else FOG)
	return img
