class_name OnMapCombatPresenter
extends CombatPresenter
## On-map 2.5D tactical combat and movement event presenter.
## Plays awaitable grounded unit movement, camera framing, attack lunges, hit/crit/miss
## reactions, weapon break & class mastery popups, healing reactions, and defeats
## directly on the 2.5D BoardView without ever mutating BattleState or UnitInstance.

## The show has come to this unit: the next to be struck, healed or hurt. hp is what its bar shows.
signal unit_presented(unit_id: String, hp: int)
## A bar on the board starts to run to a new value.
signal health_presented(unit_id: String, hp: int)

const COLOR_GOLD_POPUP: Color = Color("#fbbf24")
const COLOR_EMBER_POPUP: Color = Color("#fb923c")
const COLOR_XP_POPUP: Color = Color("#fde047")
const COLOR_REINFORCEMENT_POPUP: Color = Color("#f59e0b")
const COLOR_STATUS_POISON_POPUP: Color = Color("#a855f7")
const COLOR_STATUS_REGEN_POPUP: Color = Color("#22c55e")
const COLOR_STATUS_GUARD_POPUP: Color = Color("#38bdf8")
const COLOR_STATUS_POWER_POPUP: Color = Color("#f59e0b")
const COLOR_STATUS_SLOW_POPUP: Color = Color("#94a3b8")
const COLOR_HEAL_POPUP: Color = Color("#4ade80")
const COLOR_STATUS_CURED_POPUP: Color = Color("#6cf0b8")
const COLOR_STATUS_DAMAGE_POPUP: Color = Color("#f87171")
const COLOR_ASSIST_SHOVE_POPUP: Color = Color("#fb923c")
const COLOR_ASSIST_RALLY_POPUP: Color = Color("#fbbf24")
const COLOR_ASSIST_ALLY_POPUP: Color = Color("#fde047")
const COLOR_ASSIST_REFRESH_POPUP: Color = Color("#f0abfc")
const ASSIST_SLIDE_DURATION: float = 0.26
const COMBAT_FOCUS_PAUSE: float = 0.12
## A camera that follows a walk takes at least this long.
const MIN_FOLLOW_TIME: float = 0.34
const STRIKE_BEAT_PAUSE: float = 0.05
const POPUP_BEAT_PAUSE: float = 0.14
const SKILL_BANNER_PAUSE: float = 0.12
const SPAWN_BEAT_PAUSE: float = 0.32
const STATUS_CURED_PAUSE: float = 0.22
const CRIT_SHAKE_INTENSITY: float = 0.22
const CRIT_SHAKE_DURATION: float = 0.24
const HIT_SHAKE_INTENSITY: float = 0.06
const HIT_SHAKE_DURATION: float = 0.10
const PROJECTILE_CHEST_HEIGHT: float = 0.58

var speed_scale: float = 1.0:
	set(value):
		speed_scale = clampf(value, 0.25, 4.0)

## The camera goes along with every walk and ends over its last tile. Turned off while others
## move: whoever directs them shows the whole action before it begins.
var follow_walks: bool = true
## Tiles the next walk has to end in view of, instead of its last tile alone. Used once.
var next_walk_view: Array[Vector2i] = []

var _active_combat_distance: int = 1


func play_events(
	events: Array[Dictionary],
	state: BattleState,
	board: BoardView,
	sfx: SfxBank = null
) -> void:
	bind_context(state, board, sfx)

	if board == null or state == null:
		return

	if fast_mode or events.is_empty():
		board.sync_tiles_from_state(state)
		board.sync_units(state, true)
		_focus_fast_reinforcements(events, state, board)
		return

	_active_combat_distance = 1

	for event: Dictionary in events:
		# Skipped half-way: the sync below shows how it ends.
		if fast_mode:
			break
		var ev_type: String = String(event.get("type", ""))
		match ev_type:
			"unit_moved":
				await _handle_unit_moved(event, board, sfx, state)
			"reinforcements_arrived":
				await _handle_reinforcements_arrived(event, state, board, sfx)
			"combat_started":
				await _handle_combat_started(event, state, board)
			"combat_strike":
				await _handle_combat_strike(event, state, board, sfx)
			"skill_triggered":
				await _handle_skill_triggered(event, state, board, sfx)
			"weapon_broken":
				await _handle_weapon_broken(event, board, sfx)
			"unit_defeated":
				await _handle_unit_defeated(event, state, board, sfx)
			"terrain_heal":
				await _handle_terrain_heal(event, state, board, sfx)
			"unit_healed":
				await _handle_unit_healed(event, state, board, sfx)
			"unit_assisted":
				await _handle_unit_assisted(event, state, board, sfx)
			"status_applied":
				await _handle_status_applied(event, state, board, sfx)
			"status_cured":
				await _handle_status_cured(event, state, board, sfx)
			"status_tick":
				await _handle_status_tick(event, state, board, sfx)
			"terrain_damage":
				await _handle_terrain_damage(event, state, board, sfx)
			"terrain_attacked":
				await _handle_terrain_attacked(event, state, board, sfx)
			"terrain_changed":
				await _handle_terrain_changed(event, state, board, sfx)
			"item_used":
				await _handle_item_used(event, state, board, sfx)
			"xp_gained":
				await _handle_xp_gained(event, state, board, sfx)
			"unit_leveled_up":
				await _handle_unit_leveled_up(event, state, board, sfx)
			"job_xp_gained":
				await _handle_job_xp_gained(event, board)
			"bond_gained":
				await _handle_bond_gained(event, state, board, sfx)
			_:
				pass

	board.sync_tiles_from_state(state)
	board.sync_units(state, true)


func _focus_fast_reinforcements(
	events: Array[Dictionary],
	state: BattleState,
	board: BoardView
) -> void:
	if events.is_empty():
		return
	for event: Dictionary in events:
		if String(event.get("type", "")) != "reinforcements_arrived":
			continue
		var ids: Array[String] = _extract_unit_ids(event.get("unit_ids", []))
		if ids.is_empty():
			continue
		if state != null and state.is_fog_enabled():
			var visible_ids: Array[String] = []
			for uid: String in ids:
				if state.is_unit_visible_to_player(uid):
					visible_ids.append(uid)
				else:
					var hidden_view: UnitView = board.get_unit_view(uid)
					if hidden_view != null:
						hidden_view.set_fog_hidden(true)
			ids = visible_ids
		if ids.is_empty():
			continue
		var first_id: String = ids[0]
		var uv: UnitView = board.get_unit_view(first_id)
		var unit: UnitInstance = state.get_unit(first_id)
		var cam: TacticalCamera = board.get_camera()
		if cam != null:
			cam.focus_world_pos(_get_unit_world_pos(uv, unit, board), true)


