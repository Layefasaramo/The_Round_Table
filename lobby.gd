extends Control

const TRIVIA_SCENE_PATH := "res://Trivia.tscn"
const SKETCH_SCENE_PATH := "res://Sketch.tscn"
const WORD_SCRAMBLE_SCENE_PATH := "res://WordScramble.tscn"

var ui: LobbyUI
var selected_game := "trivia"
var _is_hosting := false
var score_modal: HighScoreModal
var scores_btn: Button

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var old_vbox := get_node_or_null("VBoxContainer") as Control
	if old_vbox != null:
		old_vbox.visible = false

	ui = LobbyUI.new()
	ui.name = "LobbyUI"
	add_child(ui)

	_setup_high_score_ui()

	ui.host_requested.connect(_on_host_requested)
	ui.join_requested.connect(_on_join_requested)
	ui.copy_code_requested.connect(_on_copy_code_requested)
	ui.game_selected.connect(_on_game_selected)
	ui.start_game_requested.connect(_on_start_game_requested)

	if Network.has_signal("players_updated") and not Network.players_updated.is_connected(_refresh_players):
		Network.players_updated.connect(_refresh_players)
	if Network.has_signal("connection_status_changed") and not Network.connection_status_changed.is_connected(_on_status_changed):
		Network.connection_status_changed.connect(_on_status_changed)
	if Network.has_signal("connection_succeeded") and not Network.connection_succeeded.is_connected(_on_connection_succeeded):
		Network.connection_succeeded.connect(_on_connection_succeeded)
	if Network.has_signal("connection_failed") and not Network.connection_failed.is_connected(_on_connection_failed):
		Network.connection_failed.connect(_on_connection_failed)

	var local_ip: String = _get_local_ip_address()
	ui.set_status("")
	ui.set_room_info(local_ip, "")
	if ui.ip_input != null:
		ui.ip_input.text = local_ip
	_sync_ui_role_state()
	_refresh_players()

func _setup_high_score_ui() -> void:
	scores_btn = Button.new()
	scores_btn.name = "HighScoresButton"
	scores_btn.text = "High Scores & Winners"
	scores_btn.add_theme_font_size_override("font_size", 13)
	scores_btn.add_theme_color_override("font_color", Color("#23160D"))

	var btn_box := StyleBoxFlat.new()
	btn_box.bg_color = Color("#D99B26")
	btn_box.border_color = Color("#3D2310")
	btn_box.set_border_width_all(1)
	btn_box.set_corner_radius_all(8)
	btn_box.content_margin_left = 12
	btn_box.content_margin_right = 12
	btn_box.content_margin_top = 6
	btn_box.content_margin_bottom = 6
	scores_btn.add_theme_stylebox_override("normal", btn_box)

	scores_btn.anchor_left = 0.76
	scores_btn.anchor_top = 0.02
	scores_btn.anchor_right = 0.98
	scores_btn.anchor_bottom = 0.075
	scores_btn.pressed.connect(_on_toggle_high_scores)
	ui.add_child(scores_btn)

	score_modal = HighScoreModal.new()
	score_modal.name = "HighScoreModal"
	score_modal.anchor_left = 0.14
	score_modal.anchor_top = 0.14
	score_modal.anchor_right = 0.86
	score_modal.anchor_bottom = 0.86
	score_modal.reset_scores_requested.connect(_on_reset_scores_requested)
	ui.add_child(score_modal)

func _on_toggle_high_scores() -> void:
	if score_modal == null:
		return
	if score_modal.visible:
		score_modal.visible = false
	else:
		score_modal.refresh_scores(Network.get_lobby_scores(), bool(Network.is_active_host()))
		score_modal.visible = true

func _on_reset_scores_requested() -> void:
	if bool(Network.is_active_host()):
		if Network.has_method("reset_all_scores"):
			Network.reset_all_scores()
		elif Network.has_method("request_reset_scores_rpc"):
			Network.request_reset_scores_rpc.rpc_id(1)
	if score_modal != null:
		score_modal.refresh_scores(Network.get_lobby_scores(), bool(Network.is_active_host()))

