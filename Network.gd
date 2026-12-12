extends Node

const PORT := 8910
const MAX_PLAYERS := 12

signal players_updated
signal connection_succeeded
signal connection_failed

# Dictionary mapping peer_id (int) -> { "name": String, "score": int }
var players := {}
var my_name := "Player"

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)

func _has_enet_peer() -> bool:
	return multiplayer.has_multiplayer_peer() and (multiplayer.multiplayer_peer is ENetMultiplayerPeer)

func is_active_host() -> bool:
	if not _has_enet_peer():
		return false
	return multiplayer.is_server() \
		and multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED

func is_active_client() -> bool:
	if not _has_enet_peer():
		return false
	return (not multiplayer.is_server()) \
		and multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED

func reset_network() -> void:
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	players.clear()
	players_updated.emit()

func host_game(player_name: String) -> String:
	if is_active_host():
		return "You are already hosting this table."
	if is_active_client():
		return "Already connected to a room. Use Join Seat instead."

	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

	my_name = player_name if player_name.strip_edges() != "" else "Host"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS)
	if err != OK:
		return "Failed to host (error %d)" % err

	multiplayer.multiplayer_peer = peer
	players.clear()
	players[1] = { "name": my_name, "score": 0 }
	players_updated.emit()
	return "OK"

func join_game(ip_address: String, player_name: String) -> String:
	if is_active_host():
		return "You are already hosting this table."
	if is_active_client():
		return "You are already connected to this table."

	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	players.clear()

	my_name = player_name if player_name.strip_edges() != "" else "Guest"
	var clean_ip := ip_address.strip_edges()
	if clean_ip.is_empty():
		clean_ip = "127.0.0.1"

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_ip, PORT)
	if err != OK:
		return "Invalid IP or connection error (%d)" % err

	multiplayer.multiplayer_peer = peer
	players_updated.emit()
	return "OK"

func get_local_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return "127.0.0.1"

func start_minigame(scene_path: String) -> void:
	if is_active_host():
		load_scene.rpc(scene_path)

@rpc("authority", "call_local", "reliable")
func load_scene(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)

func _on_peer_connected(id: int) -> void:
	if is_active_host():
		sync_players.rpc_id(id, players)
	elif is_active_client():
		register_player.rpc_id(1, my_name)

func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	if is_active_host():
		sync_players.rpc(players)
	players_updated.emit()

func _on_connected_to_server() -> void:
	var uid := multiplayer.get_unique_id()
	players[uid] = { "name": my_name, "score": 0 }
	register_player.rpc_id(1, my_name)
	connection_succeeded.emit()
	players_updated.emit()

func _on_connection_failed() -> void:
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	players.clear()
	players_updated.emit()
	connection_failed.emit()

@rpc("any_peer", "reliable")
func register_player(player_name: String) -> void:
	if not is_active_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	var clean := player_name.strip_edges()
	players[sender_id] = {
		"name": clean if not clean.is_empty() else ("Player %d" % sender_id),
		"score": 0
	}
	sync_players.rpc(players)
	players_updated.emit()

@rpc("authority", "call_local", "reliable")
func sync_players(updated_players: Dictionary) -> void:
	players = updated_players.duplicate(true)
	players_updated.emit()
