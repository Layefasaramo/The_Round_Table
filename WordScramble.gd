extends Control

const BrowserInputScript = preload("res://BrowserInput.gd")

const LOBBY_SCENE_PATH := "res://lobby.tscn"

const COL_BG_WOOD := Color("#5B371C")
const COL_WOOD_DARK := Color("#3D2310")
const COL_CREAM_CARD := Color("#F7EEDB")
const COL_CREAM_SOFT := Color("#EFE0C4")
const COL_INK := Color("#23160D")
const COL_MUTED := Color("#6E5039")
const COL_CORAL := Color("#E25A3B")
const COL_GOLD := Color("#D99B26")
const COL_TEAL := Color("#1E8C7A")

const ROUND_TIME := 30.0
const TOTAL_ROUNDS := 5

const WORD_BANK: Array[Dictionary] = [
	{ "word": "TABLE", "hint": "Everyone sits around this at game night" },
	{ "word": "HOTSPOT", "hint": "How phones share local Wi-Fi on the move" },
	{ "word": "SKETCH", "hint": "A quick drawing before the guessers chime in" },
	{ "word": "TRIVIA", "hint": "Fast-paced facts and quick-draw answers" },
	{ "word": "PUZZLE", "hint": "Rearrange the pieces until it clicks" },
	{ "word": "VICTORY", "hint": "Top of the high score board" },
	{ "word": "COMPASS", "hint": "Points the way at the center of the dial" },
	{ "word": "BANTER", "hint": "Lively table talk between rounds" }
]

var _round_index: int = 0
var _time_left: float = ROUND_TIME
var _round_active: bool = false
var _countdown_played: bool = false
var _target_word: String = ""
var _scrambled_word: String = ""

var _round_label: Label
var _timer_label: Label
var _hint_label: Label
var _scrambled_label: Label
var _status_label: Label

# Host custom word & rearranger controls
var _host_setup_panel: PanelContainer
var _custom_word_input: LineEdit
var _custom_hint_input: LineEdit
var _deal_custom_btn: Button
var _random_word_btn: Button

# Guesser controls (hidden for host)
var _guess_row: HBoxContainer
var _guess_input: LineEdit
var _submit_btn: Button
var _next_btn: Button
var _lobby_btn: Button
var _scores_list: VBoxContainer

# Game / Set Over Overlay
var _game_over_overlay: PanelContainer
var _winner_banner_label: Label
var _final_standings_vbox: VBoxContainer
var _play_again_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	SoundFx.play_bgm()

	if Network.has_signal("players_updated") and not Network.players_updated.is_connected(_refresh_scores_ui):
		Network.players_updated.connect(_refresh_scores_ui)
	if Network.has_signal("room_state_updated") and not Network.room_state_updated.is_connected(_sync_role_controls):
		Network.room_state_updated.connect(_sync_role_controls)

	_refresh_scores_ui()
	_sync_role_controls()

	if Network.is_room_leader():
		_status_label.text = "Type a word above and click Scramble & Deal (or Random Word) for guests to guess."
	else:
		_status_label.text = "Waiting for host to provide and scramble a word..."

@rpc("any_peer", "reliable")
func client_scene_ready() -> void:
	if Network.is_active_host() and _round_active and multiplayer.get_remote_sender_id() > 1:
		_rpc_deal_round.rpc_id(multiplayer.get_remote_sender_id(), _round_index, _target_word, _scrambled_word, _hint_label.text.trim_prefix("Hint: "), _time_left)

