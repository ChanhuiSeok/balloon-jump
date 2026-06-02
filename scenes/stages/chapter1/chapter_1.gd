extends Node2D

# Chunk-based infinite climb. Each chunk is a hand-designed pattern stacked
# vertically with an inter-chunk transition (dy=-32, dx alternating 30..50).
#
# Pattern guarantees:
#   - Every adjacent platform pair within a chunk has dx > 0 → straight-up
#     max jumps cannot skip layers.
#   - Inter-chunk transition also has dx > 0 with alternating direction.
#   - All (dx, dy) pairs fit inside the reachable ellipse:
#       dy ≤ 50 (max jump height), dx ≤ ((v0 + √(v0²-2g·dy))/g)·v_max
#     so every jump is physically possible.

const PLATFORM_OW := preload("res://scenes/platforms/platform_oneway.tscn")
const PLATFORM_MV := preload("res://scenes/platforms/platform_moving.tscn")
const PLATFORM_BR := preload("res://scenes/platforms/platform_breakable.tscn")
const PLATFORM_JP := preload("res://scenes/platforms/platform_jump_pad.tscn")
const CHECKPOINT := preload("res://scenes/items/checkpoint.tscn")
const MUSHROOM := preload("res://scenes/hazards/mushroom.tscn")
const GOAL_FLAG := preload("res://scenes/items/goal_flag.tscn")
const BALLOON_PICKUP := preload("res://scenes/items/balloon_pickup.tscn")

const STAGE_X_MIN := 40.0
const STAGE_X_MAX := 220.0
const LOOKAHEAD := 600.0
const MAX_CHUNKS := 15
const CHECKPOINT_EVERY_CHUNKS := 3
const MUSHROOM_CHANCE_PER_CHUNK := 0.35

const INTER_DY := -32.0
const INTER_DX_RANGE := Vector2(30.0, 50.0)
# Rough average of the chunk patterns' top-platform dy. Used only to estimate
# the summit y before any chunks are actually spawned (for the intro camera
# sweep). Not load-bearing — if it drifts, the sweep just over- or under-shoots
# slightly.
const AVG_CHUNK_TOP_DY: float = 130.0

# Chunk patterns: [type, dx_from_entry, dy_from_entry].
# First entry = chunk's entry/bottom platform. Last = chunk's exit/top.
# Types: "normal" (3-tile), "small" (1-tile), "moving", "breakable", "jump_pad".
#
# DESIGN RULE (2026-05-28): tier spacing is fixed at dy=-32 between consecutive
# vertical levels. The player's max jump height is ~50px, so a held jump can
# reach the next tier (32px up) but NOT skip two tiers (64px up). This forces
# the player to land on every tier and traverse laterally rather than rocketing
# straight up to the top. Each tier holds 2-3 small platforms so the player
# steps across them one by one before climbing.

# A — Lateral zigzag intro. 4 tiers, 3 platforms per bottom tier so the player
# walks across before stepping up.
const CHUNK_A := [
	["small", 0, 0],
	["small", 40, 0],
	["small", 80, 0],
	["small", 70, -32],
	["small", 30, -32],
	["small", 0, -64],
	["small", 40, -64],
	["normal", 80, -96],
]

# B — Speed rush. Breakable platforms in two tiers force quick lateral hops.
const CHUNK_B := [
	["small", 0, 0],
	["small", 40, 0],
	["breakable", 80, -32],
	["breakable", 40, -32],
	["breakable", 80, -64],
	["breakable", 40, -64],
	["jump_pad", 0, -96],
]

# C — Stepping stones precision. 4 tiers, two full lateral rows of 3 smalls.
const CHUNK_C := [
	["small", 0, 0],
	["small", 35, 0],
	["small", 70, 0],
	["small", 105, -32],
	["small", 70, -32],
	["small", 35, -32],
	["small", 0, -64],
	["small", 40, -64],
	["small", 80, -64],
	["normal", 50, -96],
]

# B_LONG — extended breakable cascade across 5 tiers.
const CHUNK_B_LONG := [
	["small", 0, 0],
	["small", 40, 0],
	["breakable", 80, -32],
	["breakable", 40, -32],
	["small", 0, -64],
	["breakable", 40, -64],
	["breakable", 80, -64],
	["breakable", 40, -96],
	["breakable", 0, -96],
	["jump_pad", 40, -128],
]

# C_LONG — extended stepping stones over 6 tiers.
const CHUNK_C_LONG := [
	["small", 0, 0],
	["small", 35, 0],
	["small", 70, 0],
	["small", 105, -32],
	["small", 70, -32],
	["small", 35, -64],
	["small", 75, -64],
	["small", 110, -64],
	["small", 75, -96],
	["small", 35, -96],
	["small", 70, -128],
	["normal", 35, -160],
]

