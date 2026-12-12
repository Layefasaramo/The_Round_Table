extends Control

const TRIVIA_SCENE_PATH := "res://Trivia.tscn"
const SKETCH_SCENE_PATH := "res://Sketch.tscn"

var ui: LobbyUI
var selected_game := "trivia"
var _is_hosting := false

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

	ui.host_requested.connect(_on_host_requested)
	ui.join_requested.connect(_on_join_requested)
	ui.copy_code_requested.connect(_on_copy_code_requested)
	ui.game_selected.connect(_on_game_selected)
	ui.start_game_requested.connect(_on_start_game_requested)

	if Network.has_signal("players_updated") and not Network.players_updated.is_connected(_refresh_players):
		Network.players_updated.connect(_refresh_players)
	if Network.has_signal("connection_succeeded") and not Network.connection_succeeded.is_connected(_on_connection_succeeded):
		Network.connection_succeeded.connect(_on_connection_succeeded)
	if Network.has_signal("connection_failed") and not Network.connection_failed.is_connected(_on_connection_failed):
		Network.connection_failed.connect(_on_connection_failed)

	ui.set_status("")
	ui.set_room_info(Network.get_local_ip(), "")
	_sync_ui_role_state()
	_refresh_players()
	ui.reset_lobby(Network.get_local_ip())
	_sync_ui_role_state()
	_refresh_players() 
	
func _sync_ui_role_state() -> void:
	var hosting := Network.is_active_host()
	var connected := hosting or Network.is_active_client()
	_is_hosting = hosting
	ui.set_connection_state(connected, hosting)
	if ui.host_btn != null:
		ui.host_btn.disabled = connected
	if ui.join_seat_btn != null:
		ui.join_seat_btn.disabled = connected

func _on_connection_succeeded() -> void:
	_sync_ui_role_state()
	ui.set_status("Connected!")
	_refresh_players()

func _on_connection_failed() -> void:
	_sync_ui_role_state()
	ui.set_status("Connection failed.")
	_refresh_players()

func _on_host_requested(player_name: String) -> void:
	var res := Network.host_game(player_name)
	_sync_ui_role_state()
	if res == "OK":
		var ip := Network.get_local_ip()
		ui.set_room_info(ip, "")
		ui.set_status("Hosting! Tell friends IP: " + ip)
		_refresh_players()
	else:
		ui.set_status(res)

func _on_join_requested(player_name: String, target_ip: String) -> void:
	var ip := target_ip if target_ip.strip_edges() != "" else "127.0.0.1"
	ui.set_room_info(ip, "")
	var res := Network.join_game(ip, player_name)
	_sync_ui_role_state()
	if res == "OK":
		ui.set_status("Connecting to %s..." % ip)
	else:
		ui.set_status(res)

func _on_copy_code_requested() -> void:
	DisplayServer.clipboard_set(ui.room_ip_label.text)
	ui.set_status("Copied " + ui.room_ip_label.text)

func _on_game_selected(game_id: String) -> void:
	selected_game = game_id
	if Network.is_active_host():
		sync_selected_game.rpc(game_id)

@rpc("authority", "call_local", "reliable")
func sync_selected_game(game_id: String) -> void:
	selected_game = game_id
	ui.set_selected_game(game_id)

func _refresh_players() -> void:
	ui.update_players(Network.players, 1)

func _on_start_game_requested(game_id: String) -> void:
	if not Network.is_active_host():
		ui.set_status("Only the host can start the game.")
		return
	if Network.players.size() < 2:
		ui.set_status("Wait for at least 2 players to join!")
		return

	selected_game = game_id
	if selected_game == "sketch" and ResourceLoader.exists(SKETCH_SCENE_PATH):
		Network.start_minigame(SKETCH_SCENE_PATH)
	else:
		Network.start_minigame(TRIVIA_SCENE_PATH)
