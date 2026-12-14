extends Control

const TARGET_QUESTION_COUNT := 10
const LOBBY_SCENE_PATH := "res://lobby.tscn"

var ui: TriviaUI
var api: TriviaQuestionAPI

var questions: Array = []
var current_index := 0
var current_topic := "Pop Culture"
var answered_this_round := {}
var has_answered_this_round := false
var questions_ready := false
var next_enabled_this_round := false

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SoundFx.play_bgm()

	var old_vbox := get_node_or_null("VBoxContainer") as Control
	if old_vbox != null:
		old_vbox.visible = false

	ui = TriviaUI.new()
	ui.name = "TriviaUI"
	add_child(ui)

	api = TriviaQuestionAPI.new()
	api.name = "TriviaQuestionAPI"
	add_child(api)
	api.questions_loaded.connect(_on_questions_loaded)
	if Network.has_signal("players_updated") and not Network.players_updated.is_connected(_on_players_updated):
		Network.players_updated.connect(_on_players_updated)
	if Network.has_signal("room_state_updated") and not Network.room_state_updated.is_connected(_refresh_room_role):
		Network.room_state_updated.connect(_refresh_room_role)

	ui.start_round_pressed.connect(_on_start_round_pressed)
	ui.answer_selected.connect(_on_answer_selected)
	ui.next_pressed.connect(_on_next_pressed)
	ui.back_to_lobby_pressed.connect(_on_back_to_lobby_pressed)

	ui.set_player_count(max(1, Network.players.size()))
	ui.update_scoreboard(Network.players)

	if Network.is_active_host():
		return
	if Network.is_room_leader():
		ui.show_topic_picker()
	else:
		ui.set_status("⏳ Waiting for host to pick a topic...")
		request_current_question.rpc_id(1)

@rpc("any_peer", "reliable")
func client_scene_ready() -> void:
	if Network.is_active_host() and multiplayer.get_remote_sender_id() > 1:
		request_current_question.rpc_id(multiplayer.get_remote_sender_id())

func _refresh_room_role() -> void:
	if ui == null:
		return
	ui.set_next_enabled(next_enabled_this_round, Network.is_room_leader())
	if Network.is_room_leader() and not questions_ready:
		ui.show_topic_picker()

func _on_start_round_pressed(topic: String) -> void:
	if Network.is_active_host():
		_begin_start_round(topic)
	elif Network.is_room_leader():
		request_start_round.rpc_id(1, topic)
	else:
		return

func _begin_start_round(topic: String) -> void:
	if not Network.is_active_host():
		return
	current_topic = topic
	notify_loading.rpc(current_topic)
	api.fetch_questions(current_topic, TARGET_QUESTION_COUNT)

@rpc("any_peer", "reliable")
func request_start_round(topic: String) -> void:
	if Network.is_active_host() and multiplayer.get_remote_sender_id() == Network.room_leader_id:
		_begin_start_round(topic)

@rpc("authority", "call_local", "reliable")
func notify_loading(topic: String) -> void:
	current_topic = topic
	ui.set_topic(topic)
	ui.topic_picker_box.visible = false
	ui.question_badge_label.text = "LOADING"
	ui.question_label.text = "Loading %s questions..." % topic
	ui.set_status("⏳ Fetching questions...")

func _on_questions_loaded(loaded: Array) -> void:
	if not Network.is_active_host():
		return
	questions = loaded.duplicate(true)
	questions_ready = not questions.is_empty()
	sync_questions.rpc(questions, current_topic)
	_send_question(0)

@rpc("authority", "call_local", "reliable")
func sync_questions(synced_questions: Array, topic: String) -> void:
	questions = synced_questions.duplicate(true)
	questions_ready = not questions.is_empty()
	current_topic = topic
	ui.set_topic(topic)

@rpc("any_peer", "reliable")
func request_current_question() -> void:
	if not Network.is_active_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not questions_ready or questions.is_empty():
		return
	sync_questions.rpc_id(sender_id, questions, current_topic)
	sync_scores.rpc_id(sender_id, Network.players)
	if current_index < questions.size():
		var item: Dictionary = questions[current_index]
		display_question.rpc_id(sender_id, item["q"], item["options"], current_index + 1, questions.size())
	else:
		show_results.rpc_id(sender_id, _get_score_summary())

func _send_question(idx: int) -> void:
	current_index = idx
	answered_this_round.clear()
	next_enabled_this_round = false
	if questions.is_empty() or idx >= questions.size():
		show_results.rpc(_get_score_summary())
		return
	var item: Dictionary = questions[idx]
	display_question.rpc(item["q"], item["options"], idx + 1, questions.size())

@rpc("authority", "call_local", "reliable")
func display_question(q_text: String, options: Array, q_num: int, total_q: int) -> void:
	current_index = q_num - 1
	has_answered_this_round = false
	SoundFx.play("deal")

	ui.show_question(
		q_text,
		options,
		q_num,
		total_q,
		Network.is_room_leader()
	)

	ui.set_next_enabled(false, Network.is_room_leader())