func _sync_ui_role_state() -> void:
	var hosting: bool = Network.is_active_host()
	var connected: bool = hosting or Network.is_active_client()
	_is_hosting = hosting
	ui.set_connection_state(connected, hosting)
	if ui.host_btn != null:
		ui.host_btn.disabled = connected
	if ui.join_seat_btn != null:
		ui.join_seat_btn.disabled = connected

func _on_status_changed(msg: String) -> void:
	_sync_ui_role_state()
	ui.set_status(msg)
	_refresh_players()

func _on_connection_succeeded() -> void:
	_sync_ui_role_state()
	ui.set_status("Connected!")
	_refresh_players()

func _on_connection_failed() -> void:
	_sync_ui_role_state()
	ui.set_status("Connection failed.")
	_refresh_players()

func _on_host_requested(player_name: String) -> void:
	var res_var: Variant = Network.host_game(player_name)
	_sync_ui_role_state()
	var is_ok: bool = (typeof(res_var) == TYPE_STRING and str(res_var) == "OK") or (typeof(res_var) == TYPE_INT and int(res_var) == OK)
	if is_ok:
		var ip: String = _get_local_ip_address()
		ui.set_room_info(ip, "")
		ui.set_status("Hosting! Tell friends IP: " + ip)
		_refresh_players()
	else:
		ui.set_status(str(res_var))

func _on_join_requested(player_name: String, target_ip: String) -> void:
	var clean_target: String = target_ip.strip_edges()
	var ip: String = clean_target if not clean_target.is_empty() else "127.0.0.1"
	ui.set_room_info(ip, "")
	var res_var: Variant = Network.join_game(ip, player_name)
	_sync_ui_role_state()
	var is_ok: bool = (typeof(res_var) == TYPE_STRING and str(res_var) == "OK") or (typeof(res_var) == TYPE_INT and int(res_var) == OK)
	if is_ok:
		ui.set_status("Connecting to %s..." % ip)
	else:
		ui.set_status(str(res_var))

func _on_copy_code_requested() -> void:
	if ui.room_ip_label != null:
		DisplayServer.clipboard_set(ui.room_ip_label.text)
		ui.set_status("Copied " + ui.room_ip_label.text)

func _on_game_selected(game_id: String) -> void:
	selected_game = game_id
	if bool(Network.is_active_host()):
		sync_selected_game.rpc(game_id)

@rpc("authority", "call_local", "reliable")
func sync_selected_game(game_id: String) -> void:
	selected_game = game_id
	ui.set_selected_game(game_id)

func _refresh_players() -> void:
	ui.update_players(Network.players, 1)
	if score_modal != null and score_modal.visible:
		score_modal.refresh_scores(Network.get_lobby_scores(), bool(Network.is_active_host()))

func _on_start_game_requested(game_id: String) -> void:
	if not bool(Network.is_active_host()):
		ui.set_status("Only the host can start the game.")
		return
	if Network.players.size() < 2:
		ui.set_status("Wait for at least 2 players to join!")
		return

	selected_game = game_id
	if selected_game == "sketch" and ResourceLoader.exists(SKETCH_SCENE_PATH):
		if Network.has_method("start_minigame"):
			Network.start_minigame(SKETCH_SCENE_PATH)
		else:
			launch_game_rpc.rpc(SKETCH_SCENE_PATH)
	elif (selected_game == "word" or selected_game == "word_scramble") and ResourceLoader.exists(WORD_SCRAMBLE_SCENE_PATH):
		if Network.has_method("start_minigame"):
			Network.start_minigame(WORD_SCRAMBLE_SCENE_PATH)
		else:
			launch_game_rpc.rpc(WORD_SCRAMBLE_SCENE_PATH)
	else:
		if Network.has_method("start_minigame"):
			Network.start_minigame(TRIVIA_SCENE_PATH)
		else:
			launch_game_rpc.rpc(TRIVIA_SCENE_PATH)

@rpc("authority", "call_local", "reliable")
func launch_game_rpc(scene_path: String) -> void:
	if ResourceLoader.exists(scene_path):
		get_tree().change_scene_to_file(scene_path)

func _get_local_ip_address() -> String:
	for addr in IP.get_local_addresses():
		if addr.contains(".") and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			return addr
	return "127.0.0.1"
