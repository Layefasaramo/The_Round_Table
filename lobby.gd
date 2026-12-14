extends Control

const BrowserInputScript = preload("res://BrowserInput.gd")

const TRIVIA_SCENE_PATH := "res://Trivia.tscn"
const SKETCH_SCENE_PATH := "res://Sketch.tscn"
const WORD_SCRAMBLE_SCENE_PATH := "res://WordScramble.tscn"

var ui: LobbyUI
var selected_game := "trivia"
var _is_hosting := false
var score_modal: HighScoreModal
var scores_btn: Button
var health_request: HTTPRequest

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cmdline_args := OS.get_cmdline_user_args()
	if "--server" in cmdline_args or DisplayServer.get_name() == "headless":
		Network.start_dedicated_server()
		return
	SoundFx.play_bgm()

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
	if Network.has_signal("room_state_updated") and not Network.room_state_updated.is_connected(_sync_ui_role_state):
		Network.room_state_updated.connect(_sync_ui_role_state)
	if Network.has_signal("connection_status_changed") and not Network.connection_status_changed.is_connected(_on_status_changed):
		Network.connection_status_changed.connect(_on_status_changed)
	if Network.has_signal("connection_succeeded") and not Network.connection_succeeded.is_connected(_on_connection_succeeded):
		Network.connection_succeeded.connect(_on_connection_succeeded)
	if Network.has_signal("connection_failed") and not Network.connection_failed.is_connected(_on_connection_failed):
		Network.connection_failed.connect(_on_connection_failed)

	ui.set_status("")
	ui.set_room_info("", "")
	_sync_ui_role_state()
	_refresh_players()

func _probe_server_health() -> void:
	if not OS.has_feature("web"):
		return
	if health_request != null:
		health_request.queue_free()
	health_request = HTTPRequest.new()
	health_request.name = "ServerHealthRequest"
	add_child(health_request)
	health_request.request_completed.connect(func(_result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray):
		if response_code >= 200 and response_code < 500 and Network.is_active_client():
			ui.set_status("Server is awake. Connecting to the table...")
	)
	health_request.request("https://the-round-table-obr1.onrender.com/healthz")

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
		score_modal.refresh_scores(Network.get_lobby_scores(), Network.is_room_leader())
		score_modal.visible = true

func _on_reset_scores_requested() -> void:
	if Network.is_room_leader():
		if Network.has_method("reset_all_scores"):
			Network.request_reset_scores_rpc.rpc_id(1)
	if score_modal != null:
		score_modal.refresh_scores(Network.get_lobby_scores(), Network.is_room_leader())

func _sync_ui_role_state() -> void:
	var is_leader := Network.is_room_leader()
	var connected := Network.is_active_client()
	_is_hosting = is_leader
	ui.set_connection_state(connected, is_leader)
	ui.set_room_leader(is_leader)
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
	SoundFx.play_bgm()
	var res_var: Variant = Network.host_game(player_name)
	_sync_ui_role_state()
	var is_ok: bool = (typeof(res_var) == TYPE_STRING and str(res_var) == "OK") or (typeof(res_var) == TYPE_INT and int(res_var) == OK)
	if is_ok:
		var ip: String = _get_local_ip_address()
		ui.set_room_info(ip, "")
		ui.set_status("WebSocket hosting! Tell friends IP: " + ip)
		_refresh_players()
	else:
		ui.set_status(_network_error_message(int(res_var)))

func _on_join_requested(player_name: String, target_ip: String) -> void:
	SoundFx.play_bgm()
	Network.local_player_name = player_name
	var server_url := target_ip.strip_edges()
	if server_url.is_empty():
		server_url = Network.DEFAULT_SERVER_URL
	_probe_server_health()
	ui.set_status("Waking up server... Connecting to the table...")
	ui.set_room_info(server_url, "")
	var res_var: Variant = Network.join_server(server_url)
	_sync_ui_role_state()
	var is_ok: bool = (typeof(res_var) == TYPE_STRING and str(res_var) == "OK") or (typeof(res_var) == TYPE_INT and int(res_var) == OK)
	if is_ok:
		ui.set_status("Connecting to %s..." % server_url)
	else:
		ui.set_status(_network_error_message(int(res_var)))

func _network_error_message(error_code: int) -> String:
	match error_code:
		ERR_UNAVAILABLE:
			return "Web hosting is unavailable in a browser. Use a desktop host and a public wss:// server for itch.io."
		ERR_CANT_CREATE:
			return "Could not create the WebSocket connection. Check the server and port."
		ERR_CANT_CONNECT:
			return "Could not connect to the WebSocket server. Check the wss:// URL."
		_:
			return "Network error (%d). Check the WebSocket server settings." % error_code

func _on_copy_code_requested() -> void:
	if ui.room_ip_label != null:
		DisplayServer.clipboard_set(ui.room_ip_label.text)
		BrowserInputScript.copy_to_web(ui.room_ip_label.text)
		ui.set_status("Copied " + ui.room_ip_label.text)

func _on_game_selected(game_id: String) -> void:
	SoundFx.play_bgm()
	if not Network.is_room_leader():
		return
	selected_game = game_id

@rpc("authority", "call_local", "reliable")
func sync_selected_game(game_id: String) -> void:
	selected_game = game_id
	ui.set_selected_game(game_id)

func _refresh_players() -> void:
	if ui == null:
		return
	ui.update_players(Network.players, Network.room_leader_id)
	if score_modal != null and score_modal.visible:
		score_modal.refresh_scores(Network.get_lobby_scores(), Network.is_room_leader())

func _on_start_game_requested(game_id: String) -> void:
	SoundFx.play_bgm()
	if not Network.is_room_leader():
		ui.set_status("Only the room leader can start the game.")
		return
	if Network.players.size() < 2:
		ui.set_status("Wait for at least 2 players to join!")
		return
	Network.request_start_game.rpc_id(1, game_id)

func _get_local_ip_address() -> String:
	for addr in IP.get_local_addresses():
		if addr.contains(".") and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			return addr
	return "127.0.0.1"