func _on_answer_selected(choice_idx: int) -> void:
	if not questions_ready or has_answered_this_round:
		return
	if current_index < 0 or current_index >= questions.size():
		return
	var opts: Array = questions[current_index].get("options", [])
	if choice_idx < 0 or choice_idx >= opts.size():
		return

	has_answered_this_round = true
	ui.lock_answers(choice_idx)
	ui.set_status("🔒 Answer locked in! Waiting for other players...")

	submit_answer.rpc_id(1, current_index, choice_idx)

func _get_active_peer_count() -> int:
	return maxi(1, Network.players.size())

func _on_players_updated() -> void:
	ui.update_scoreboard(Network.players)
	ui.set_player_count(max(1, Network.players.size()))
	if not Network.is_active_host() or next_enabled_this_round or not questions_ready:
		return
	var expected_count := _get_active_peer_count()
	if answered_this_round.size() >= expected_count:
		next_enabled_this_round = true
		enable_host_next.rpc()

func _find_player_key(sender_id: int) -> Variant:
	if Network.players.has(sender_id):
		return sender_id
	var as_str := str(sender_id)
	if Network.players.has(as_str):
		return as_str
	for k in Network.players.keys():
		if int(k) == sender_id:
			return k
	return null

@rpc("any_peer", "reliable")
func submit_answer(q_idx: int, choice_idx: int) -> void:
	if not Network.is_active_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	_handle_submit_answer(sender_id, q_idx, choice_idx)

func _handle_submit_answer(sender_id: int, q_idx: int, choice_idx: int) -> void:
	if q_idx != current_index or q_idx < 0 or q_idx >= questions.size():
		return
	if answered_this_round.has(sender_id):
		return
	var player_key: Variant = _find_player_key(sender_id)
	if player_key == null:
		return
	var options: Array = questions[q_idx].get("options", [])
	if choice_idx < 0 or choice_idx >= options.size():
		return
	answered_this_round[sender_id] = true

	var correct_idx: int = int(questions[q_idx]["answer"])
	var was_correct: bool = choice_idx == correct_idx
	var awarded_pts: int = 0
	if was_correct:
		Network.award_game_points(player_key, "trivia", 100)
		awarded_pts = 100
	var player_entry: Dictionary = Network.players[player_key]
	var feedback_name := str(player_entry.get("name", "Player"))
	reveal_answer.rpc_id(sender_id, choice_idx, correct_idx, was_correct, feedback_name, awarded_pts)

	var expected_count := _get_active_peer_count()
	update_host_progress.rpc(answered_this_round.size(), expected_count)

	if not next_enabled_this_round and answered_this_round.size() >= expected_count:
		next_enabled_this_round = true
		question_complete.rpc(correct_idx)
		enable_host_next.rpc()

@rpc("authority", "call_local", "reliable")
func update_host_progress(answered_count: int, expected_count: int) -> void:
	if Network.is_active_host() and not next_enabled_this_round:
		ui.set_status("⏳ Answers locked: %d / %d (Next unlocks when all answer)" % [answered_count, expected_count])

@rpc("authority", "call_local", "reliable")
func enable_host_next() -> void:
	if Network.is_room_leader():
		next_enabled_this_round = true
		ui.set_next_enabled(true, true)
		ui.set_status("✅ Everyone answered! Click Next →")
	else:
		ui.set_next_enabled(false, false)
		ui.set_status("✅ Everyone answered! Waiting for host to go next...")

func _on_next_pressed() -> void:
	if not Network.is_room_leader():
		return
	if not next_enabled_this_round:
		return
	if Network.is_active_host():
		_send_question(current_index + 1)
	else:
		request_next_question.rpc_id(1)

@rpc("any_peer", "reliable")
func request_next_question() -> void:
	if Network.is_active_host() and multiplayer.get_remote_sender_id() == Network.room_leader_id and next_enabled_this_round:
		_send_question(current_index + 1)

@rpc("authority", "call_local", "reliable")
func reveal_answer(choice_idx: int, correct_idx: int, was_correct: bool, player_name: String, awarded_pts: int) -> void:
	SoundFx.play("correct" if was_correct else "wrong")
	ui.show_answer_feedback(choice_idx, correct_idx, was_correct, player_name, awarded_pts)

@rpc("authority", "call_local", "reliable")
func question_complete(correct_idx: int) -> void:
	ui.show_correct_answer(correct_idx)

@rpc("authority", "call_local", "reliable")
func sync_scores(updated_players: Dictionary) -> void:
	Network.players = updated_players
	ui.update_scoreboard(Network.players)
	ui.set_player_count(max(1, Network.players.size()))

func _get_score_summary() -> String:
	var parts: Array[String] = []
	for id in Network.players:
		var p = Network.players[id]
		parts.append("%s: %d pts" % [p["name"], p["score"]])
	return "🏆 Final Results\n\n" + "\n".join(parts)

@rpc("authority", "call_local", "reliable")
func show_results(summary: String) -> void:
	ui.show_results(summary, Network.players)

func _on_back_to_lobby_pressed() -> void:
	if Network.is_room_leader():
		Network.request_return_to_lobby.rpc_id(1)