# D — Mushroom challenge with extra "normal" anchors for mushroom spawning.
# Six tiers, lateral fan-out at each climb.
const CHUNK_D := [
	["small", 0, 0],
	["small", 40, 0],
	["small", 80, 0],
	["normal", 50, -32],
	["small", 90, -64],
	["small", 50, -64],
	["small", 10, -64],
	["normal", 40, -96],
	["small", 80, -128],
	["small", 40, -128],
	["normal", 70, -160],
]

# E — Multi-step zigzag. Heavy single-tile usage, threads back and forth.
const CHUNK_E := [
	["normal", 0, 0],
	["small", 35, -32],
	["small", 70, -32],
	["small", 105, -32],
	["small", 70, -64],
	["small", 30, -64],
	["small", -5, -96],
	["small", 35, -96],
	["small", 0, -128],
	["normal", 40, -160],
]

# F — Long moving platform bridge. The wide-swing moving platform must be
# ridden from one side to the other to reach the platforms above.
# Spec format for moving: ["moving", dx, dy, amplitude].
const CHUNK_F := [
	["normal", 0, 0],
	["small", 35, -32],
	["moving", 80, -32, 45],
	["small", 130, -64],
	["small", 90, -64],
	["small", 50, -96],
	["small", 10, -96],
	["normal", 50, -128],
]

# G — Wide lateral with moving bridge mid-chunk.
const CHUNK_G := [
	["small", 0, 0],
	["small", 40, 0],
	["small", 80, 0],
	["moving", 50, -32, 50],
	["small", 0, -64],
	["small", 40, -64],
	["small", 80, -64],
	["small", 50, -96],
	["small", 10, -96],
	["normal", 40, -128],
]

# H — Multi-row layered chunk. Bottom 3-platform row, an above-step, moving
# bridge, breakable mid-tier, top 3-platform row, then a right exit.
const CHUNK_H := [
	["small", 0, 0],
	["small", 40, 0],
	["small", 80, 0],
	["small", 70, -32],
	["small", 30, -32],
	["moving", 60, -64, 50],
	["small", 110, -96],
	["breakable", 70, -96],
	["small", 30, -128],
	["small", 70, -128],
	["small", 110, -128],
	["normal", 70, -160],
]

# I — End-to-end moving traversal at same height. Player must catch the
# moving platform on one side and ride it across before climbing.
const CHUNK_I := [
	["small", 0, 0],
	["small", 35, 0],
	["small", 70, 0],
	["moving", 90, 0, 45],
	["small", 130, -32],
	["small", 90, -32],
	["small", 60, -64],
	["small", 20, -64],
	["normal", 60, -96],
]

# J — Breakable + moving mix. The breakable at entry tier forces a quick hop
# before riding the moving bridge across to the climb tier.
const CHUNK_J := [
	["small", 0, 0],
	["breakable", 40, 0],
	["small", 80, 0],
	["moving", 40, -32, 50],
	["small", -5, -64],
	["small", 30, -64],
	["small", 70, -64],
	["normal", 35, -96],
]

const CHUNKS := [CHUNK_A, CHUNK_B, CHUNK_C, CHUNK_B_LONG, CHUNK_C_LONG, CHUNK_D, CHUNK_E, CHUNK_F, CHUNK_G, CHUNK_H, CHUNK_I, CHUNK_J]

var _player: Node2D
var _game: Node
var _rng := RandomNumberGenerator.new()

var _frontier := Vector2(120.0, 312.0)
var _last_dir := 0
var _placed_rects: Array[Rect2] = []
var _chunk_count := 0
var _last_cp_chunk := 0
var _last_chunk_idx := -1
var _goal_placed := false
var _balloon_chunks: Array[int] = []
var _last_exit_was_jump_pad: bool = false


func _ready() -> void:
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player")
	_game = get_tree().root.get_node_or_null("Game")
	_placed_rects.append(Rect2(-40.0, 312.0, 320.0, 16.0))
	_pick_balloon_chunks()


# Pre-spawn estimate of where the goal flag will land, used to drive the
# intro camera sweep. Real summit is set later by _place_goal().
func get_estimated_summit_y() -> float:
	return _frontier.y - (AVG_CHUNK_TOP_DY + absf(INTER_DY)) * float(MAX_CHUNKS) - 35.0


# Force-spawn every chunk (and the goal) up front so the intro sweep can
# actually see them. Normally _process spawns chunks as the player climbs,
# which leaves the area above empty until the player gets there.
func spawn_all_chunks() -> void:
	while not _goal_placed and _chunk_count < MAX_CHUNKS:
		_spawn_next_chunk()
	if _chunk_count >= MAX_CHUNKS and not _goal_placed:
		_place_goal()