func _process(delta: float) -> void:
	if not _round_active:
		return

	_time_left = maxf(0.0, _time_left - delta)
	_timer_label.text = "Time: %.0fs" % ceil(_time_left)
	if _time_left <= 10.0 and not _countdown_played:
		_countdown_played = true
		SoundFx.play("countdown_10")

	if Network.is_active_host() and _time_left <= 0.0:
		_round_active = false
		_rpc_round_timeout.rpc(_target_word)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG_WOOD
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var main_card := PanelContainer.new()
	main_card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 16, COL_WOOD_DARK, 3, 18, 14))
	main_card.anchor_left = 0.05
	main_card.anchor_top = 0.05
	main_card.anchor_right = 0.69
	main_card.anchor_bottom = 0.95
	add_child(main_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	main_card.add_child(vb)

	var top_bar := HBoxContainer.new()
	vb.add_child(top_bar)

	_round_label = Label.new()
	_round_label.text = "Round 0 / %d" % TOTAL_ROUNDS
	_round_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_round_label.add_theme_font_size_override("font_size", 17)
	_round_label.add_theme_color_override("font_color", COL_INK)
	top_bar.add_child(_round_label)

	_timer_label = Label.new()
	_timer_label.text = "Time: 30s"
	_timer_label.add_theme_font_size_override("font_size", 17)
	_timer_label.add_theme_color_override("font_color", COL_CORAL)
	top_bar.add_child(_timer_label)

	var title_lbl := Label.new()
	title_lbl.text = "Word Arrangement"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", COL_WOOD_DARK)
	vb.add_child(title_lbl)

	# --- HOST WORD INPUT & REARRANGER BAR ---
	_host_setup_panel = PanelContainer.new()
	_host_setup_panel.add_theme_stylebox_override("panel", _make_box(COL_CREAM_SOFT, 10, COL_WOOD_DARK, 1, 10, 8))
	vb.add_child(_host_setup_panel)

	var host_vb := VBoxContainer.new()
	host_vb.add_theme_constant_override("separation", 6)
	_host_setup_panel.add_child(host_vb)

	var host_title := Label.new()
	host_title.text = "Host Word Setter & Rearranger"
	host_title.add_theme_font_size_override("font_size", 13)
	host_title.add_theme_color_override("font_color", COL_INK)
	host_vb.add_child(host_title)

	var host_inputs := HBoxContainer.new()
	host_inputs.add_theme_constant_override("separation", 6)
	host_vb.add_child(host_inputs)

	_custom_word_input = LineEdit.new()
	_custom_word_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(_custom_word_input, "Enter word (letters only)...")
	_custom_word_input.text_submitted.connect(func(_t: String): _on_deal_custom_word())
	host_inputs.add_child(_custom_word_input)

	_custom_hint_input = LineEdit.new()
	_custom_hint_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(_custom_hint_input, "Optional hint...")
	_custom_hint_input.text_submitted.connect(func(_t: String): _on_deal_custom_word())
	host_inputs.add_child(_custom_hint_input)

	var host_btns := HBoxContainer.new()
	host_btns.add_theme_constant_override("separation", 6)
	host_vb.add_child(host_btns)

	_deal_custom_btn = _make_button("Scramble & Deal", COL_GOLD, COL_INK)
	_deal_custom_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deal_custom_btn.pressed.connect(_on_deal_custom_word)
	host_btns.add_child(_deal_custom_btn)

	_random_word_btn = _make_button("Random Word", COL_CREAM_CARD, COL_INK)
	_random_word_btn.pressed.connect(_on_deal_random_word)
	host_btns.add_child(_random_word_btn)

	_hint_label = Label.new()
	_hint_label.text = "Hint: Waiting for word..."
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", COL_MUTED)
	vb.add_child(_hint_label)

	var word_box := PanelContainer.new()
	word_box.add_theme_stylebox_override("panel", _make_box(COL_CREAM_SOFT, 12, COL_WOOD_DARK, 2, 14, 12))
	vb.add_child(word_box)

	_scrambled_label = Label.new()
	_scrambled_label.text = "W O R D"
	_scrambled_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scrambled_label.add_theme_font_size_override("font_size", 28)
	_scrambled_label.add_theme_color_override("font_color", COL_INK)
	word_box.add_child(_scrambled_label)

	_guess_row = HBoxContainer.new()
	_guess_row.add_theme_constant_override("separation", 8)
	vb.add_child(_guess_row)

	_guess_input = LineEdit.new()
	_guess_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(_guess_input, "Type the arranged word...")
	_guess_input.text_submitted.connect(func(_txt: String): _on_submit_pressed())
	_guess_row.add_child(_guess_input)

	_submit_btn = _make_button("Submit", COL_TEAL, Color.WHITE)
	_submit_btn.pressed.connect(_on_submit_pressed)
	_guess_row.add_child(_submit_btn)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", COL_INK)
	vb.add_child(_status_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 10)
	vb.add_child(footer_row)

	_next_btn = _make_button("Next Word", COL_GOLD, COL_INK)
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.visible = false
	_next_btn.pressed.connect(_on_next_word_pressed)
	footer_row.add_child(_next_btn)

	_lobby_btn = _make_button("Back to Table", COL_CORAL, Color.WHITE)
	_lobby_btn.pressed.connect(_on_back_to_lobby)
	footer_row.add_child(_lobby_btn)

	# Right panel: Live table word scores
	var board_card := PanelContainer.new()
	board_card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 16, COL_WOOD_DARK, 3, 14, 12))
	board_card.anchor_left = 0.71
	board_card.anchor_top = 0.05
	board_card.anchor_right = 0.95
	board_card.anchor_bottom = 0.95
	add_child(board_card)

	var board_vb := VBoxContainer.new()
	board_vb.add_theme_constant_override("separation", 8)
	board_card.add_child(board_vb)

	var board_title := Label.new()
	board_title.text = "Word Scores"
	board_title.add_theme_font_size_override("font_size", 17)
	board_title.add_theme_color_override("font_color", COL_INK)
	board_vb.add_child(board_title)

	_scores_list = VBoxContainer.new()
	_scores_list.add_theme_constant_override("separation", 6)
	board_vb.add_child(_scores_list)

	# --- ROUND OVER / GAME SUMMARY OVERLAY ---
	_build_game_over_overlay()