func _handle_reinforcements_arrived(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var requested_ids: Array[String] = _extract_unit_ids(event.get("unit_ids", []))
	if requested_ids.is_empty():
		for unit: UnitInstance in state.get_all_units(false):
			if unit != null and board.get_unit_view(unit.unit_id) == null:
				requested_ids.append(unit.unit_id)

	var new_ids: Array[String] = []
	for uid: String in requested_ids:
		if board.get_unit_view(uid) == null:
			new_ids.append(uid)

	board.sync_units(state, true)
	var arrival_ids: Array[String] = new_ids if not new_ids.is_empty() else requested_ids
	if state != null and state.is_fog_enabled():
		var visible_ids: Array[String] = []
		for uid: String in arrival_ids:
			if state.is_unit_visible_to_player(uid):
				visible_ids.append(uid)
		for uid: String in requested_ids:
			if not state.is_unit_visible_to_player(uid):
				var hidden_view: UnitView = board.get_unit_view(uid)
				if hidden_view != null:
					hidden_view.set_fog_hidden(true)
		arrival_ids = visible_ids
	if arrival_ids.is_empty():
		return

	var first_id: String = arrival_ids[0]
	var first_unit: UnitInstance = state.get_unit(first_id)
	var first_view: UnitView = board.get_unit_view(first_id)
	await _show_points(board, [_get_unit_world_pos(first_view, first_unit, board)])

	if sfx != null and sfx.has_sfx("reinforcements"):
		_play_sfx(sfx, "reinforcements", 0.02)
	else:
		_play_sfx(sfx, "level_up", 0.03)
		_play_sfx(sfx, "phase_enemy" if String(event.get("faction", "")) == "enemy" else "phase_player", 0.04)

	var lead_view: UnitView = null
	for uid: String in arrival_ids:
		var uv: UnitView = board.get_unit_view(uid)
		if uv == null:
			continue
		uv.play_popup_text("REINFORCEMENTS!", COLOR_REINFORCEMENT_POPUP)
		if lead_view == null:
			lead_view = uv
		else:
			uv.play_spawn_in()

	if lead_view != null:
		lead_view.play_skill_banner("REINFORCEMENTS!", false)
		await lead_view.play_spawn_in()
	else:
		await _wait_seconds(SPAWN_BEAT_PAUSE)


func _handle_unit_moved(
	event: Dictionary,
	board: BoardView,
	sfx: SfxBank,
	state: BattleState = null
) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv == null:
		return

	var tile_path: Array[Vector2i] = _extract_tile_path(event.get("path", []))
	if tile_path.is_empty():
		return

	var end_tile: Vector2i = tile_path[-1]
	var walk_view: Array[Vector2i] = next_walk_view
	next_walk_view = []
	var fog_state: BattleState = state if state != null else _bound_state
	var walker: UnitInstance = fog_state.get_unit(unit_id) if fog_state != null else null
	if walker != null:
		tile_path = ActionStaging.get_path_in_sight(fog_state, walker, tile_path)
	if tile_path.is_empty():
		_advance_hidden_unit_view(uv, end_tile, board.get_tile_surface_world_pos(end_tile))
		return
	# Comes out of the fog at the first tile in sight.
	uv.set_fog_hidden(false)
	_present_unit(uv)

	var world_points: Array[Vector3] = []
	for tile: Vector2i in tile_path:
		world_points.append(board.get_tile_surface_world_pos(tile))

	var cam: TacticalCamera = board.get_camera()
	var cam3d: Camera3D = cam.get_camera() if cam != null else null
	# Face the first stride in movement direction relative to the active camera;
	# UnitView keeps updating facing per segment as the path turns.
	if world_points.size() >= 2:
		uv.face_toward_world_pos(world_points[1], cam3d)

	var move_speed: float = speed_scale
	uv.animation_speed_scale = move_speed
	var timing: Dictionary = UnitView.compute_move_timing(world_points, move_speed)
	var step_count: int = world_points.size() - 1
	if step_count > 0 and sfx != null:
		_schedule_move_step_sfx(timing, sfx)

	# One camera move per walk. It knows its end from the start and arrives with the unit.
	if cam != null:
		var walk_time: float = maxf(float(timing.get("duration", 0.0)), _scaled(MIN_FOLLOW_TIME))
		if follow_walks:
			var goal: Vector3 = world_points[-1]
			if not walk_view.is_empty():
				goal = Vector3.ZERO
				for tile: Vector2i in walk_view:
					goal += board.get_tile_surface_world_pos(tile) / float(walk_view.size())
			cam.glide_to(goal, walk_time)
		elif not walk_view.is_empty():
			board.show_tiles(walk_view, _clamped_speed_scale())

	await uv.animate_move_path(world_points)
	if tile_path[-1] != end_tile:
		_advance_hidden_unit_view(uv, end_tile, board.get_tile_surface_world_pos(end_tile))
	# What comes next, such as a menu beside the unit, needs a camera that stands still.
	if cam != null and is_inside_tree():
		await _wait_real_seconds(cam.get_glide_time_left())


## Brings the points into view first if they are not, and waits until the camera stands still.
func _show_points(board: BoardView, points: Array[Vector3]) -> void:
	var cam: TacticalCamera = board.get_camera()
	if cam == null or fast_mode:
		return
	var shown: Array[Vector3] = []
	for point: Vector3 in points:
		shown.append(point)
		shown.append(point + Vector3.UP * BoardView.UNIT_VIEW_HEIGHT)
	await _wait_real_seconds(cam.show_points(shown, _clamped_speed_scale()))


func _is_shown(uv: UnitView) -> bool:
	return uv != null and not uv.is_fog_hidden()


func _present_unit(uv: UnitView) -> void:
	if _is_shown(uv):
		unit_presented.emit(uv.unit_id, uv.get_display_hp())


func _advance_hidden_unit_view(
	uv: UnitView,
	to_tile: Vector2i,
	world_pos: Vector3
) -> void:
	if uv == null:
		return
	uv.set_fog_hidden(true)
	uv.reset_visual_state()
	uv.position = world_pos
	uv.tile_pos = to_tile


func _handle_combat_started(event: Dictionary, state: BattleState, board: BoardView) -> void:
	var attacker_id: String = String(event.get("attacker_id", ""))
	var defender_id: String = String(event.get("defender_id", ""))
	_active_combat_distance = maxi(1, int(event.get("distance", 1)))

	var atk_unit: UnitInstance = state.get_unit(attacker_id)
	var def_unit: UnitInstance = state.get_unit(defender_id)
	var atk_was_new: bool = atk_unit != null and board.get_unit_view(attacker_id) == null
	var def_was_new: bool = def_unit != null and board.get_unit_view(defender_id) == null
	if atk_was_new or def_was_new:
		board.sync_units(state, true)
	var atk_view: UnitView = board.get_unit_view(attacker_id)
	var def_view: UnitView = board.get_unit_view(defender_id)
	if atk_was_new and atk_view != null:
		await atk_view.play_spawn_in()
	if def_was_new and def_view != null:
		await def_view.play_spawn_in()

	# Ensure both combatants show their pre-combat HP bar and remain visible until
	# individual combat_strike / unit_defeated events resolve visually.
	if atk_view != null and atk_unit != null:
		var atk_hp_before: int = int(event.get("attacker_hp_before", atk_unit.hp))
		if atk_hp_before > 0 and _is_shown(atk_view):
			atk_view.visible = true
		_set_unit_visual_hp(atk_view, atk_unit, state.registry, atk_hp_before)

	if def_view != null and def_unit != null:
		var def_hp_before: int = int(event.get("defender_hp_before", def_unit.hp))
		if def_hp_before > 0 and _is_shown(def_view):
			def_view.visible = true
		_set_unit_visual_hp(def_view, def_unit, state.registry, def_hp_before)

	var atk_pos: Vector3 = _get_unit_world_pos(atk_view, atk_unit, board)
	var def_pos: Vector3 = _get_unit_world_pos(def_view, def_unit, board)
	var cam: TacticalCamera = board.get_camera()
	var cam3d: Camera3D = cam.get_camera() if cam != null else null

	if atk_view != null:
		atk_view.face_toward_world_pos(def_pos, cam3d)
	if def_view != null:
		def_view.face_toward_world_pos(atk_pos, cam3d)

	var in_sight: Array[Vector3] = []
	if _is_shown(atk_view):
		in_sight.append(atk_pos)
	if _is_shown(def_view):
		in_sight.append(def_pos)
	if in_sight.is_empty():
		return
	await _show_points(board, in_sight)
	await _wait_seconds(COMBAT_FOCUS_PAUSE)


func _handle_combat_strike(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var striker_id: String = String(event.get("attacker_id", ""))
	var target_id: String = String(event.get("defender_id", ""))
	var weapon_id: String = String(event.get("weapon_id", ""))
	var did_hit: bool = bool(event.get("hit", false))
	var did_crit: bool = bool(event.get("crit", false))
	var damage: int = int(event.get("damage", 0))
	var is_miss: bool = not did_hit

	var striker_unit: UnitInstance = state.get_unit(striker_id)
	var target_unit: UnitInstance = state.get_unit(target_id)
	if (
		(striker_unit != null and board.get_unit_view(striker_id) == null)
		or (target_unit != null and board.get_unit_view(target_id) == null)
	):
		board.sync_units(state, true)
	var striker_view: UnitView = board.get_unit_view(striker_id)
	var target_view: UnitView = board.get_unit_view(target_id)
	if target_view != null and target_unit != null and not _is_shown(striker_view) and not _is_shown(target_view):
		_set_unit_visual_hp(
			target_view, target_unit, state.registry, int(event.get("target_hp_after", target_unit.hp))
		)
		return
	_present_unit(target_view)
	if striker_view != null:
		striker_view.animation_speed_scale = speed_scale
	if target_view != null:
		target_view.animation_speed_scale = speed_scale

	var striker_world_pos: Vector3 = _get_unit_world_pos(striker_view, striker_unit, board)
	var target_world_pos: Vector3 = _get_unit_world_pos(target_view, target_unit, board)
	var cam: TacticalCamera = board.get_camera()
	var cam3d: Camera3D = cam.get_camera() if cam != null else null

	# Orient both combatants toward each other relative to the active camera before the strike.
	if striker_view != null:
		striker_view.face_toward_world_pos(target_world_pos, cam3d)
	if target_view != null:
		target_view.face_toward_world_pos(striker_world_pos, cam3d)

	var weapon_def: ItemDef = (
		state.registry.get_item_def(weapon_id)
		if state.registry != null and weapon_id != ""
		else null
	)
	var is_ranged: bool = _is_ranged_strike(weapon_id, striker_unit, target_unit, state.registry, event)
	var is_magic: bool = _is_magical_weapon(weapon_def)
	var style: String = resolve_attack_style(weapon_id, weapon_def)
	var presentation_style: String = style
	if is_magic:
		presentation_style = "tome"
	elif is_ranged:
		presentation_style = "bow"

	# Play category-flavored attack SFX with guarded legacy fallback.
	var swing_sfx: String = _attack_style_sfx(presentation_style)
	if sfx != null and sfx.has_sfx(swing_sfx):
		sfx.play(swing_sfx, 0.05)
	elif is_magic and sfx != null and sfx.has_sfx("attack_magic"):
		sfx.play("attack_magic", 0.05)
	else:
		_play_sfx(sfx, "attack_ranged" if is_ranged else "attack_melee", 0.05)

	if is_ranged:
		if striker_view != null:
			await striker_view.play_attack_style(target_world_pos, presentation_style, cam3d)
		await _play_ranged_projectile(striker_world_pos, target_world_pos, weapon_id, weapon_def, board)
	elif striker_view != null:
		await striker_view.play_attack_style(target_world_pos, presentation_style, cam3d)

	# Play impact SFX & camera shake on hit/crit.
	if is_miss:
		_play_sfx(sfx, "miss", 0.05)
	elif did_crit:
		_play_sfx(sfx, "crit", 0.03)
	else:
		var armored_target: bool = _is_armored_unit(target_unit, state.registry)
		if armored_target and sfx != null and sfx.has_sfx("armor_clang"):
			sfx.play("armor_clang", 0.04)
		elif armored_target and sfx != null and sfx.has_sfx("guard_block"):
			sfx.play("guard_block", 0.04)
		else:
			_play_sfx(sfx, "hit", 0.05)

	if cam != null and not is_miss:
		var shake_duration: float = _scaled(CRIT_SHAKE_DURATION if did_crit else HIT_SHAKE_DURATION)
		if did_crit:
			cam.trigger_shake(CRIT_SHAKE_INTENSITY, shake_duration)
		elif damage > 0:
			var style_shake: float = HIT_SHAKE_INTENSITY
			if presentation_style == "axe":
				style_shake *= 1.25
			elif presentation_style == "bow" or presentation_style == "tome":
				style_shake *= 0.75
			cam.trigger_shake(style_shake, shake_duration)

	# Update defender visual HP bar cleanly to post-strike HP without mutating BattleState.
	if target_view != null and target_unit != null:
		var hp_after: int = int(event.get("target_hp_after", target_unit.hp))
		_set_unit_visual_hp(target_view, target_unit, state.registry, hp_after)
		if is_miss:
			await target_view.play_dodge()
		else:
			await target_view.play_hit_reaction(damage, did_crit, false)

	await _wait_seconds(STRIKE_BEAT_PAUSE)


func _handle_weapon_broken(event: Dictionary, board: BoardView, sfx: SfxBank) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	if sfx != null:
		sfx.play("break_weapon", 0.04)
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv != null:
		uv.play_popup_text("BROKEN!", COLOR_GOLD_POPUP)
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _handle_unit_defeated(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank = null
) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var unit: UnitInstance = state.get_unit(unit_id)
	var uv: UnitView = board.get_unit_view(unit_id)
	if not _is_shown(uv):
		return
	_play_sfx(sfx, "unit_fall", 0.04)
	if unit != null:
		_set_unit_visual_hp(uv, unit, state.registry, 0)
	await uv.play_defeat()
	await _wait_seconds(STRIKE_BEAT_PAUSE)


func _handle_terrain_heal(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var amount: int = int(event.get("amount", 0))
	if amount <= 0:
		return
	var unit: UnitInstance = state.get_unit(unit_id)
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv == null:
		return
	if not _is_shown(uv):
		_set_unit_visual_hp(uv, unit, state.registry, int(event.get("hp_after", unit.hp if unit != null else 0)))
		return

	await _show_points(board, [_get_unit_world_pos(uv, unit, board)])
	_present_unit(uv)
	if sfx != null:
		sfx.play("heal", 0.03)
	if unit != null:
		var hp_after: int = int(event.get("hp_after", unit.hp))
		_set_unit_visual_hp(uv, unit, state.registry, hp_after)
	await uv.play_heal_reaction(amount)


func _is_visible_for_presentation(state: BattleState, unit_id: String) -> bool:
	if state == null or unit_id == "":
		return false
	return state.is_unit_visible_to_player(unit_id)


## True when the player can see the acting unit or the tile it acts on.
func _is_action_visible_for_presentation(state: BattleState, unit_id: String, tile: Vector2i) -> bool:
	if state == null or not state.is_fog_enabled():
		return true
	return state.is_tile_visible(tile, "player") or _is_visible_for_presentation(state, unit_id)


static func _status_accent_color(status_id: String) -> Color:
	match status_id.strip_edges().to_lower():
		"poison":
			return COLOR_STATUS_POISON_POPUP
		"regen":
			return COLOR_STATUS_REGEN_POPUP
		"guard_up":
			return COLOR_STATUS_GUARD_POPUP
		"power_up":
			return COLOR_STATUS_POWER_POPUP
		"slow":
			return COLOR_STATUS_SLOW_POPUP
		"torch":
			return UnitView.get_status_color("torch")
		_:
			return COLOR_GOLD_POPUP


static func _status_applied_popup_text(status_id: String) -> String:
	match status_id.strip_edges().to_lower():
		"poison":
			return "POISON!"
		"slow":
			return "SLOW!"
		"guard_up":
			return "GUARD+!"
		"power_up":
			return "POWER+!"
		"regen":
			return "REGEN!"
		"torch":
			return "TORCH +SIGHT!"
		_:
			return "%s!" % status_id.strip_edges().to_upper()


func _handle_unit_healed(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	if fast_mode or state == null or board == null:
		return
	var caster_id: String = String(event.get("unit_id", ""))
	var target_id: String = String(event.get("target_id", caster_id))
	var amount: int = int(event.get("amount", 0))
	if target_id == "" or amount <= 0:
		return
	if caster_id != "" and not _is_visible_for_presentation(state, caster_id):
		return
	if not _is_visible_for_presentation(state, target_id):
		return

	var caster_unit: UnitInstance = state.get_unit(caster_id) if caster_id != "" else null
	var target_unit: UnitInstance = state.get_unit(target_id)
	if (
		(caster_unit != null and board.get_unit_view(caster_id) == null)
		or (target_unit != null and board.get_unit_view(target_id) == null)
	):
		board.sync_units(state, true)
	var caster_view: UnitView = board.get_unit_view(caster_id) if caster_id != "" else null
	var target_view: UnitView = board.get_unit_view(target_id)
	if target_view == null:
		return

	var target_pos: Vector3 = _get_unit_world_pos(target_view, target_unit, board)
	var cam: TacticalCamera = board.get_camera()
	var cam3d: Camera3D = cam.get_camera() if cam != null else null
	var in_sight: Array[Vector3] = [target_pos]
	if caster_view != null:
		in_sight.append(_get_unit_world_pos(caster_view, caster_unit, board))
	await _show_points(board, in_sight)

	if caster_view != null:
		caster_view.animation_speed_scale = speed_scale
		caster_view.face_toward_world_pos(target_pos, cam3d)
		await caster_view.play_attack_style(target_pos, "tome", cam3d)

	target_view.animation_speed_scale = speed_scale
	_present_unit(target_view)
	if target_unit != null:
		var hp_after: int = int(event.get("hp_after", target_unit.hp))
		_set_unit_visual_hp(target_view, target_unit, state.registry, hp_after)
	if sfx != null:
		sfx.play("heal", 0.03)
	await target_view.play_heal_effect(amount)
	await _wait_seconds(POPUP_BEAT_PAUSE)


static func _assist_popup_text(assist_id: String) -> String:
	match assist_id.strip_edges().to_lower():
		"shove":
			return "SHOVE!"
		"reposition":
			return "REPOSITION!"
		"rally":
			return "RALLY!"
		"dance":
			return "REFRESH!"
		_:
			var clean: String = assist_id.strip_edges().to_upper()
			return "%s!" % clean if clean != "" else "ASSIST!"


static func _assist_popup_color(assist_id: String) -> Color:
	match assist_id.strip_edges().to_lower():
		"shove", "reposition":
			return COLOR_ASSIST_SHOVE_POPUP
		"rally":
			return COLOR_ASSIST_RALLY_POPUP
		"dance":
			return COLOR_ASSIST_REFRESH_POPUP
		_:
			return COLOR_GOLD_POPUP


func _is_unit_visible_for_assist(state: BattleState, unit_id: String) -> bool:
	if state == null:
		return false
	if not state.is_fog_enabled():
		return true
	return _is_visible_for_presentation(state, unit_id)


func _handle_unit_assisted(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	if fast_mode or state == null or board == null:
		return
	var assist_id: String = String(event.get("assist_id", "")).strip_edges().to_lower()
	if assist_id == "":
		return
	var actor_id: String = String(event.get("unit_id", event.get("actor_id", "")))
	var target_id: String = String(event.get("target_id", ""))

	match assist_id:
		"shove", "reposition":
			await _present_displacement_assist(
				assist_id, actor_id, target_id, event, state, board, sfx
			)
		"rally":
			await _present_rally_assist(actor_id, target_id, event, state, board, sfx)
		"dance":
			await _present_dance_assist(actor_id, target_id, state, board, sfx)


func _present_displacement_assist(
	assist_id: String,
	actor_id: String,
	target_id: String,
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var target_unit: UnitInstance = state.get_unit(target_id)
	var target_view: UnitView = board.get_unit_view(target_id)
	if target_unit != null and target_view == null:
		board.sync_units(state, true)
		target_view = board.get_unit_view(target_id)
	if target_id == "":
		return

	var to_pos: Vector2i = _extract_tile_pos(
		event, PackedStringArray(["to_pos", "to_tile", "dest_pos"])
	)
	if to_pos == BoardView.INVALID_TILE:
		if target_unit != null:
			to_pos = target_unit.pos
		elif target_view != null:
			to_pos = target_view.tile_pos
	if to_pos == BoardView.INVALID_TILE:
		return
	var target_world: Vector3 = board.get_tile_surface_world_pos(to_pos)

	if target_view == null:
		return

	var target_visible: bool = _is_unit_visible_for_assist(state, target_id)
	if not target_visible:
		# Respect fog: silently keep hidden views in sync without revealing or popping text.
		_advance_hidden_unit_view(target_view, to_pos, target_world)
		return

	var actor_view: UnitView = board.get_unit_view(actor_id)
	if actor_id != "" and actor_view == null:
		var actor_unit: UnitInstance = state.get_unit(actor_id)
		if actor_unit != null:
			board.sync_units(state, true)
			actor_view = board.get_unit_view(actor_id)
	var actor_visible: bool = actor_id != "" and _is_unit_visible_for_assist(state, actor_id)

	var cam: TacticalCamera = board.get_camera()
	var cam3d: Camera3D = cam.get_camera() if cam != null else null
	await _show_points(board, [target_world])
	if actor_view != null and actor_visible:
		actor_view.animation_speed_scale = speed_scale
		actor_view.face_toward_world_pos(target_world, cam3d)
	target_view.animation_speed_scale = speed_scale
	if actor_view != null and actor_visible:
		target_view.face_toward_world_pos(_get_unit_world_pos(actor_view, null, board), cam3d)

	target_view.play_popup_text(
		_assist_popup_text(assist_id),
		_assist_popup_color(assist_id)
	)
	_play_sfx(sfx, "swing_light", 0.05)
	_play_sfx(sfx, "move_step", 0.06)

	await _slide_unit_view_to_world(target_view, to_pos, target_world)
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _present_rally_assist(
	actor_id: String,
	target_id: String,
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var actor_unit: UnitInstance = state.get_unit(actor_id)
	var actor_view: UnitView = board.get_unit_view(actor_id)
	if actor_unit != null and actor_view == null:
		board.sync_units(state, true)
		actor_view = board.get_unit_view(actor_id)

	var affected_ids: Array[String] = _extract_unit_ids(event.get("affected_ids", []))
	if affected_ids.is_empty() and target_id != "":
		affected_ids.append(target_id)

	var actor_visible: bool = actor_id != "" and _is_unit_visible_for_assist(state, actor_id)
	var visible_affected: Array[String] = []
	for uid: String in affected_ids:
		if uid == "" or uid == actor_id:
			continue
		var unit: UnitInstance = state.get_unit(uid)
		if unit != null and board.get_unit_view(uid) == null:
			board.sync_units(state, true)
		if _is_unit_visible_for_assist(state, uid) and board.get_unit_view(uid) != null:
			visible_affected.append(uid)

	if not actor_visible and visible_affected.is_empty():
		return

	if actor_visible and actor_view != null:
		await _show_points(board, [_get_unit_world_pos(actor_view, actor_unit, board)])

	if actor_visible:
		_play_sfx(sfx, "heal", 0.03)
		_play_sfx(sfx, "level_up", 0.02)
		if actor_view != null:
			actor_view.animation_speed_scale = speed_scale
			actor_view.play_popup_text("RALLY!", COLOR_ASSIST_RALLY_POPUP)
	elif not visible_affected.is_empty():
		_play_sfx(sfx, "heal", 0.03)

	for uid: String in visible_affected:
		var ally_view: UnitView = board.get_unit_view(uid)
		if ally_view != null:
			ally_view.play_popup_text("+PWR/GRD", COLOR_ASSIST_ALLY_POPUP)

	if actor_visible and actor_view != null:
		await _play_golden_cast_pulse(actor_view)
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _present_dance_assist(
	actor_id: String,
	target_id: String,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var target_unit: UnitInstance = state.get_unit(target_id)
	var target_view: UnitView = board.get_unit_view(target_id)
	if target_unit != null and target_view == null:
		board.sync_units(state, true)
		target_view = board.get_unit_view(target_id)
	if target_id == "":
		# Even without a resolvable target view, keep acted dimming in sync with state.
		board.sync_units(state, true)
		return

	var target_visible: bool = _is_unit_visible_for_assist(state, target_id)
	var actor_view: UnitView = board.get_unit_view(actor_id) if actor_id != "" else null
	if actor_id != "" and actor_view == null:
		var actor_unit: UnitInstance = state.get_unit(actor_id)
		if actor_unit != null and state.is_fog_enabled() and _is_unit_visible_for_assist(state, actor_id):
			board.sync_units(state, true)
			actor_view = board.get_unit_view(actor_id)
	var actor_visible: bool = actor_id != "" and _is_unit_visible_for_assist(state, actor_id)

	if target_visible and target_view != null:
		var cam: TacticalCamera = board.get_camera()
		var cam3d: Camera3D = cam.get_camera() if cam != null else null
		var target_pos: Vector3 = _get_unit_world_pos(target_view, target_unit, board)
		await _show_points(board, [target_pos])
		if actor_view != null and actor_visible and actor_id != target_id:
			actor_view.animation_speed_scale = speed_scale
			actor_view.face_toward_world_pos(target_pos, cam3d)
		target_view.animation_speed_scale = speed_scale
		target_view.play_popup_text("REFRESH!", COLOR_ASSIST_REFRESH_POPUP)
		_play_sfx(sfx, "level_up", 0.02)
		_play_sfx(sfx, "spell_cast", 0.03)

	# Refresh acted dimming/visibility from the authoritative state (read-only observer sync).
	board.sync_units(state, true)
	if target_visible and actor_view != null and actor_visible and actor_id != target_id:
		await _play_golden_cast_pulse(actor_view)
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _play_golden_cast_pulse(uv: UnitView) -> void:
	if uv == null or fast_mode:
		return
	uv.animation_speed_scale = speed_scale
	await uv.play_impact_flash(Color(2.45, 1.95, 0.62, 1.0))


func _slide_unit_view_to_world(uv: UnitView, to_pos: Vector2i, target_world: Vector3) -> void:
	if uv == null:
		return
	if fast_mode or not uv.is_inside_tree():
		uv.position = target_world
		uv.tile_pos = to_pos
		return
	if uv.position.distance_to(target_world) < 0.0001:
		uv.position = target_world
		uv.tile_pos = to_pos
		return
	uv.reset_visual_state()
	var duration: float = _scaled(ASSIST_SLIDE_DURATION)
	var tween: Tween = uv.create_tween()
	if tween == null:
		uv.position = target_world
		uv.tile_pos = to_pos
		return
	tween.tween_property(uv, "position", target_world, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished
	if is_instance_valid(uv):
		uv.position = target_world
		uv.tile_pos = to_pos


func _handle_status_applied(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	_sfx: SfxBank
) -> void:
	if fast_mode or state == null or board == null:
		return
	var unit_id: String = String(event.get("unit_id", event.get("target_id", "")))
	var status_id: String = String(event.get("status_id", ""))
	if unit_id == "" or status_id == "":
		return
	if not _is_visible_for_presentation(state, unit_id):
		return

	var unit: UnitInstance = state.get_unit(unit_id)
	if unit != null and board.get_unit_view(unit_id) == null:
		board.sync_units(state, true)
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv == null:
		return

	uv.set_status_badge(status_id)
	uv.play_popup_text(
		_status_applied_popup_text(status_id),
		_status_accent_color(status_id)
	)
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _handle_status_cured(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	if state == null or board == null:
		return
	var target_id: String = String(event.get("target_id", event.get("unit_id", "")))
	if target_id == "":
		return
	var target_unit: UnitInstance = state.get_unit(target_id)
	var target_view: UnitView = board.get_unit_view(target_id)
	if target_unit != null and target_view == null:
		board.sync_units(state, true)
		target_view = board.get_unit_view(target_id)
	if target_unit != null and target_view != null:
		target_view.sync_from_unit(
			target_unit,
			state.registry,
			board.get_tile_surface_world_pos(target_unit.pos),
			true
		)
	if fast_mode:
		return
	if target_view == null:
		return
	if not _is_visible_for_presentation(state, target_id):
		return

	await _show_points(board, [_get_unit_world_pos(target_view, target_unit, board)])
	_play_sfx(sfx, "heal", 0.03)
	target_view.animation_speed_scale = speed_scale
	target_view.play_popup_text("CURED!", COLOR_STATUS_CURED_POPUP)
	await target_view.play_heal_reaction(0, false)
	await _wait_seconds(STATUS_CURED_PAUSE)


func _handle_status_tick(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	_sfx: SfxBank
) -> void:
	if fast_mode or state == null or board == null:
		return
	var unit_id: String = String(event.get("unit_id", event.get("target_id", "")))
	var delta: int = int(event.get("delta", 0))
	if unit_id == "" or delta == 0:
		return
	if not _is_visible_for_presentation(state, unit_id):
		return

	var unit: UnitInstance = state.get_unit(unit_id)
	if unit != null and board.get_unit_view(unit_id) == null:
		board.sync_units(state, true)
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv == null:
		return

	_present_unit(uv)
	if delta < 0:
		uv.play_popup_text("-%d PSN" % absi(delta), COLOR_STATUS_DAMAGE_POPUP)
	else:
		uv.play_popup_text("+%d" % delta, COLOR_HEAL_POPUP)

	if unit != null:
		var max_hp: int = unit.get_max_hp(state.registry)
		var hp_after: int = unit.hp
		if event.has("hp_after"):
			hp_after = int(event.get("hp_after", unit.hp))
		elif event.has("hp_before"):
			hp_after = int(event.get("hp_before", unit.hp)) + delta
		elif uv._last_hp == unit.hp:
			hp_after = clampi(unit.hp + delta, 0, max_hp)
		_set_unit_visual_hp(uv, unit, state.registry, clampi(hp_after, 0, max_hp))
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _handle_terrain_damage(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var amount: int = int(event.get("amount", event.get("damage", 0)))
	if amount <= 0:
		return
	var unit: UnitInstance = state.get_unit(unit_id)
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv == null:
		return
	if unit != null and not _is_action_visible_for_presentation(state, unit_id, unit.pos):
		_set_unit_visual_hp(uv, unit, state.registry, int(event.get("hp_after", unit.hp)))
		return

	var cam: TacticalCamera = board.get_camera()
	await _show_points(board, [_get_unit_world_pos(uv, unit, board)])
	_present_unit(uv)
	if cam != null:
		cam.trigger_shake(HIT_SHAKE_INTENSITY, HIT_SHAKE_DURATION)

	if sfx != null:
		sfx.play("hit", 0.05)
	if unit != null:
		var hp_after: int = int(event.get("hp_after", unit.hp))
		_set_unit_visual_hp(uv, unit, state.registry, hp_after)
	uv.play_popup_text("BURN -%d" % amount, COLOR_EMBER_POPUP)
	await uv.play_hit_reaction(amount, false, false, false)
	await _wait_seconds(STRIKE_BEAT_PAUSE)


func _handle_terrain_attacked(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var attacker_id: String = String(event.get("attacker_id", event.get("unit_id", "")))
	var target_pos: Vector2i = _extract_tile_pos(event, PackedStringArray(["target_pos", "pos", "tile", "tile_pos"]))
	if target_pos == BoardView.INVALID_TILE:
		return
	if not _is_action_visible_for_presentation(state, attacker_id, target_pos):
		return

	var dmg: int = int(event.get("damage", event.get("amount", 0)))
	var transformed: bool = bool(event.get("transformed", event.get("destroyed", false)))
	var weapon_id: String = String(event.get("weapon_id", ""))

	var atk_unit: UnitInstance = state.get_unit(attacker_id)
	var atk_view: UnitView = board.get_unit_view(attacker_id)
	if weapon_id == "" and atk_unit != null:
		var eq_weapon: ItemInstance = atk_unit.get_equipped_weapon()
		if eq_weapon != null:
			weapon_id = eq_weapon.item_id

	var weapon_def: ItemDef = (
		state.registry.get_item_def(weapon_id)
		if state.registry != null and weapon_id != ""
		else null
	)

	var atk_world_pos: Vector3 = _get_unit_world_pos(atk_view, atk_unit, board)
	var target_world_pos: Vector3 = board.get_tile_surface_world_pos(target_pos)
	var cam: TacticalCamera = board.get_camera()
	var cam3d: Camera3D = cam.get_camera() if cam != null else null

	var in_sight: Array[Vector3] = [target_world_pos]
	if _is_shown(atk_view):
		in_sight.append(atk_world_pos)
	await _show_points(board, in_sight)
	if atk_view != null:
		atk_view.face_toward_world_pos(target_world_pos, cam3d)

	var dist: int = TacticalGrid.manhattan(atk_unit.pos, target_pos) if atk_unit != null else 1
	var is_magic: bool = _is_magical_weapon(weapon_def)
	var is_ranged: bool = (
		dist >= 2
		or is_magic
		or (weapon_def != null and (weapon_def.weapon_category == "bow" or weapon_def.min_range > 1))
	)
	var style: String = resolve_attack_style(weapon_id, weapon_def)
	var presentation_style: String = "tome" if is_magic else ("bow" if is_ranged else style)
	var swing_sfx: String = _attack_style_sfx(presentation_style)
	if sfx != null and sfx.has_sfx(swing_sfx):
		sfx.play(swing_sfx, 0.05)
	elif is_magic and sfx != null and sfx.has_sfx("attack_magic"):
		sfx.play("attack_magic", 0.05)
	else:
		_play_sfx(sfx, "attack_ranged" if is_ranged else "attack_melee", 0.05)

	if is_ranged:
		if atk_view != null:
			await atk_view.play_attack_style(target_world_pos, presentation_style, cam3d)
		await _play_ranged_projectile(atk_world_pos, target_world_pos, weapon_id, weapon_def, board)
	elif atk_view != null:
		await atk_view.play_attack_style(target_world_pos, presentation_style, cam3d)

	if sfx != null:
		if sfx.has_sfx("terrain_hit"):
			sfx.play("terrain_hit", 0.05)
		else:
			_play_sfx(sfx, "hit", 0.05)

	if cam != null:
		cam.trigger_shake(HIT_SHAKE_INTENSITY * 1.4, _scaled(HIT_SHAKE_DURATION * 1.3))

	var popup_str: String = "-%d" % dmg if dmg > 0 else "HIT!"
	board.play_terrain_impact_effect(target_pos, popup_str, COLOR_EMBER_POPUP, transformed)
	await _wait_seconds(STRIKE_BEAT_PAUSE)


func _handle_terrain_changed(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var pos: Vector2i = _extract_tile_pos(event, PackedStringArray(["pos", "target_pos", "tile", "tile_pos"]))
	if pos == BoardView.INVALID_TILE:
		return

	var to_terrain: String = String(event.get("to_terrain", event.get("new_terrain", event.get("terrain_id", ""))))
	if to_terrain == "" and state.grid != null:
		to_terrain = state.grid.get_terrain_id(pos)

	board.rebuild_tile(pos, state)
	if not _is_action_visible_for_presentation(state, String(event.get("actor_id", "")), pos):
		return

	var is_fire: bool = (to_terrain == "burning_forest" or to_terrain == "scorched_earth")
	if sfx != null:
		if is_fire and sfx.has_sfx("terrain_ignite"):
			sfx.play("terrain_ignite", 0.04)
		elif not is_fire and sfx.has_sfx("terrain_break"):
			sfx.play("terrain_break", 0.04)
		else:
			sfx.play("break_weapon", 0.04)

	var cam: TacticalCamera = board.get_camera()
	if cam != null:
		cam.trigger_shake(CRIT_SHAKE_INTENSITY * 0.85, CRIT_SHAKE_DURATION * 0.85)

	var banner_text: String = "IGNITED!" if is_fire else "BROKEN!"
	var banner_col: Color = COLOR_EMBER_POPUP if is_fire else COLOR_GOLD_POPUP
	board.play_terrain_impact_effect(pos, banner_text, banner_col, true)
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _handle_xp_gained(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var gained: int = int(event.get("gained", event.get("amount", event.get("xp", 0))))
	if gained <= 0:
		return
	var unit_id: String = String(event.get("unit_id", ""))
	var unit: UnitInstance = state.get_unit(unit_id)
	if unit == null or unit.faction != "player":
		return
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv != null:
		if sfx != null and sfx.has_sfx("xp_tick"):
			sfx.play("xp_tick", 0.04)
		uv.play_popup_text("+%d XP" % gained, COLOR_XP_POPUP)
	await _wait_seconds(STRIKE_BEAT_PAUSE)


func _handle_unit_leveled_up(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var new_level: int = int(event.get("new_level", event.get("level", 2)))
	var unit: UnitInstance = state.get_unit(unit_id)
	var uv: UnitView = board.get_unit_view(unit_id)
	if not _is_shown(uv):
		return

	await _show_points(board, [_get_unit_world_pos(uv, unit, board)])
	if sfx != null:
		if sfx.has_sfx("level_up"):
			sfx.play("level_up", 0.02)
		else:
			sfx.play("heal", 0.03)

	if unit != null:
		_set_unit_visual_hp(uv, unit, state.registry, unit.hp)

	uv.play_skill_banner("LEVEL UP! Lv %d" % new_level, false)
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _handle_item_used(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var effect_type: String = String(event.get("effect_type", ""))
	var amount: int = int(event.get("amount", 0))
	if effect_type != "heal_hp" and amount <= 0:
		return

	var target_id: String = String(event.get("target_id", ""))
	if target_id == "":
		target_id = String(event.get("unit_id", ""))
	var target_unit: UnitInstance = state.get_unit(target_id)
	var target_view: UnitView = board.get_unit_view(target_id)
	if not _is_shown(target_view):
		return

	await _show_points(board, [_get_unit_world_pos(target_view, target_unit, board)])
	_present_unit(target_view)
	if sfx != null:
		sfx.play("heal", 0.03)
	if target_unit != null:
		var hp_after: int = int(event.get("hp_after", target_unit.hp))
		_set_unit_visual_hp(target_view, target_unit, state.registry, hp_after)
	await target_view.play_heal_reaction(amount)


func _handle_job_xp_gained(event: Dictionary, board: BoardView) -> void:
	if not bool(event.get("newly_mastered", false)):
		return
	var unit_id: String = String(event.get("unit_id", ""))
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv != null:
		uv.play_popup_text("CLASS MASTERED!", COLOR_GOLD_POPUP)
	await _wait_seconds(POPUP_BEAT_PAUSE)


func _is_bond_view_visible(state: BattleState, view: UnitView, unit_id: String) -> bool:
	if view == null or not is_instance_valid(view):
		return false
	if view.is_fog_hidden() or not view.visible:
		return false
	if state != null and state.is_fog_enabled():
		return state.is_unit_visible_to_player(unit_id)
	return true


func _handle_bond_gained(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	if fast_mode or state == null or board == null:
		return
	var unit_a: String = String(event.get("unit_a", ""))
	var unit_b: String = String(event.get("unit_b", ""))
	var view_a: UnitView = board.get_unit_view(unit_a) if unit_a != "" else null
	var view_b: UnitView = board.get_unit_view(unit_b) if unit_b != "" else null
	var visible_a: bool = _is_bond_view_visible(state, view_a, unit_a)
	var visible_b: bool = _is_bond_view_visible(state, view_b, unit_b)

	if bool(event.get("ranked_up", false)):
		if visible_a:
			await _show_points(board, [_get_unit_world_pos(view_a, state.get_unit(unit_a), board)])
		if sfx != null and sfx.has_sfx("level_up"):
			sfx.play("level_up", 0.02)
		else:
			_play_sfx(sfx, "confirm", 0.03)
		var label: String = "BOND RANK %s!" % String(event.get("rank", "C"))
		if visible_a:
			view_a.play_bond_sparkle(label)
		if visible_b:
			view_b.play_bond_sparkle(label)
		await _wait_seconds(0.35)
	else:
		if visible_a:
			view_a.play_bond_sparkle("BOND+")
		await _wait_seconds(0.10)


func _handle_skill_triggered(
	event: Dictionary,
	state: BattleState,
	board: BoardView,
	sfx: SfxBank
) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var skill_id: String = String(event.get("skill_id", ""))
	var effect_stat: String = String(event.get("effect_stat", ""))
	var amount: int = int(event.get("amount", 0))

	var skill_name: String = skill_id
	if state.registry != null and skill_id != "":
		var skill_def: SkillDef = state.registry.get_skill_def(skill_id)
		if skill_def != null and skill_def.name != "":
			skill_name = skill_def.name
	if skill_name == "":
		skill_name = "Skill"

	var unit: UnitInstance = state.get_unit(unit_id)
	var uv: UnitView = board.get_unit_view(unit_id)
	if uv == null:
		return

	if effect_stat == "heal_hp" or effect_stat == "heal_pct":
		var heal_banner: String = (
			"%s +%d HP" % [skill_name, amount] if amount > 0 else skill_name
		)
		uv.play_skill_banner(heal_banner, true)
		if sfx != null:
			sfx.play("heal", 0.03)
		if unit != null:
			var hp_after: int = int(event.get("hp_after", unit.hp))
			_set_unit_visual_hp(uv, unit, state.registry, hp_after)
		await _wait_seconds(SKILL_BANNER_PAUSE)
	elif effect_stat == "damage_out":
		var chip_banner: String = (
			"%s -%d" % [skill_name, amount] if amount > 0 else skill_name
		)
		uv.play_skill_banner(chip_banner, false)

		var target_id: String = String(event.get("target_id", ""))
		var victim_id: String = target_id if target_id != "" else unit_id
		var victim_unit: UnitInstance = state.get_unit(victim_id)
		var victim_view: UnitView = board.get_unit_view(victim_id)
		if victim_view != null and victim_unit != null:
			if target_id != "" and event.has("target_hp_after"):
				_set_unit_visual_hp(victim_view, victim_unit, state.registry, int(event.get("target_hp_after", victim_unit.hp)))
			elif event.has("hp_after"):
				_set_unit_visual_hp(victim_view, victim_unit, state.registry, int(event.get("hp_after", victim_unit.hp)))
		if sfx != null and amount > 0:
			sfx.play("hit", 0.06)
		if victim_view != null:
			await victim_view.play_impact_flash()
		await _wait_seconds(STRIKE_BEAT_PAUSE)
	elif effect_stat == "job_xp":
		var xp_banner: String = (
			"%s +%d XP" % [skill_name, amount] if amount > 0 else skill_name
		)
		uv.play_skill_banner(xp_banner, false)
		await _wait_seconds(SKILL_BANNER_PAUSE)
	else:
		uv.play_skill_banner(skill_name, false)
		await _wait_seconds(SKILL_BANNER_PAUSE)


func _play_ranged_projectile(
	striker_world_pos: Vector3,
	target_world_pos: Vector3,
	weapon_id: String,
	weapon_def: ItemDef,
	board: BoardView
) -> void:
	if fast_mode or board == null or not is_inside_tree():
		return

	var effects_root: Node3D = board.get_effects_root()
	if effects_root == null or not effects_root.is_inside_tree():
		return

	var start_world: Vector3 = striker_world_pos + Vector3(0.0, PROJECTILE_CHEST_HEIGHT, 0.0)
	var end_world: Vector3 = target_world_pos + Vector3(0.0, PROJECTILE_CHEST_HEIGHT, 0.0)
	var start_local: Vector3 = effects_root.to_local(start_world)
	var end_local: Vector3 = effects_root.to_local(end_world)

	var style: String = _resolve_projectile_style(weapon_id, weapon_def)
	var proj_bundle: Dictionary = _build_projectile_node(style, weapon_id)
	var proj_root: Node3D = proj_bundle["root"] as Node3D
	var spin_pivot: Node3D = proj_bundle.get("spin_pivot", null) as Node3D
	var halo_mesh: Node3D = proj_bundle.get("halo", null) as Node3D

	proj_root.position = start_local
	var flat_travel: Vector3 = Vector3(end_local.x - start_local.x, 0.0, end_local.z - start_local.z)
	if flat_travel.length_squared() > 0.000001:
		_orient_along_direction(proj_root, flat_travel)
	effects_root.add_child(proj_root)

	var travel_dist: float = start_local.distance_to(end_local)
	var duration: float = _scaled(clampf(0.15 + travel_dist * 0.055, 0.18, 0.36))
	var base_arc: float = clampf(0.16 + travel_dist * 0.11, 0.20, 0.65)
	var arc_height: float = base_arc * 0.62 if style == "tome" else base_arc

	var tween: Tween = create_tween()
	var step_fn: Callable = func(t: float) -> void:
		if not is_instance_valid(proj_root):
			return
		var pos: Vector3 = _eval_arc_point(start_local, end_local, arc_height, t)
		proj_root.position = pos

		if style == "bow" or style == "lance":
			var p_prev: Vector3 = _eval_arc_point(start_local, end_local, arc_height, maxf(0.0, t - 0.02))
			var p_next: Vector3 = _eval_arc_point(start_local, end_local, arc_height, minf(1.0, t + 0.02))
			_orient_along_direction(proj_root, p_next - p_prev)
		elif style == "axe" and is_instance_valid(spin_pivot):
			spin_pivot.rotation.x = -t * TAU * 3.5
		elif style == "tome" and is_instance_valid(halo_mesh):
			var s: float = 1.0 + 0.18 * sin(t * TAU * 3.0)
			halo_mesh.scale = Vector3(s, s, s)

	tween.tween_method(step_fn, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

	if is_instance_valid(proj_root):
		if proj_root.get_parent() != null:
			proj_root.get_parent().remove_child(proj_root)
		proj_root.queue_free()


static func _eval_arc_point(start_pt: Vector3, end_pt: Vector3, arc_height: float, t: float) -> Vector3:
	var p: Vector3 = start_pt.lerp(end_pt, t)
	p.y += sin(t * PI) * arc_height
	return p


static func _orient_along_direction(node: Node3D, dir: Vector3) -> void:
	if node == null or dir.length_squared() < 0.000001:
		return
	var forward: Vector3 = dir.normalized()
	var up_vec: Vector3 = Vector3.UP
	if absf(forward.dot(up_vec)) > 0.98:
		up_vec = Vector3.FORWARD
	node.basis = Basis.looking_at(forward, up_vec)


static func _resolve_projectile_style(weapon_id: String, weapon_def: ItemDef) -> String:
	var category: String = weapon_def.weapon_category if weapon_def != null else ""
	var dmg_type: String = weapon_def.damage_type if weapon_def != null else ""
	if category == "tome" or dmg_type == "magical":
		return "tome"
	if category == "axe" or weapon_id.contains("axe"):
		return "axe"
	if category == "lance" or weapon_id.contains("javelin") or weapon_id.contains("spear"):
		return "lance"
	return "bow"


static func _build_projectile_node(style: String, weapon_id: String) -> Dictionary:
	var root: Node3D = Node3D.new()
	match style:
		"tome":
			root.name = "Projectile_Tome"
			var is_dark: bool = (
				weapon_id.contains("dark")
				or weapon_id.contains("shadow")
				or weapon_id.contains("flux")
			)
			var core_color: Color = Color("#c084fc") if is_dark else Color("#fb923c")
			var halo_color: Color = Color(0.55, 0.22, 0.96, 0.42) if is_dark else Color(0.72, 0.34, 0.98, 0.38)

			var core_mesh: SphereMesh = SphereMesh.new()
			core_mesh.radius = 0.11
			core_mesh.height = 0.22
			core_mesh.radial_segments = 12
			core_mesh.rings = 6

			var core_mat: StandardMaterial3D = StandardMaterial3D.new()
			core_mat.albedo_color = core_color
			core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			core_mat.emission_enabled = true
			core_mat.emission = core_color
			core_mat.emission_energy_multiplier = 2.4

			var core_inst: MeshInstance3D = MeshInstance3D.new()
			core_inst.name = "MagicCore"
			core_inst.mesh = core_mesh
			core_inst.material_override = core_mat
			core_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(core_inst)

			var halo_sphere: SphereMesh = SphereMesh.new()
			halo_sphere.radius = 0.19
			halo_sphere.height = 0.38
			halo_sphere.radial_segments = 12
			halo_sphere.rings = 6

			var halo_mat: StandardMaterial3D = StandardMaterial3D.new()
			halo_mat.albedo_color = halo_color
			halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			halo_mat.emission_enabled = true
			halo_mat.emission = Color(halo_color.r, halo_color.g, halo_color.b, 1.0)
			halo_mat.emission_energy_multiplier = 1.65

			var halo_inst: MeshInstance3D = MeshInstance3D.new()
			halo_inst.name = "MagicHalo"
			halo_inst.mesh = halo_sphere
			halo_inst.material_override = halo_mat
			halo_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(halo_inst)
			return { "root": root, "halo": halo_inst }

		"axe":
			root.name = "Projectile_Axe"
			var spin_pivot: Node3D = Node3D.new()
			spin_pivot.name = "SpinPivot"
			root.add_child(spin_pivot)

			var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
			wood_mat.albedo_color = Color("#7c4a26")
			wood_mat.roughness = 0.78

			var iron_mat: StandardMaterial3D = StandardMaterial3D.new()
			iron_mat.albedo_color = Color("#cbd5e1")
			iron_mat.metallic = 0.80
			iron_mat.roughness = 0.28
			iron_mat.emission_enabled = true
			iron_mat.emission = Color("#94a3b8")
			iron_mat.emission_energy_multiplier = 0.25

			var handle_box: BoxMesh = BoxMesh.new()
			handle_box.size = Vector3(0.04, 0.38, 0.055)
			var handle_inst: MeshInstance3D = MeshInstance3D.new()
			handle_inst.name = "AxeHandle"
			handle_inst.mesh = handle_box
			handle_inst.material_override = wood_mat
			handle_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spin_pivot.add_child(handle_inst)

			var blade_box: BoxMesh = BoxMesh.new()
			blade_box.size = Vector3(0.032, 0.17, 0.24)
			var blade_inst: MeshInstance3D = MeshInstance3D.new()
			blade_inst.name = "AxeBlade"
			blade_inst.mesh = blade_box
			blade_inst.material_override = iron_mat
			blade_inst.position = Vector3(0.0, 0.11, -0.075)
			blade_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spin_pivot.add_child(blade_inst)
			return { "root": root, "spin_pivot": spin_pivot }

		_:
			var is_lance: bool = (style == "lance")
			root.name = "Projectile_Javelin" if is_lance else "Projectile_Arrow"

			var shaft_len: float = 0.70 if is_lance else 0.52
			var shaft_rad: float = 0.024 if is_lance else 0.015
			var tip_len: float = 0.17 if is_lance else 0.11
			var tip_rad: float = 0.048 if is_lance else 0.034

			var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
			wood_mat.albedo_color = Color("#8c5a2b") if is_lance else Color("#a16b3b")
			wood_mat.roughness = 0.72

			var steel_mat: StandardMaterial3D = StandardMaterial3D.new()
			steel_mat.albedo_color = Color("#e2e8f0")
			steel_mat.metallic = 0.85
			steel_mat.roughness = 0.24
			steel_mat.emission_enabled = true
			steel_mat.emission = Color("#cbd5e1")
			steel_mat.emission_energy_multiplier = 0.35

			var shaft_cyl: CylinderMesh = CylinderMesh.new()
			shaft_cyl.top_radius = shaft_rad
			shaft_cyl.bottom_radius = shaft_rad
			shaft_cyl.height = shaft_len
			shaft_cyl.radial_segments = 8

			var shaft_inst: MeshInstance3D = MeshInstance3D.new()
			shaft_inst.name = "Shaft"
			shaft_inst.mesh = shaft_cyl
			shaft_inst.material_override = wood_mat
			shaft_inst.rotation.x = PI * 0.5
			shaft_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(shaft_inst)

			var tip_cone: CylinderMesh = CylinderMesh.new()
			tip_cone.top_radius = 0.0
			tip_cone.bottom_radius = tip_rad
			tip_cone.height = tip_len
			tip_cone.radial_segments = 8

			var tip_inst: MeshInstance3D = MeshInstance3D.new()
			tip_inst.name = "Tip"
			tip_inst.mesh = tip_cone
			tip_inst.material_override = steel_mat
			tip_inst.rotation.x = -PI * 0.5
			tip_inst.position = Vector3(0.0, 0.0, -(shaft_len * 0.5 + tip_len * 0.45))
			tip_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(tip_inst)

			if not is_lance:
				var fletch_mat: StandardMaterial3D = StandardMaterial3D.new()
				fletch_mat.albedo_color = Color("#f8fafc")
				fletch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				fletch_mat.emission_enabled = true
				fletch_mat.emission = Color("#fde68a")
				fletch_mat.emission_energy_multiplier = 0.55

				var fin_box: BoxMesh = BoxMesh.new()
				fin_box.size = Vector3(0.085, 0.012, 0.12)
				var fin_h: MeshInstance3D = MeshInstance3D.new()
				fin_h.name = "FletchingH"
				fin_h.mesh = fin_box
				fin_h.material_override = fletch_mat
				fin_h.position = Vector3(0.0, 0.0, shaft_len * 0.38)
				fin_h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(fin_h)

				var fin_v: MeshInstance3D = MeshInstance3D.new()
				fin_v.name = "FletchingV"
				fin_v.mesh = fin_box
				fin_v.material_override = fletch_mat
				fin_v.position = Vector3(0.0, 0.0, shaft_len * 0.38)
				fin_v.rotation.z = PI * 0.5
				fin_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(fin_v)

			return { "root": root }


func _schedule_move_step_sfx(timing: Dictionary, sfx: SfxBank) -> void:
	if sfx == null or not is_inside_tree():
		return
	var times: Array[float] = []
	var raw_times: Variant = timing.get("footfall_times", [])
	if raw_times is Array:
		for entry: Variant in (raw_times as Array):
			times.append(maxf(0.0, float(entry)))
	if times.is_empty():
		return
	var sfx_tween: Tween = create_tween()
	var prev_time: float = 0.0
	for i: int in range(times.size()):
		var t: float = maxf(times[i], prev_time)
		var gap: float = t - prev_time
		if gap > 0.0:
			sfx_tween.tween_interval(gap)
		sfx_tween.tween_callback(func() -> void:
			if is_instance_valid(sfx) and sfx.has_sfx("move_step"):
				sfx.play("move_step", 0.08)
		)
		prev_time = t


func _clamped_speed_scale() -> float:
	return clampf(speed_scale, 0.25, 4.0)


func _scaled(seconds: float) -> float:
	return seconds / _clamped_speed_scale()


static func resolve_attack_style(weapon_id: String, weapon_def: ItemDef) -> String:
	var category: String = weapon_def.weapon_category.to_lower() if weapon_def != null else ""
	var dmg_type: String = weapon_def.damage_type.to_lower() if weapon_def != null else ""
	var lower_id: String = weapon_id.to_lower()
	if category == "tome" or dmg_type == "magical":
		return "tome"
	match category:
		"sword", "lance", "axe", "bow":
			return category
		"fist", "claw", "monster", "beast":
			return "claw"
		_:
			pass
	if lower_id.contains("tome") or lower_id.contains("magic") or lower_id.contains("staff"):
		return "tome"
	if lower_id.contains("bow") or lower_id.contains("arrow"):
		return "bow"
	if lower_id.contains("axe") or lower_id.contains("hammer") or lower_id.contains("maul"):
		return "axe"
	if lower_id.contains("lance") or lower_id.contains("spear") or lower_id.contains("javelin") or lower_id.contains("halberd"):
		return "lance"
	if lower_id.contains("claw") or lower_id.contains("monster") or lower_id.contains("beast"):
		return "claw"
	if lower_id.contains("sword") or lower_id.contains("blade") or lower_id.contains("rapier") or lower_id.contains("saber"):
		return "sword"
	return "sword"


static func _attack_style_sfx(style: String) -> String:
	match style:
		"axe":
			return "swing_heavy"
		"lance":
			return "thrust_lance"
		"bow":
			return "bow_release"
		"tome":
			return "magic_charge"
		"claw":
			return "swing_light"
		_:
			return "swing_light"


static func _is_armored_unit(unit: UnitInstance, registry: DataRegistry) -> bool:
	if unit == null or registry == null:
		return false
	var class_def: ClassDef = registry.get_class_def(unit.active_class_id)
	if class_def == null:
		return false
	if class_def.movement_type == "armored":
		return true
	return class_def.tags.has("armored") or class_def.tags.has("heavy_armor")


func _play_sfx(sfx: SfxBank, sfx_id: String, pitch: float = 0.05) -> void:
	if sfx == null or sfx_id == "":
		return
	if sfx.has_sfx(sfx_id):
		sfx.play(sfx_id, pitch)


static func _extract_unit_ids(raw_ids: Variant) -> Array[String]:
	var ids: Array[String] = []
	if raw_ids is Array:
		for entry: Variant in (raw_ids as Array):
			var uid: String = String(entry)
			if uid != "" and not ids.has(uid):
				ids.append(uid)
	elif raw_ids is PackedStringArray:
		for entry: String in (raw_ids as PackedStringArray):
			if entry != "" and not ids.has(entry):
				ids.append(entry)
	elif raw_ids is String:
		var single_id: String = String(raw_ids)
		if single_id != "":
			ids.append(single_id)
	return ids


func _wait_seconds(seconds: float) -> void:
	if fast_mode or seconds <= 0.0:
		return
	var scaled_seconds: float = _scaled(seconds)
	if scaled_seconds <= 0.0 or not is_inside_tree():
		return
	await _wait_real_seconds(scaled_seconds)


## Waits whatever the animation speed is. Ends at once when the player skips.
func _wait_real_seconds(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0 and not fast_mode and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()


func _is_ranged_strike(
	weapon_id: String,
	striker: UnitInstance,
	target: UnitInstance,
	registry: DataRegistry,
	event: Dictionary = {}
) -> bool:
	var dist: int = _active_combat_distance
	if striker != null and target != null:
		dist = TacticalGrid.manhattan(striker.pos, target.pos)
	elif event.has("distance"):
		dist = maxi(1, int(event.get("distance", _active_combat_distance)))
	if dist >= 2:
		return true
	if registry != null and weapon_id != "":
		var w_def: ItemDef = registry.get_item_def(weapon_id)
		if w_def != null:
			if (
				w_def.damage_type == "magical"
				or w_def.weapon_category == "bow"
				or w_def.weapon_category == "tome"
				or w_def.min_range > 1
			):
				return true
	return false


func _set_unit_visual_hp(
	uv: UnitView,
	unit: UnitInstance,
	registry: DataRegistry,
	display_hp: int
) -> void:
	if uv == null or unit == null:
		return
	var max_hp: int = unit.get_max_hp(registry) if registry != null else maxi(1, display_hp)
	uv.set_display_hp(display_hp, max_hp)
	if _is_shown(uv):
		health_presented.emit(unit.unit_id, uv.get_display_hp())


func _get_unit_world_pos(uv: UnitView, unit: UnitInstance, board: BoardView) -> Vector3:
	if uv != null:
		return uv.global_position if uv.is_inside_tree() else uv.position
	if unit != null and board != null:
		return board.get_tile_surface_world_pos(unit.pos)
	return Vector3.ZERO


static func _is_magical_weapon(weapon_def: ItemDef) -> bool:
	if weapon_def == null:
		return false
	return weapon_def.damage_type == "magical" or weapon_def.weapon_category == "tome"


static func _extract_tile_pos(event: Dictionary, keys: PackedStringArray) -> Vector2i:
	for key: String in keys:
		if not event.has(key):
			continue
		var raw: Variant = event[key]
		if raw is Vector2i:
			return raw as Vector2i
		if raw is Array and (raw as Array).size() >= 2:
			var arr: Array = raw as Array
			return Vector2i(int(arr[0]), int(arr[1]))
		if raw is Dictionary:
			var d: Dictionary = raw as Dictionary
			return Vector2i(int(d.get("x", -1)), int(d.get("y", -1)))
	if event.has("x") and event.has("y"):
		return Vector2i(int(event["x"]), int(event["y"]))
	return BoardView.INVALID_TILE


static func _extract_tile_path(raw_path: Variant) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not (raw_path is Array):
		return path
	for step: Variant in (raw_path as Array):
		if step is Vector2i:
			path.append(step as Vector2i)
		elif step is Array and (step as Array).size() >= 2:
			var pair: Array = step as Array
			path.append(Vector2i(int(pair[0]), int(pair[1])))
		elif step is Dictionary:
			var d: Dictionary = step as Dictionary
			path.append(Vector2i(int(d.get("x", 0)), int(d.get("y", 0))))
	return path
