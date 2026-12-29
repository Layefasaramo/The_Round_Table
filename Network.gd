extends Node

signal players_updated()
signal room_state_updated()
signal connection_status_changed(status_text: String)
signal server_disconnected()
signal sketch_round_synced(word: String, duration: float)
signal sketch_image_synced(word: String, image_bytes: PackedByteArray)

const DEFAULT_PORT := 8080
const MAX_PLAYERS := 8
const LOBBY_SCENE_PATH := "res://lobby.tscn"
const TRIVIA_SCENE_PATH := "res://Trivia.tscn"
const SKETCH_SCENE_PATH := "res://Sketch.tscn"
const WORD_SCRAMBLE_SCENE_PATH := "res://WordScramble.tscn"
const DEFAULT_SERVER_URL := "wss://the-round-table-obr1.onrender.com"

var peer: MultiplayerPeer = null
var is_dedicated_server := false
var room_leader_id: int = 0
var players: Dictionary = {}
var session_scores: Dictionary = {}
var selected_game_scene := TRIVIA_SCENE_PATH
var local_player_name := "Player"

@rpc("any_peer", "call_local", "reliable")
func sync_sketch_round(word: String, duration: float) -> void:
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != room_leader_id:
		return
	var peer_id: int = sender_id if sender_id != 0 else multiplayer.get_unique_id()
	print("Network: received sketch round peer_id=%d word='%s' duration=%.1f" % [peer_id, word, duration])
	sketch_round_synced.emit(word, duration)

@rpc("any_peer", "call_local", "reliable")
func sync_sketch_prompt_image(word: String, image_bytes: PackedByteArray) -> void:
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != room_leader_id:
		return
	var peer_id: int = sender_id if sender_id != 0 else multiplayer.get_unique_id()
	print("Network: received sketch image peer_id=%d word='%s' image_bytes=%d" % [peer_id, word, image_bytes.size()])
	sketch_image_synced.emit(word, image_bytes)

func _ready() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_active_host() -> bool:
	return is_dedicated_server and peer != null and multiplayer.multiplayer_peer == peer and multiplayer.is_server()

func is_active_client() -> bool:
	return not is_dedicated_server and peer != null and multiplayer.multiplayer_peer == peer and not multiplayer.is_server()

func is_room_leader() -> bool:
	return is_active_client() and multiplayer.get_unique_id() == room_leader_id

func get_lobby_scores() -> Dictionary:
	return players if not players.is_empty() else session_scores

func start_dedicated_server() -> int:
	if is_active_host():
		return OK
	reset_network(false)
	# PORT is the public HTTP/WebSocket proxy in deployment. The game server
	# listens behind it on GAME_PORT so Render can probe the public HTTP port.
	var port_text := OS.get_environment("GAME_PORT").strip_edges()
	var port := int(port_text) if port_text.is_valid_int() else DEFAULT_PORT
	port = clampi(port, 1, 65535)

	var server_peer := WebSocketMultiplayerPeer.new()
	var err := server_peer.create_server(port, "0.0.0.0")
	if err != OK:
		connection_status_changed.emit("Dedicated server failed to listen on port %d (error %d)." % [port, err])
		return err

	peer = server_peer
	is_dedicated_server = true
	room_leader_id = 0
	multiplayer.multiplayer_peer = peer
	print("SERVER_READY listening on 0.0.0.0:%d" % port)
	connection_status_changed.emit("Dedicated server ready on port %d." % port)
	return OK

func join_server(server_url: String) -> int:
	reset_network(true)
	var url := server_url.strip_edges()
	if url.is_empty():
		connection_status_changed.emit("Enter the public WebSocket server URL.")
		return ERR_INVALID_PARAMETER
	var url_lower := url.to_lower()
	if not url_lower.begins_with("ws://") and not url_lower.begins_with("wss://"):
		url = "wss://" + url

	local_player_name = local_player_name.strip_edges()
	if local_player_name.is_empty():
		local_player_name = "Player"
	var client_peer := WebSocketMultiplayerPeer.new()
	var err := client_peer.create_client(url)
	if err != OK:
		connection_status_changed.emit("Could not start connection to %s (error %d)." % [url, err])
		return err

	peer = client_peer
	is_dedicated_server = false
	multiplayer.multiplayer_peer = peer
	connection_status_changed.emit("Connecting to %s..." % url)
	return OK

