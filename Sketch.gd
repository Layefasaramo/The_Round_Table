extends Control

const LOBBY_SCENE_PATH := "res://lobby.tscn"

var ui: SketchUI
var api: SketchAPI

var _time_left := 0.0
var _round_active := false
var _current_prompt := ""
var _reference_image: Image = null
var _submissions := {} # peer_id -> Dictionary
var _voters := {}      # voter_peer_id -> target_peer_id
var _committed_round_points := {} # peer_id -> int added to Network.players score

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	ui = SketchUI.new()
	ui.name = "SketchUI"
	add_child(ui)

	api = SketchAPI.new()
	api.name = "SketchAPI"
	add_child(api)

	var is_host := Network.is_active_host()
	ui.configure_for_host(is_host)
	ui.update_scoreboard(Network.players)

	ui.generate_sketch_requested.connect(_on_generate_sketch_requested)
	ui.reveal_scores_requested.connect(_on_reveal_scores_requested)
	ui.next_round_requested.connect(_on_next_round_requested)
	ui.finish_game_requested.connect(_on_finish_game_requested)
	ui.vote_cast.connect(_on_vote_cast)
	ui.return_lobby_requested.connect(_on_back_to_lobby_pressed)
	api.sketch_ready.connect(_on_sketch_ready)

	if Network.has_signal("players_updated") and not Network.players_updated.is_connected(_on_players_updated):
		Network.players_updated.connect(_on_players_updated)

	if is_host:
		ui.set_status("Type any prompt (e.g. 'tiger', 'rocket', 'guitar') and click Generate Sketch.")
	else:
		ui.set_status("Waiting for host to generate the sketch prompt...")

func _process(delta: float) -> void:
	if not _round_active:
		return
	_time_left = maxf(0.0, _time_left - delta)
	ui.set_timer(_time_left)
	if Network.is_active_host() and _time_left <= 0.0:
		_round_active = false
		_submit_local_drawing_and_reveal()

func _on_players_updated() -> void:
	ui.update_scoreboard(Network.players)

func _on_generate_sketch_requested(prompt_text: String, duration_sec: int) -> void:
	if not Network.is_active_host():
		return
	_current_prompt = prompt_text if not prompt_text.is_empty() else "tiger"
	_time_left = float(clampi(duration_sec, 15, 90))
	ui.set_status("Generating sketch for '%s'..." % _current_prompt)
	api.request_sketch(_current_prompt)

func _on_sketch_ready(prompt_text: String, img: Image, source_label: String) -> void:
	if not Network.is_active_host():
		return
	_current_prompt = prompt_text
	_reference_image = img
	var ref_png := PackedByteArray()
	if _reference_image != null and not _reference_image.is_empty():
		ref_png = _reference_image.save_png_to_buffer()
	start_round_broadcast.rpc(prompt_text, source_label, ref_png, _time_left)

@rpc("authority", "call_local", "reliable")
func start_round_broadcast(prompt_text: String, source_label: String, ref_png: PackedByteArray, duration: float) -> void:
	_current_prompt = prompt_text
	_time_left = duration
	_round_active = true
	_submissions.clear()
	_voters.clear()
	_committed_round_points.clear()

	_reference_image = null
	if not ref_png.is_empty():
		var img := Image.new()
		if img.load_png_from_buffer(ref_png) == OK and not img.is_empty():
			_reference_image = img

	ui.set_reference_image(_reference_image, _current_prompt)
	ui.hide_reveal()
	ui.clear_canvas()
	ui.set_drawing_enabled(true)
	ui.set_prompt_info(prompt_text, source_label)
	ui.set_timer(duration)
	ui.set_status("Draw '%s' before the timer runs out!" % prompt_text)

func _on_reveal_scores_requested() -> void:
	if not Network.is_active_host():
		return
	_round_active = false
	_submit_local_drawing_and_reveal()

func _submit_local_drawing_and_reveal() -> void:
	var my_png := ui.export_drawing_png_buffer()
	var my_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	if my_id == 0:
		my_id = 1
	_receive_submission(my_id, my_png)
	_broadcast_reveal_state()
	request_submissions.rpc()

@rpc("authority", "reliable")
func request_submissions() -> void:
	_round_active = false
	ui.set_drawing_enabled(false)
	var png_buf := ui.export_drawing_png_buffer()
	submit_drawing.rpc_id(1, png_buf)
	ui.set_status("Submitting your sketch & opening vote...")

@rpc("any_peer", "reliable")
func submit_drawing(png_buf: PackedByteArray) -> void:
	if not Network.is_active_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	_receive_submission(sender_id, png_buf)
	_broadcast_reveal_state()

func _receive_submission(peer_id: int, png_buf: PackedByteArray) -> void:
	var p_entry: Dictionary = Network.players.get(peer_id, Network.players.get(str(peer_id), { "name": "Player %d" % peer_id, "score": 0 }))
	var p_name := str(p_entry.get("name", "Player %d" % peer_id))

	var player_img := Image.new()
	var sim_pct := 40
	if not png_buf.is_empty() and player_img.load_png_from_buffer(png_buf) == OK:
		sim_pct = _compute_similarity_pct(_reference_image, player_img)

	_submissions[peer_id] = {
		"peer_id": peer_id,
		"name": p_name,
		"png_bytes": png_buf,
		"similarity_pct": sim_pct,
		"votes": 0,
		"round_points": sim_pct
	}

