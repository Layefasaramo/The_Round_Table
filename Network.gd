extends Node

signal players_updated()
signal connection_status_changed(status_text: String)

const DEFAULT_PORT := 8910
const MAX_CLIENTS := 7

var peer: ENetMultiplayerPeer = null
var players := {} # peer_id (int) -> { "name": String, "score": int, "trivia_score": int, "sketch_score": int, "word_score": int }
var session_scores: Dictionary = {}
var selected_game_scene := "res://Trivia.tscn"
var local_player_name := "Player"

func _ready() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)

func is_active_host() -> bool:
	return peer != null and multiplayer.multiplayer_peer == peer and multiplayer.is_server()

func is_active_client() -> bool:
	return peer != null and multiplayer.multiplayer_peer == peer and not multiplayer.is_server()

func get_lobby_scores() -> Dictionary:
	if not players.is_empty():
		return players
	return session_scores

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
	var out: Dictionary = entry.duplicate(true)
	var clean_name := str(out.get("name", fallback_name)).strip_edges()
	if clean_name.is_empty():
		clean_name = fallback_name
	out["name"] = clean_name.left(24)
	out["trivia_score"] = int(out.get("trivia_score", 0))
	out["sketch_score"] = int(out.get("sketch_score", 0))
	out["word_score"] = int(out.get("word_score", 0))
	var summed := int(out["trivia_score"]) + int(out["sketch_score"]) + int(out["word_score"])
	out["score"] = maxi(int(out.get("score", 0)), summed)
	return out

func host_game(player_name: String, port: int = DEFAULT_PORT) -> int:
	reset_network(true)
	local_player_name = player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Host"

	var net := ENetMultiplayerPeer.new()
	var err := net.create_server(port, MAX_CLIENTS)
	if err != OK:
		connection_status_changed.emit("Failed to host on port %d (err %d)" % [port, err])
		return err

	peer = net
	multiplayer.multiplayer_peer = peer
	var saved_host := _saved_player_entry(local_player_name)
	if saved_host.is_empty():
		saved_host = { "name": local_player_name }
	players[1] = normalize_player_entry(saved_host, local_player_name)
	connection_status_changed.emit("Hosting on port %d" % port)
	players_updated.emit()
	return OK

func join_game(address: String, player_name: String, port: int = DEFAULT_PORT) -> int:
	reset_network(true)
	var clean_addr := address.strip_edges()
	if clean_addr.is_empty():
		clean_addr = "127.0.0.1"
	local_player_name = player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Guest"

	var net := ENetMultiplayerPeer.new()
	var err := net.create_client(clean_addr, port)
	if err != OK:
		connection_status_changed.emit("Could not start client to %s:%d" % [clean_addr, port])
		return err

	peer = net
	multiplayer.multiplayer_peer = peer
	connection_status_changed.emit("Connecting to %s:%d..." % [clean_addr, port])
	return OK

func start_minigame(scene_path: String) -> void:
	if not is_active_host():
		return
	selected_game_scene = scene_path
	_rpc_load_minigame.rpc(scene_path)

@rpc("authority", "call_local", "reliable")
func _rpc_load_minigame(scene_path: String) -> void:
	if ResourceLoader.exists(scene_path):
		get_tree().change_scene_to_file(scene_path)

func _on_connected_to_server() -> void:
	var my_id := multiplayer.get_unique_id()
	connection_status_changed.emit("Connected (ID %d)" % my_id)
	register_player_rpc.rpc_id(1, local_player_name)

func _on_connection_failed() -> void:
	connection_status_changed.emit("Connection failed.")
	reset_network()

func _on_peer_connected(id: int) -> void:
	if not is_active_host():
		return
	if not players.has(id):
		players[id] = normalize_player_entry({ "name": "Player %d" % id }, "Player %d" % id)
	sync_players.rpc(players)
	players_updated.emit()

func _on_peer_disconnected(id: int) -> void:
	if not is_active_host():
		return
	players.erase(id)
	players.erase(str(id))
	sync_players.rpc(players)
	players_updated.emit()

@rpc("any_peer", "reliable")
func register_player_rpc(p_name: String) -> void:
	if not is_active_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	var clean_name := p_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Player %d" % sender_id

	var existing: Dictionary = players.get(sender_id, players.get(str(sender_id), {}))
	if existing.is_empty() or str(existing.get("name", "")).begins_with("Player "):
		var saved_guest := _saved_player_entry(clean_name)
		if not saved_guest.is_empty():
			existing = saved_guest
	existing["name"] = clean_name
	players[sender_id] = normalize_player_entry(existing, clean_name)
	sync_players.rpc(players)
	players_updated.emit()

@rpc("authority", "call_local", "reliable")
func sync_players(updated_players: Dictionary) -> void:
	var normalized := {}
	for k in updated_players:
		var val: Variant = updated_players[k]
		if typeof(val) == TYPE_DICTIONARY:
			var key_out: Variant = int(k) if str(k).is_valid_int() else k
			normalized[key_out] = normalize_player_entry(val)
	players = normalized
	players_updated.emit()

func award_game_points(peer_id: Variant, category: String, delta_pts: int) -> void:
	if delta_pts == 0:
		return
	var key: Variant = null
	if players.has(peer_id):
		key = peer_id
	elif str(peer_id).is_valid_int() and players.has(int(peer_id)):
		key = int(peer_id)
	elif players.has(str(peer_id)):
		key = str(peer_id)
	if key == null:
		return

	var p: Dictionary = normalize_player_entry(players[key])
	var cat_key := "%s_score" % category.strip_edges().to_lower()
	if cat_key in ["trivia_score", "sketch_score", "word_score"]:
		p[cat_key] = maxi(0, int(p.get(cat_key, 0)) + delta_pts)
	p["score"] = int(p.get("trivia_score", 0)) + int(p.get("sketch_score", 0)) + int(p.get("word_score", 0))
	players[key] = p

	sync_players.rpc(players)
	players_updated.emit()

@rpc("any_peer", "reliable")
func request_reset_scores_rpc() -> void:
	if not is_active_host():
		return
	reset_all_scores()

func reset_all_scores() -> void:
	for pid in players:
		var p: Dictionary = normalize_player_entry(players[pid])
		p["trivia_score"] = 0
		p["sketch_score"] = 0
		p["word_score"] = 0
		p["score"] = 0
		players[pid] = p
	session_scores = players.duplicate(true)

	if is_active_host():
		sync_players.rpc(players)
	else:
		players_updated.emit()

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
	players.clear()
	players_updated.emit()
