extends Node3D
## Stand-in for the world until M1: a small voxel island from the world seed, a slowly circling camera
## and the chosen character and world names. Proves the 3D renderer works on the phone.

const SIZE := 12
const GRASS := Color(0.43, 0.78, 0.31)
const DIRT := Color(0.59, 0.38, 0.23)
const STONE := Color(0.5, 0.5, 0.55)
## Cube faces: outward normal and four corners (clockwise seen from outside, Godot's front face).
const FACES := [
	[Vector3i.UP, [Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1)]],
	[Vector3i.DOWN, [Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0)]],
	[Vector3i.LEFT, [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1)]],
	[Vector3i.RIGHT, [Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(1, 1, 0), Vector3(1, 0, 0)]],
	[Vector3i.FORWARD, [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 0)]],
	[Vector3i.BACK, [Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1)]],
]

## Blocks in the island (tests check it was built).
var block_count := 0

@onready var _blocks: MeshInstance3D = %Blocks
@onready var _pivot: Node3D = %Pivot
@onready var _info: Label = %Info
@onready var _back: Button = %Back


func _ready() -> void:
	var character := Game.character()
	var world := Game.world()
	_info.text = tr("WORLD_PLACEHOLDER") % [str(character.get("name", "?")), str(world.get("name", "?")),
		str(world.get("seed", "0"))]
	_back.pressed.connect(_go_back)
	_build_island(SaveStore.world_seed(world))


func _process(delta: float) -> void:
	_pivot.rotate_y(delta * 0.2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_go_back()


func _go_back() -> void:
	Game.change_scene(Game.WORLDS)


## Terraced heights from noise seeded by the world seed: grass on top, dirt and stone below.
## One mesh with vertex colours and only the visible faces (a tiny preview of the M1 chunk mesher).
func _build_island(world_seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = world_seed & 0x7fffffff
	noise.frequency = 0.12
	var heights := {}
	for x in SIZE:
		for z in SIZE:
			var edge := minf(minf(x, SIZE - 1 - x), minf(z, SIZE - 1 - z))
			heights[Vector2i(x, z)] = clampi(roundi(2.0 + noise.get_noise_2d(x, z) * 4.0 + minf(edge, 3.0)), 1, 7)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	block_count = 0
	for cell: Vector2i in heights:
		var height: int = heights[cell]
		for y in height:
			block_count += 1
			var color := GRASS if y == height - 1 else (DIRT if y >= height - 3 else STONE)
			var pos := Vector3(cell.x - SIZE / 2.0, y, cell.y - SIZE / 2.0)
			for face in FACES:
				var normal: Vector3i = face[0]
				var neighbour: int = heights.get(cell + Vector2i(normal.x, normal.z), 0)
				var hidden := (normal.y == 1 and y < height - 1) or (normal.y == -1 and y > 0) \
					or (normal.y == 0 and y < neighbour)
				if not hidden:
					_add_face(st, pos, face, color.darkened(0.12) if normal.y == 0 else color)
	var mesh := st.commit()
	mesh.surface_set_material(0, _blocks.material_override)
	_blocks.mesh = mesh


func _add_face(st: SurfaceTool, pos: Vector3, face: Array, color: Color) -> void:
	var corners: Array = face[1]
	st.set_color(color)
	st.set_normal(Vector3(face[0]))
	for i in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(pos + corners[i])