func _pick_balloon_chunks() -> void:
	# 1–2 balloons per stage, placed at random chunks (avoiding the very first
	# chunk so the player isn't handed a balloon at spawn).
	var count := 1 + (1 if _rng.randf() < 0.55 else 0)
	var available: Array[int] = []
	for i in range(1, MAX_CHUNKS):
		available.append(i)
	available.shuffle()
	_balloon_chunks.clear()
	for i in min(count, available.size()):
		_balloon_chunks.append(available[i])


func _process(_delta: float) -> void:
	if _player == null:
		return
	var threshold := _player.global_position.y - LOOKAHEAD
	var safety := 0
	while not _goal_placed and _frontier.y > threshold and _chunk_count < MAX_CHUNKS:
		_spawn_next_chunk()
		safety += 1
		if safety >= 8:
			break
	if _chunk_count >= MAX_CHUNKS and not _goal_placed:
		_place_goal()


func _spawn_next_chunk() -> void:
	var chunk_idx := _rng.randi() % CHUNKS.size()
	if chunk_idx == _last_chunk_idx and CHUNKS.size() > 1:
		chunk_idx = (chunk_idx + 1) % CHUNKS.size()
	_last_chunk_idx = chunk_idx
	var chunk: Array = CHUNKS[chunk_idx]

	var dir: int
	if _last_dir != 0:
		dir = -_last_dir
	else:
		dir = 1 if _rng.randf() < 0.5 else -1
	var inter_dx: float = _rng.randf_range(INTER_DX_RANGE.x, INTER_DX_RANGE.y) * float(dir)
	var entry_x: float = _frontier.x + inter_dx

	# Clamp entry so the chunk's full x-extent stays inside the stage walls.
	var extent := _chunk_x_extent(chunk)
	entry_x = clampf(entry_x, STAGE_X_MIN - extent.x, STAGE_X_MAX - extent.y)
	var entry_y: float = _frontier.y + INTER_DY

	_place_chunk(chunk, Vector2(entry_x, entry_y))
	_last_exit_was_jump_pad = String(chunk[chunk.size() - 1][0]) == "jump_pad"
	_try_spawn_mushroom_on_chunk(chunk, Vector2(entry_x, entry_y))
	_try_spawn_balloon_on_chunk(chunk, Vector2(entry_x, entry_y))
	_chunk_count += 1

	# Don't drop a checkpoint flag on a jump pad — the pad's collision and the
	# flag's pickup area visually fight. Defer to the next non-pad chunk by
	# leaving _last_cp_chunk untouched.
	if _chunk_count - _last_cp_chunk >= CHECKPOINT_EVERY_CHUNKS and not _last_exit_was_jump_pad:
		_last_cp_chunk = _chunk_count
		_spawn_checkpoint(_frontier)


func _try_spawn_mushroom_on_chunk(chunk: Array, origin: Vector2) -> void:
	if _chunk_count < 1:
		return
	if _rng.randf() >= MUSHROOM_CHANCE_PER_CHUNK:
		return
	var candidates: Array[int] = []
	for i in chunk.size():
		if i == 0:
			continue  # skip entry (player lands there)
		if String(chunk[i][0]) == "normal":
			candidates.append(i)
	if candidates.is_empty():
		return
	var idx: int = candidates[_rng.randi() % candidates.size()]
	var dx: float = float(chunk[idx][1])
	var dy: float = float(chunk[idx][2])
	# Position mushroom on the approach side so player lands clear of it.
	var prev_dx: float = float(chunk[idx - 1][1])
	var approach_dir: int = 1 if prev_dx > dx else -1
	var px: float = origin.x + dx
	var py: float = origin.y + dy
	_spawn_mushroom_on_platform(Vector2(px, py), 14.0 * float(approach_dir))


func _try_spawn_balloon_on_chunk(chunk: Array, origin: Vector2) -> void:
	if not _balloon_chunks.has(_chunk_count):
		return
	# Pick a platform from the chunk (skip entry/exit so the balloon sits on a
	# mid-chunk platform that the player has to detour for).
	var candidates: Array[int] = []
	for i in chunk.size():
		if i == 0 or i == chunk.size() - 1:
			continue
		var ptype := String(chunk[i][0])
		if ptype == "moving" or ptype == "breakable" or ptype == "jump_pad":
			continue
		candidates.append(i)
	if candidates.is_empty():
		candidates.append(chunk.size() / 2)
	var idx: int = candidates[_rng.randi() % candidates.size()]
	var px: float = origin.x + float(chunk[idx][1])
	var py: float = origin.y + float(chunk[idx][2])
	_spawn_balloon_pickup(Vector2(px, py - 22.0))