func _compute_similarity_pct(ref_img: Image, draw_img: Image) -> int:
	if draw_img == null or draw_img.is_empty():
		return 0

	var size := 64
	var d_copy := draw_img.duplicate() as Image
	d_copy.resize(size, size, Image.INTERPOLATE_BILINEAR)

	var draw_ink: int = 0
	for y in range(size):
		for x in range(size):
			var dc: Color = d_copy.get_pixel(x, y)
			if dc.get_luminance() < 0.78:
				draw_ink += 1

	if draw_ink == 0:
		return 0

	# Word-prompt mode (no reference image): reward having drawn something cleanly, let votes decide the winner
	if ref_img == null or ref_img.is_empty():
		return clampi(35 + int((float(draw_ink) / float(size * size)) * 120.0), 35, 65)

	var r_copy := ref_img.duplicate() as Image
	r_copy.resize(size, size, Image.INTERPOLATE_BILINEAR)

	var ref_ink: int = 0
	var overlap_ink: int = 0
	for y in range(size):
		for x in range(size):
			var rc: Color = r_copy.get_pixel(x, y)
			var dc: Color = d_copy.get_pixel(x, y)
			var r_dark: bool = rc.get_luminance() < 0.72
			var d_dark: bool = dc.get_luminance() < 0.78
			if r_dark:
				ref_ink += 1
			if r_dark and d_dark:
				overlap_ink += 1

	if ref_ink == 0:
		return 50

	var union_ink: int = maxi(1, ref_ink + draw_ink - overlap_ink)
	var jaccard: float = float(overlap_ink) / float(union_ink)
	return clampi(int(round(jaccard * 260.0)) + 20, 10, 98)

func _on_vote_cast(target_peer_id: int) -> void:
	var voter_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	if voter_id == 0:
		voter_id = 1
	if voter_id == target_peer_id:
		return
	if Network.is_active_host():
		_apply_vote(voter_id, target_peer_id)
	else:
		cast_vote_rpc.rpc_id(1, target_peer_id)

@rpc("any_peer", "reliable")
func cast_vote_rpc(target_peer_id: int) -> void:
	if not Network.is_active_host():
		return
	var voter_id := multiplayer.get_remote_sender_id()
	if voter_id == 0:
		voter_id = 1
	_apply_vote(voter_id, target_peer_id)

func _apply_vote(voter_id: int, target_peer_id: int) -> void:
	if voter_id == target_peer_id or not Network.players.has(voter_id) or not _submissions.has(target_peer_id):
		return
	_voters[voter_id] = target_peer_id

	for pid in _submissions:
		var s: Dictionary = _submissions[pid]
		s["votes"] = 0
		_submissions[pid] = s

	for v_id in _voters:
		var t_id: int = _voters[v_id]
		if _submissions.has(t_id):
			var s: Dictionary = _submissions[t_id]
			s["votes"] = int(s["votes"]) + 1
			_submissions[t_id] = s

	_broadcast_reveal_state()

func _broadcast_reveal_state() -> void:
	if not Network.is_active_host():
		return
	var list: Array = []
	for pid in _submissions:
		var s: Dictionary = _submissions[pid]
		var pts: int = int(s["similarity_pct"]) + int(s["votes"]) * 25
		s["round_points"] = pts
		_submissions[pid] = s
		list.append(s)

	list.sort_custom(func(a, b): return int(a["round_points"]) > int(b["round_points"]))
	sync_reveal.rpc(list)

@rpc("authority", "call_local", "reliable")
func sync_reveal(entries: Array) -> void:
	_round_active = false
	ui.set_drawing_enabled(false)
	var my_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	ui.show_reveal(entries, my_id)
	ui.set_status("Vote for the closest sketch! Match % + 25 pts per vote.")

func _commit_round_points_once() -> void:
	if not Network.is_active_host():
		return
	for pid in _submissions:
		var s: Dictionary = _submissions[pid]
		var target_pts: int = int(s.get("round_points", 0))
		var already_added: int = int(_committed_round_points.get(pid, 0))
		var delta_pts: int = target_pts - already_added
		if delta_pts == 0:
			continue
		_committed_round_points[pid] = target_pts

		Network.award_game_points(pid, "sketch", delta_pts)

func _on_next_round_requested() -> void:
	if not Network.is_active_host():
		return
	_commit_round_points_once()
	_submissions.clear()
	_voters.clear()
	_committed_round_points.clear()
	reset_round_ui.rpc()

func _on_finish_game_requested() -> void:
	if not Network.is_active_host():
		return
	_commit_round_points_once()
	show_game_over.rpc(Network.players)

@rpc("authority", "call_local", "reliable")
func show_game_over(updated_players: Dictionary) -> void:
	Network.players = updated_players
	ui.update_scoreboard(Network.players)
	ui.show_game_over(Network.players)

@rpc("authority", "call_local", "reliable")
func reset_round_ui() -> void:
	_round_active = false
	ui.hide_reveal()
	ui.clear_canvas()
	ui.set_drawing_enabled(false)
	ui.update_scoreboard(Network.players)
	if Network.is_active_host():
		ui.set_status("Points added! Type the next prompt and click Generate Sketch.")
	else:
		ui.set_status("Points added! Waiting for host's next prompt...")

func _on_back_to_lobby_pressed() -> void:
	if Network.is_active_host():
		return_to_lobby.rpc()
	else:
		Network.reset_network(true)
		get_tree().change_scene_to_file(LOBBY_SCENE_PATH)

@rpc("authority", "call_local", "reliable")
func return_to_lobby() -> void:
	Network.reset_network(true)
	get_tree().change_scene_to_file(LOBBY_SCENE_PATH)
