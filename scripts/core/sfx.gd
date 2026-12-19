class_name Sfx
extends RefCounted
## Simple sound effects (assets/sounds/*.wav, made by tools/make_sounds.py). play() starts a short-lived
## player under a node: positional (in the world) when a place is given, otherwise flat. A little random pitch
## keeps repeated sounds from sounding the same. Too many sounds at once: the extra ones are skipped.

const DIR := "res://assets/sounds/"
const GROUP := &"sfx"
const MAX_PLAYING := 14

static var _streams: Dictionary = {}


## Plays a sound; at: a world position (Vector3) or null for a flat sound. Returns the player (or null).
static func play(owner: Node, sound: String, at: Variant = null, volume_db := 0.0, pitch_spread := 0.08) -> Node:
	if owner == null or not owner.is_inside_tree():
		return null
	var tree := owner.get_tree()
	if tree.get_nodes_in_group(GROUP).size() >= MAX_PLAYING:
		return null
	var stream := stream_of(sound)
	if stream == null:
		return null
	var pitch := 1.0 + randf_range(-pitch_spread, pitch_spread)
	var parent := tree.current_scene if tree.current_scene else owner
	var player: Node
	if at is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.volume_db = volume_db
		p3.pitch_scale = pitch
		p3.unit_size = 6.0
		p3.max_distance = 45.0
		p3.process_mode = Node.PROCESS_MODE_ALWAYS
		parent.add_child(p3)
		p3.global_position = at
		p3.finished.connect(p3.queue_free)
		p3.play()
		player = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = stream
		p2.volume_db = volume_db
		p2.pitch_scale = pitch
		p2.process_mode = Node.PROCESS_MODE_ALWAYS
		parent.add_child(p2)
		p2.finished.connect(p2.queue_free)
		p2.play()
		player = p2
	player.add_to_group(GROUP)
	return player


static func stream_of(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path := DIR + sound + ".wav"
		_streams[sound] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sound]