func _build_game_over_overlay() -> void:
	_game_over_overlay = PanelContainer.new()
	_game_over_overlay.visible = false
	_game_over_overlay.add_theme_stylebox_override("panel", _make_box(Color(0.14, 0.08, 0.03, 0.96), 18, COL_GOLD, 3, 24, 20))
	_game_over_overlay.anchor_left = 0.16
	_game_over_overlay.anchor_top = 0.15
	_game_over_overlay.anchor_right = 0.84
	_game_over_overlay.anchor_bottom = 0.85
	add_child(_game_over_overlay)

	var ov_vb := VBoxContainer.new()
	ov_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_vb.add_theme_constant_override("separation", 14)
	_game_over_overlay.add_child(ov_vb)

	var ov_title := Label.new()
	ov_title.text = "Round Over — Word Arrangement!"
	ov_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_title.add_theme_font_size_override("font_size", 26)
	ov_title.add_theme_color_override("font_color", COL_GOLD)
	ov_vb.add_child(ov_title)

	_winner_banner_label = Label.new()
	_winner_banner_label.text = "Champion: ..."
	_winner_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_winner_banner_label.add_theme_font_size_override("font_size", 18)
	_winner_banner_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	ov_vb.add_child(_winner_banner_label)

	var standings_box := PanelContainer.new()
	standings_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	standings_box.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 12, COL_WOOD_DARK, 2, 14, 12))
	ov_vb.add_child(standings_box)

	_final_standings_vbox = VBoxContainer.new()
	_final_standings_vbox.add_theme_constant_override("separation", 8)
	standings_box.add_child(_final_standings_vbox)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	ov_vb.add_child(btn_row)

	_play_again_btn = _make_button("Play Again", COL_TEAL, Color.WHITE)
	_play_again_btn.pressed.connect(_on_play_again_pressed)
	btn_row.add_child(_play_again_btn)

	var back_btn := _make_button("Back to Table", COL_CORAL, Color.WHITE)
	back_btn.pressed.connect(_on_back_to_lobby)
	btn_row.add_child(back_btn)