func _spawn_balloon_pickup(pos: Vector2) -> void:
	var b := BALLOON_PICKUP.instantiate()
	b.position = pos
	add_child(b)
	if _game != null:
		_game.register_dynamic_node(b)


func _spawn_mushroom_on_platform(plat_pos: Vector2, off_x: float) -> void:
	var m := MUSHROOM.instantiate()
	m.position = Vector2(plat_pos.x + off_x, plat_pos.y - 24.0)
	add_child(m)
	if _game != null:
		_game.register_dynamic_node(m)


func _chunk_x_extent(chunk: Array) -> Vector2:
	# Returns (left_offset, right_offset) — chunk's x reach from origin.
	var lx := 0.0
	var rx := 0.0
	for plat in chunk:
		var dx: float = float(plat[1])
		var ptype: String = String(plat[0])
		var hw := _half_w_for_type(ptype)
		if ptype == "moving":
			var amp: float = 25.0
			if plat.size() >= 4:
				amp = float(plat[3])
			hw = 32.0 + amp
		lx = minf(lx, dx - hw)
		rx = maxf(rx, dx + hw)
	return Vector2(lx, rx)


func _place_chunk(chunk: Array, origin: Vector2) -> void:
	var exit_pos := origin
	for plat in chunk:
		var ptype: String = String(plat[0])
		var dx: float = float(plat[1])
		var dy: float = float(plat[2])
		var extra: float = float(plat[3]) if plat.size() >= 4 else 0.0
		var px := origin.x + dx
		var py := origin.y + dy
		_spawn_typed_platform(ptype, Vector2(px, py), extra)
		exit_pos = Vector2(px, py)
	var prev_x := _frontier.x
	_frontier = exit_pos
	var dxs := exit_pos.x - prev_x
	if absf(dxs) > 1.0:
		_last_dir = 1 if dxs > 0 else -1


func _spawn_typed_platform(ptype: String, pos: Vector2, extra: float = 0.0) -> void:
	var scene: PackedScene = PLATFORM_OW
	var force_count := -1
	var half_w := 24.0

	if ptype == "normal":
		scene = PLATFORM_OW
		force_count = 3
		half_w = 24.0
	elif ptype == "small":
		scene = PLATFORM_OW
		force_count = 1
		half_w = 8.0
	elif ptype == "moving":
		scene = PLATFORM_MV
		half_w = 32.0 + (extra if extra > 0.0 else 25.0)
	elif ptype == "breakable":
		scene = PLATFORM_BR
		half_w = 24.0
	elif ptype == "jump_pad":
		scene = PLATFORM_JP
		half_w = 20.0

	var p := scene.instantiate()
	p.position = Vector2(roundi(pos.x), roundi(pos.y))

	if scene == PLATFORM_OW and force_count > 0 and "force_tile_count" in p:
		p.force_tile_count = force_count
	elif scene == PLATFORM_MV:
		var amp: float = extra if extra > 0.0 else 25.0
		if "amplitude" in p:
			p.amplitude = amp
		if "one_way_time" in p:
			p.one_way_time = 2.0

	add_child(p)
	_placed_rects.append(Rect2(pos.x - half_w, pos.y - 8.0, half_w * 2.0, 16.0))


func _half_w_for_type(ptype: String) -> float:
	if ptype == "normal":
		return 24.0
	if ptype == "small":
		return 8.0
	if ptype == "moving":
		return 57.0
	if ptype == "breakable":
		return 24.0
	if ptype == "jump_pad":
		return 20.0
	return 24.0


func _spawn_checkpoint(pos: Vector2) -> void:
	var cp := CHECKPOINT.instantiate()
	cp.position = pos + Vector2(0.0, -12.0)
	add_child(cp)
	if _game != null:
		_game.register_dynamic_node(cp)


func _place_goal() -> void:
	var summit_y := _frontier.y - 35.0
	var summit_x := clampf(_frontier.x, STAGE_X_MIN + 24.0, STAGE_X_MAX - 24.0)
	var summit := PLATFORM_OW.instantiate()
	summit.position = Vector2(roundi(summit_x), roundi(summit_y))
	if "force_tile_count" in summit:
		summit.force_tile_count = 6
	add_child(summit)
	_placed_rects.append(Rect2(summit_x - 48.0, summit_y - 8.0, 96.0, 16.0))
	var goal := GOAL_FLAG.instantiate()
	goal.position = Vector2(summit_x, summit_y - 17.0)
	add_child(goal)
	if _game != null:
		_game.register_dynamic_node(goal)
	_goal_placed = true