func host_game(_player_name: String, _port: int = DEFAULT_PORT) -> int:
	connection_status_changed.emit("Use the deployed dedicated server to host this web game.")
	return ERR_UNAVAILABLE

func join_game(address: String, player_name: String, _port: int = DEFAULT_PORT) -> int:
	local_player_name = player_name
	return join_server(address)

func _saved_player_entry(player_name: String) -> Dictionary:
	var clean_name := player_name.strip_edges().to_lower()
	for entry_var in session_scores.values():
		if typeof(entry_var) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_var
		if str(entry.get("name", "")).strip_edges().to_lower() == clean_name:
			return entry.duplicate(true)
	return {}

func normalize_player_entry(entry: Dictionary, fallback_name: String = "Player") -> Dictionary:
	var out := entry.duplicate(true)
	var clean_name: String = str(out.get("name", fallback_name)).strip_edges()
	if clean_name.is_empty():
		clean_name = fallback_name
	out["name"] = clean_name.left(24)
	out["trivia_score"] = int(out.get("trivia_score", 0))
	out["sketch_score"] = int(out.get("sketch_score", 0))
	out["word_score"] = int(out.get("word_score", 0))
	var summed := int(out["trivia_score"]) + int(out["sketch_score"]) + int(out["word_score"])
	out["score"] = maxi(int(out.get("score", 0)), summed)
	return out

func start_minigame(scene_path: String) -> void:
	if not is_active_host() or scene_path not in [TRIVIA_SCENE_PATH, SKETCH_SCENE_PATH, WORD_SCRAMBLE_SCENE_PATH]:
		return
	selected_game_scene = scene_path
	_rpc_load_minigame.rpc(scene_path)

@rpc("any_peer", "reliable")
func request_start_game(game_id: String) -> void:
	if not is_active_host() or multiplayer.get_remote_sender_id() != room_leader_id:
		return
	var scene_path := TRIVIA_SCENE_PATH
	if game_id == "sketch":
		scene_path = SKETCH_SCENE_PATH
	elif game_id == "word" or game_id == "word_scramble":
		scene_path = WORD_SCRAMBLE_SCENE_PATH
	if players.size() < 2:
		return
	start_minigame(scene_path)

@rpc("any_peer", "reliable")
func request_return_to_lobby() -> void:
	if not is_active_host() or multiplayer.get_remote_sender_id() != room_leader_id:
		return
	_rpc_load_minigame.rpc(LOBBY_SCENE_PATH)

@rpc("any_peer", "reliable")
func request_reset_scores_rpc() -> void:
	if is_active_host() and multiplayer.get_remote_sender_id() == room_leader_id:
		reset_all_scores()

@rpc("authority", "call_local", "reliable")
func _rpc_load_minigame(scene_path: String) -> void:
	if not ResourceLoader.exists(scene_path):
		return
	var current := get_tree().current_scene.scene_file_path if get_tree().current_scene != null else ""
	if current != scene_path:
		get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	if is_active_client() and get_tree().current_scene != null and get_tree().current_scene.has_method("client_scene_ready"):
		get_tree().current_scene.client_scene_ready.rpc_id(1)

@rpc("any_peer", "reliable")
func _request_minigame_ready(scene_path: String) -> void:
	if not is_active_host() or scene_path != selected_game_scene:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id > 1 and get_tree().current_scene != null and get_tree().current_scene.has_method("client_scene_ready"):
		get_tree().current_scene.client_scene_ready.rpc_id(sender_id)