func _sync_role_controls() -> void:
	var is_host: bool = Network.is_room_leader()
	if _host_setup_panel != null:
		_host_setup_panel.visible = is_host
	if _guess_row != null:
		_guess_row.visible = not is_host

func _sanitize_word(raw: String) -> String:
	var cleaned := ""
	var upper := raw.strip_edges().to_upper()
	for i in range(upper.length()):
		var ch := upper.substr(i, 1)
		if ch >= "A" and ch <= "Z":
			cleaned += ch
	return cleaned

func _on_deal_custom_word() -> void:
	if not Network.is_room_leader():
		return

	var word := _sanitize_word(_custom_word_input.text)
	if word.length() < 2:
		_status_label.text = "Enter a valid word with at least 2 letters."
		return

	var hint := _custom_hint_input.text.strip_edges()
	if hint.is_empty():
		hint = "%d letters — unscramble them!" % word.length()

	_custom_word_input.text = ""
	_custom_hint_input.text = ""
	request_word_round.rpc_id(1, word, hint)

func _on_deal_random_word() -> void:
	if not Network.is_room_leader():
		return
	var entry: Dictionary = WORD_BANK[randi() % WORD_BANK.size()]
	var word := _sanitize_word(str(entry.get("word", "TABLE")))
	var hint := str(entry.get("hint", "Unscramble the letters"))
	request_word_round.rpc_id(1, word, hint)

@rpc("any_peer", "reliable")
func request_word_round(word: String, hint: String) -> void:
	if Network.is_active_host() and multiplayer.get_remote_sender_id() == Network.room_leader_id:
		_deal_word_to_table(word, hint)

func _deal_word_to_table(word: String, hint: String) -> void:
	if not Network.is_active_host():
		return
	if _round_index >= TOTAL_ROUNDS:
		_rpc_finish_game.rpc()
		return

	_round_index += 1
	var scrambled := _scramble_letters(word)
	_rpc_deal_round.rpc(_round_index, word, scrambled, hint, ROUND_TIME)

func _scramble_letters(word: String) -> String:
	if word.length() <= 1:
		return word
	var chars: Array[String] = []
	for i in range(word.length()):
		chars.append(word.substr(i, 1))

	var result: String = word
	for _attempt in range(12):
		chars.shuffle()
		result = "".join(chars)
		if result != word:
			break
	return result

@rpc("authority", "call_local", "reliable")
func _rpc_deal_round(round_num: int, word: String, scrambled: String, hint: String, duration: float) -> void:
	var is_host: bool = Network.is_room_leader()
	_sync_role_controls()

	if _game_over_overlay != null:
		_game_over_overlay.visible = false

	_round_index = round_num
	_target_word = word.to_upper()
	_scrambled_word = scrambled.to_upper()
	_time_left = duration
	_round_active = true
	_countdown_played = false
	SoundFx.play("deal")

	_round_label.text = "Round %d / %d" % [_round_index, TOTAL_ROUNDS]
	_timer_label.text = "Time: %.0fs" % ceil(_time_left)
	_hint_label.text = "Hint: %s" % hint
	_scrambled_label.text = " ".join(_split_chars(_scrambled_word))
	_next_btn.visible = false

	if is_host:
		_status_label.text = "Secret word: %s — guests are guessing!" % _target_word
	else:
		_status_label.text = "Rearrange the letters and submit your guess!"
		_guess_input.text = ""
		_guess_input.editable = true
		_submit_btn.disabled = false
		_guess_input.grab_focus()

func _on_submit_pressed() -> void:
	if Network.is_room_leader() or not _round_active:
		return
	var guess := _sanitize_word(_guess_input.text)
	if guess.is_empty():
		return
	_rpc_submit_guess.rpc_id(1, guess)

@rpc("any_peer", "reliable")
func _rpc_submit_guess(guess: String) -> void:
	if not Network.is_active_host() or not _round_active:
		return

	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0 or sender_id == 1:
		return

	var clean_guess := _sanitize_word(guess)
	if clean_guess == _target_word:
		_round_active = false
		var speed_bonus: int = int(ceil(_time_left))
		var points_earned: int = 100 + (speed_bonus * 5)
		Network.award_game_points(sender_id, "word", points_earned)

		var p_info: Dictionary = Network.players.get(sender_id, Network.players.get(str(sender_id), {}))
		var winner_name: String = str(p_info.get("name", "Player %d" % sender_id))
		_rpc_round_won.rpc(winner_name, _target_word, points_earned)
	else:
		_rpc_wrong_guess.rpc_id(sender_id, clean_guess)

@rpc("authority", "call_local", "reliable")
func _rpc_wrong_guess(bad_guess: String) -> void:
	SoundFx.play("wrong")
	_status_label.text = "\"%s\" isn't quite right—try again!" % bad_guess

@rpc("authority", "call_local", "reliable")
func _rpc_round_won(winner_name: String, word: String, pts: int) -> void:
	SoundFx.play("correct")
	_round_active = false
	_guess_input.editable = false
	_submit_btn.disabled = true
	_status_label.text = "%s solved \"%s\" for +%d pts!" % [winner_name, word, pts]
	_refresh_scores_ui()

	if _round_index >= TOTAL_ROUNDS:
		_next_btn.visible = false
		if Network.is_active_host():
			await get_tree().create_timer(1.4).timeout
			_rpc_finish_game.rpc()
	else:
		_next_btn.visible = Network.is_room_leader()

@rpc("authority", "call_local", "reliable")
func _rpc_round_timeout(word: String) -> void:
	SoundFx.play("wrong")
	_round_active = false
	_guess_input.editable = false
	_submit_btn.disabled = true
	_status_label.text = "Time's up! The word was \"%s\"." % word

	if _round_index >= TOTAL_ROUNDS:
		_next_btn.visible = false
		if Network.is_active_host():
			await get_tree().create_timer(1.4).timeout
			_rpc_finish_game.rpc()
	else:
		_next_btn.visible = Network.is_room_leader()

@rpc("authority", "call_local", "reliable")
func _rpc_finish_game() -> void:
	_round_active = false
	_guess_input.editable = false
	_submit_btn.disabled = true
	_next_btn.visible = false
	_status_label.text = "Round Over! Check the final Word Arrangement results."
	_refresh_scores_ui()
	_show_game_over_overlay()

func _show_game_over_overlay() -> void:
	if _game_over_overlay == null:
		return

	if _play_again_btn != null:
		_play_again_btn.visible = Network.is_room_leader()

	for c in _final_standings_vbox.get_children():
		c.queue_free()

	var list: Array[Dictionary] = []
	for pid in Network.players:
		var p_var: Variant = Network.players[pid]
		if typeof(p_var) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = p_var
		list.append({
			"name": str(p.get("name", "Player")),
			"word_score": int(p.get("word_score", 0)),
			"total_score": int(p.get("score", 0))
		})

	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["word_score"]) > int(b["word_score"])
	)

	if not list.is_empty():
		var top: Dictionary = list[0]
		var top_pts: int = int(top["word_score"])
		if top_pts > 0:
			_winner_banner_label.text = "Word Champion: %s (%d pts)" % [str(top["name"]), top_pts]
		else:
			_winner_banner_label.text = "No points scored this set — try another round!"

	for i in range(list.size()):
		var row_data: Dictionary = list[i]
		var row_lbl := Label.new()
		row_lbl.text = "#%d  %s  —  Word: %d pts   (Table Total: %d pts)" % [
			i + 1,
			str(row_data["name"]),
			int(row_data["word_score"]),
			int(row_data["total_score"])
		]
		row_lbl.add_theme_font_size_override("font_size", 15)
		row_lbl.add_theme_color_override("font_color", COL_INK)
		_final_standings_vbox.add_child(row_lbl)

	_game_over_overlay.visible = true