func _on_connected_to_server() -> void:
	connection_status_changed.emit("Connected to the game server.")
	register_player_rpc.rpc_id(1, local_player_name)

func _on_connection_failed() -> void:
	connection_status_changed.emit("Connection failed. Check the wss:// URL and server status.")
	reset_network(true)

func _on_server_disconnected() -> void:
	connection_status_changed.emit("Disconnected from the game server.")
	reset_network(true)
	server_disconnected.emit()

func _on_peer_connected(id: int) -> void:
	if not is_active_host():
		return
	if players.size() >= MAX_PLAYERS:
		peer.disconnect_peer(id, true)
		return
	_sync_room_state()

func _on_peer_disconnected(id: int) -> void:
	if not is_active_host():
		return
	players.erase(id)
	players.erase(str(id))
	_assign_room_leader()
	_sync_room_state()

@rpc("any_peer", "reliable")
func register_player_rpc(p_name: String) -> void:
	if not is_active_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id <= 1:
		return
	if not players.has(sender_id) and players.size() >= MAX_PLAYERS:
		peer.disconnect_peer(sender_id, true)
		return

	var clean_name := p_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Player %d" % sender_id
	var existing: Dictionary = players.get(sender_id, {})
	if existing.is_empty():
		var saved_guest := _saved_player_entry(clean_name)
		if not saved_guest.is_empty():
			existing = saved_guest
	existing["name"] = clean_name
	players[sender_id] = normalize_player_entry(existing, clean_name)
	_assign_room_leader()
	_sync_room_state()

func _assign_room_leader() -> void:
	if room_leader_id != 0 and players.has(room_leader_id):
		return
	room_leader_id = 0
	for key in players.keys():
		var candidate := int(key)
		if room_leader_id == 0 or candidate < room_leader_id:
			room_leader_id = candidate

func _sync_room_state() -> void:
	if not is_active_host():
		return
	sync_room_state.rpc(players, room_leader_id)
	players_updated.emit()
	room_state_updated.emit()

@rpc("authority", "call_local", "reliable")
func sync_room_state(updated_players: Dictionary, updated_leader_id: int) -> void:
	var normalized: Dictionary = {}
	for key in updated_players:
		if typeof(updated_players[key]) == TYPE_DICTIONARY:
			normalized[int(key)] = normalize_player_entry(updated_players[key])
	players = normalized
	room_leader_id = updated_leader_id
	players_updated.emit()
	room_state_updated.emit()

func award_game_points(peer_id: Variant, category: String, delta_pts: int) -> void:
	if not is_active_host() or delta_pts == 0:
		return
	var key: Variant = peer_id
	if not players.has(key) and str(peer_id).is_valid_int() and players.has(int(peer_id)):
		key = int(peer_id)
	if not players.has(key):
		return
	var entry := normalize_player_entry(players[key])
	var category_key := "%s_score" % category.strip_edges().to_lower()
	if category_key in ["trivia_score", "sketch_score", "word_score"]:
		entry[category_key] = maxi(0, int(entry.get(category_key, 0)) + delta_pts)
	entry["score"] = int(entry.get("trivia_score", 0)) + int(entry.get("sketch_score", 0)) + int(entry.get("word_score", 0))
	players[key] = entry
	_sync_room_state()

func reset_all_scores() -> void:
	if not is_active_host():
		return
	for key in players:
		var entry := normalize_player_entry(players[key])
		entry["trivia_score"] = 0
		entry["sketch_score"] = 0
		entry["word_score"] = 0
		entry["score"] = 0
		players[key] = entry
	session_scores = players.duplicate(true)
	_sync_room_state()

func reset_network(preserve_scores: bool = false) -> void:
	if preserve_scores and not players.is_empty():
		session_scores = players.duplicate(true)
	elif not preserve_scores:
		session_scores.clear()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	if peer != null:
		peer.close()
	peer = null
	is_dedicated_server = false
	room_leader_id = 0
	players.clear()
	players_updated.emit()
	room_state_updated.emit()