func _on_play_again_pressed() -> void:
	if not Network.is_room_leader():
		return
	request_reset_set.rpc_id(1)

@rpc("any_peer", "reliable")
func request_reset_set() -> void:
	if Network.is_active_host() and multiplayer.get_remote_sender_id() == Network.room_leader_id:
		_rpc_reset_set.rpc()

@rpc("authority", "call_local", "reliable")
func _rpc_reset_set() -> void:
	_round_index = 0
	_round_active = false
	_target_word = ""
	_scrambled_word = ""
	_round_label.text = "Round 0 / %d" % TOTAL_ROUNDS
	_timer_label.text = "Time: 30s"
	_hint_label.text = "Hint: Waiting for word..."
	_scrambled_label.text = "W O R D"
	_next_btn.visible = false
	if _game_over_overlay != null:
		_game_over_overlay.visible = false
	if Network.is_room_leader():
		_status_label.text = "New set ready! Type a word above and click Scramble & Deal."
	else:
		_status_label.text = "Waiting for host to deal the first word of the new set..."

func _on_next_word_pressed() -> void:
	if not Network.is_room_leader():
		return
	_status_label.text = "Enter a new word above and click Scramble & Deal (or Random Word)."
	_next_btn.visible = false
	if _custom_word_input != null:
		_custom_word_input.grab_focus()

func _on_back_to_lobby() -> void:
	if Network.is_room_leader():
		Network.request_return_to_lobby.rpc_id(1)

func _refresh_scores_ui() -> void:
	if _scores_list == null:
		return
	for c in _scores_list.get_children():
		c.queue_free()

	for pid in Network.players:
		var p_var: Variant = Network.players[pid]
		if typeof(p_var) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = p_var
		var p_name: String = str(p.get("name", "Player"))
		var w_pts: int = int(p.get("word_score", 0))
		var row := Label.new()
		row.text = "• %s — %d pts" % [p_name, w_pts]
		row.add_theme_font_size_override("font_size", 14)
		row.add_theme_color_override("font_color", COL_INK)
		_scores_list.add_child(row)

func _split_chars(txt: String) -> Array[String]:
	var out: Array[String] = []
	for i in range(txt.length()):
		out.append(txt.substr(i, 1))
	return out

func _style_line_edit(le: LineEdit, placeholder_txt: String) -> void:
	BrowserInputScript.configure_line_edit(le)
	le.placeholder_text = placeholder_txt
	le.editable = true
	le.context_menu_enabled = true
	le.caret_blink = true
	le.caret_blink_interval = 0.5
	le.caret_force_displayed = true
	le.add_theme_stylebox_override("normal", _make_box(Color.WHITE, 8, COL_WOOD_DARK, 1, 10, 6))
	le.add_theme_stylebox_override("focus", _make_box(Color.WHITE, 8, COL_TEAL, 2, 10, 6))
	le.add_theme_color_override("font_color", COL_INK)
	le.add_theme_color_override("font_placeholder_color", COL_MUTED)
	le.add_theme_color_override("caret_color", Color("#111111"))

func _make_button(txt: String, bg_col: Color, fg_col: Color) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", fg_col)
	btn.add_theme_color_override("font_hover_color", fg_col)
	btn.add_theme_color_override("font_pressed_color", fg_col)
	btn.add_theme_stylebox_override("normal", _make_box(bg_col, 8, COL_WOOD_DARK, 1, 14, 8))
	btn.add_theme_stylebox_override("hover", _make_box(bg_col.lightened(0.08), 8, COL_WOOD_DARK, 2, 14, 8))
	btn.add_theme_stylebox_override("pressed", _make_box(bg_col.darkened(0.1), 8, COL_WOOD_DARK, 2, 14, 8))
	return btn

func _make_box(bg: Color, radius: int, border: Color, border_w: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb
