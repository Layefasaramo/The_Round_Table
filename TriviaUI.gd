extends Control
class_name TriviaUI

signal start_round_pressed(topic: String)
signal answer_selected(choice_idx: int)
signal next_pressed
signal back_to_lobby_pressed

const TABLE_IMAGE_PATH := "res://assets/tableimage.png"

const COL_WOOD_BG := Color("#6E3E1E")
const COL_WOOD_DARK := Color("#3B1E0C")
const COL_WOOD_LIGHT := Color("#A86B3E")
const COL_CREAM := Color("#F4E3C3")
const COL_CREAM_CARD := Color("#FAF0DC")
const COL_INK := Color("#23160D")
const COL_MUTED := Color("#6E5442")
const COL_CORAL := Color("#E56343")
const COL_TEAL := Color("#1E8E7A")
const COL_GOLD := Color("#D99626")
const COL_VIOLET := Color("#6D5CE6")
const COL_GREEN := Color("#2E8B47")

const TOPICS := ["Pop Culture", "Science", "History", "Sports"]

var header_title_label: Label
var header_sub_label: Label
var topic_badge_label: Label
var players_count_label: Label
var question_badge_label: Label
var question_label: Label
var status_label: Label
var leader_label: Label

var topic_picker_box: HBoxContainer
var option_buttons: Array[Button] = []
var next_btn: Button
var lobby_btn: Button

var left_scores_vbox: VBoxContainer
var right_scores_vbox: VBoxContainer
var results_overlay: PanelContainer
var results_list: VBoxContainer
var results_winner_label: Label

var _current_topic := "Pop Culture"
var _locked_choice := -1

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _make_box(
	bg: Color,
	radius: int = 16,
	border_col: Color = COL_WOOD_DARK,
	border_w: int = 2,
	pad_x: int = 12,
	pad_y: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border_col
		sb.set_border_width_all(border_w)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

func _set_rect_anchors(ctrl: Control, l: float, t: float, r: float, b: float) -> void:
	ctrl.anchor_left = l
	ctrl.anchor_top = t
	ctrl.anchor_right = r
	ctrl.anchor_bottom = b
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0

func _set_centered_box(ctrl: Control, cx: float, cy: float, w: float, h: float) -> void:
	ctrl.anchor_left = cx
	ctrl.anchor_top = cy
	ctrl.anchor_right = cx
	ctrl.anchor_bottom = cy
	ctrl.offset_left = -w * 0.5
	ctrl.offset_top = -h * 0.5
	ctrl.offset_right = w * 0.5
	ctrl.offset_bottom = h * 0.5

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_WOOD_BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := Control.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# --- TOP TITLE HEADER ---
	var title_box := VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 1)
	_set_rect_anchors(title_box, 0.25, 0.01, 0.75, 0.115)
	root.add_child(title_box)

	header_title_label = Label.new()
	header_title_label.text = "Trivia Rush"
	header_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_title_label.add_theme_font_size_override("font_size", 32)
	header_title_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	title_box.add_child(header_title_label)

	header_sub_label = Label.new()
	header_sub_label.text = "Gather 'round the digital table."
	header_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_sub_label.add_theme_font_size_override("font_size", 14)
	header_sub_label.add_theme_color_override("font_color", COL_CREAM)
	title_box.add_child(header_sub_label)

	# --- CENTRAL TABLE ARTWORK STAGE ---
	var stage := Control.new()
	_set_rect_anchors(stage, 0.22, 0.11, 0.78, 0.865)
	root.add_child(stage)

	if ResourceLoader.exists(TABLE_IMAGE_PATH):
		var table_tex := TextureRect.new()
		table_tex.texture = load(TABLE_IMAGE_PATH)
		table_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		table_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		table_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		table_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(table_tex)

	# Top info pills: round/question badge, topic, and player count
	var top_pills := HBoxContainer.new()
	top_pills.alignment = BoxContainer.ALIGNMENT_CENTER
	top_pills.add_theme_constant_override("separation", 8)
	_set_centered_box(top_pills, 0.50, 0.145, 360, 30)
	stage.add_child(top_pills)

	var q_pill := PanelContainer.new()
	q_pill.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 10, COL_WOOD_DARK, 2, 8, 2))
	top_pills.add_child(q_pill)

	question_badge_label = Label.new()
	question_badge_label.text = "READY"
	question_badge_label.add_theme_font_size_override("font_size", 11)
	question_badge_label.add_theme_color_override("font_color", COL_INK)
	q_pill.add_child(question_badge_label)

	var topic_pill := PanelContainer.new()
	topic_pill.add_theme_stylebox_override("panel", _make_box(COL_GOLD, 10, COL_WOOD_DARK, 2, 8, 2))
	top_pills.add_child(topic_pill)

	topic_badge_label = Label.new()
	topic_badge_label.text = _current_topic
	topic_badge_label.add_theme_font_size_override("font_size", 11)
	topic_badge_label.add_theme_color_override("font_color", COL_INK)
	topic_pill.add_child(topic_badge_label)

	var p_pill := PanelContainer.new()
	p_pill.add_theme_stylebox_override("panel", _make_box(COL_CREAM, 10, COL_WOOD_DARK, 2, 8, 2))
	top_pills.add_child(p_pill)

	players_count_label = Label.new()
	players_count_label.text = "1 Player"
	players_count_label.add_theme_font_size_override("font_size", 11)
	players_count_label.add_theme_color_override("font_color", COL_INK)
	p_pill.add_child(players_count_label)

	leader_label = Label.new()
	leader_label.text = "Leader: --"
	leader_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	leader_label.add_theme_font_size_override("font_size", 12)
	leader_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	_set_rect_anchors(leader_label, 0.30, 0.18, 0.70, 0.215)
	stage.add_child(leader_label)

	# Center Question Card
	var q_card := PanelContainer.new()
	q_card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 18, COL_WOOD_DARK, 3, 16, 10))
	_set_centered_box(q_card, 0.50, 0.29, 440, 104)
	stage.add_child(q_card)

	var q_vbox := VBoxContainer.new()
	q_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	q_vbox.add_theme_constant_override("separation", 6)
	q_card.add_child(q_vbox)

	question_label = Label.new()
	question_label.text = "Pick a topic to start Trivia Rush!"
	question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	question_label.add_theme_font_size_override("font_size", 15)
	question_label.add_theme_color_override("font_color", COL_INK)
	q_vbox.add_child(question_label)

	# Host Topic Picker Row (hidden until show_topic_picker() is called)
	topic_picker_box = HBoxContainer.new()
	topic_picker_box.alignment = BoxContainer.ALIGNMENT_CENTER
	topic_picker_box.add_theme_constant_override("separation", 6)
	topic_picker_box.visible = false
	_set_centered_box(topic_picker_box, 0.50, 0.43, 440, 34)
	stage.add_child(topic_picker_box)

	for t_name in TOPICS:
		var t_btn := Button.new()
		t_btn.text = t_name
		t_btn.add_theme_font_size_override("font_size", 11)
		t_btn.add_theme_stylebox_override("normal", _make_box(COL_GOLD, 10, COL_WOOD_DARK, 2, 8, 3))
		t_btn.add_theme_stylebox_override("hover", _make_box(COL_CORAL, 10, COL_WOOD_DARK, 2, 8, 3))
		t_btn.add_theme_color_override("font_color", COL_INK)
		var chosen: String = t_name
		t_btn.pressed.connect(func(): start_round_pressed.emit(chosen))
		topic_picker_box.add_child(t_btn)

	# 2x2 Answer Option Buttons
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_set_centered_box(grid, 0.50, 0.64, 440, 148)
	stage.add_child(grid)

	option_buttons.clear()
	var letters := ["A", "B", "C", "D"]
	for i in range(4):
		var btn := Button.new()
		btn.text = "%s: Option %d" % [letters[i], i + 1]
		btn.visible = false
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 13)
		_apply_option_style(btn, COL_CREAM_CARD, COL_INK)
		var idx := i
		btn.pressed.connect(func(): _on_option_pressed(idx))
		grid.add_child(btn)
		option_buttons.append(btn)

	# --- LEFT & RIGHT PLAYER SCOREBOARD CARDS ---
	left_scores_vbox = VBoxContainer.new()
	left_scores_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	left_scores_vbox.add_theme_constant_override("separation", 12)
	_set_rect_anchors(left_scores_vbox, 0.13, 0.24, 0.28, 0.80)
	root.add_child(left_scores_vbox)

	right_scores_vbox = VBoxContainer.new()
	right_scores_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	right_scores_vbox.add_theme_constant_override("separation", 12)
	_set_rect_anchors(right_scores_vbox, 0.72, 0.24, 0.87, 0.80)
	root.add_child(right_scores_vbox)

	# --- BOTTOM ACTION BAR + STATUS ---
	var action_bar := PanelContainer.new()
	action_bar.add_theme_stylebox_override("panel", _make_box(COL_CREAM, 14, COL_WOOD_DARK, 2, 12, 6))
	_set_rect_anchors(action_bar, 0.18, 0.87, 0.82, 0.945)
	root.add_child(action_bar)

	var bar_hbox := HBoxContainer.new()
	bar_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_hbox.add_theme_constant_override("separation", 12)
	action_bar.add_child(bar_hbox)

	lobby_btn = Button.new()
	lobby_btn.text = "Back to Lobby"
	lobby_btn.custom_minimum_size = Vector2(130, 32)
	lobby_btn.add_theme_font_size_override("font_size", 13)
	lobby_btn.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 10, COL_WOOD_DARK, 2, 10, 4))
	lobby_btn.add_theme_stylebox_override("hover", _make_box(COL_WOOD_LIGHT, 10, COL_WOOD_DARK, 2, 10, 4))
	lobby_btn.add_theme_color_override("font_color", COL_INK)
	lobby_btn.pressed.connect(func(): back_to_lobby_pressed.emit())
	bar_hbox.add_child(lobby_btn)

	next_btn = Button.new()
	next_btn.text = "Next Question"
	next_btn.custom_minimum_size = Vector2(150, 32)
	next_btn.visible = false
	next_btn.disabled = true
	next_btn.add_theme_font_size_override("font_size", 13)
	next_btn.add_theme_stylebox_override("normal", _make_box(COL_TEAL, 10, COL_WOOD_DARK, 2, 12, 4))
	next_btn.add_theme_stylebox_override("hover", _make_box(COL_TEAL.lightened(0.1), 10, COL_WOOD_DARK, 2, 12, 4))
	next_btn.add_theme_stylebox_override("disabled", _make_box(COL_CREAM, 10, COL_MUTED, 1, 12, 4))
	next_btn.add_theme_color_override("font_color", Color.WHITE)
	next_btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	next_btn.pressed.connect(func(): next_pressed.emit())
	bar_hbox.add_child(next_btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override("font_color", COL_CREAM)
	_set_rect_anchors(status_label, 0.14, 0.95, 0.86, 0.99)
	root.add_child(status_label)

	_build_results_overlay()

func _build_results_overlay() -> void:
	results_overlay = PanelContainer.new()
	results_overlay.visible = false
	results_overlay.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.09, 0.04, 0.97), 16, COL_GOLD, 2, 18, 14))
	_set_rect_anchors(results_overlay, 0.16, 0.12, 0.84, 0.88)
	add_child(results_overlay)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	results_overlay.add_child(vb)

	var title := Label.new()
	title.text = "Trivia Results"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(title)

	results_winner_label = Label.new()
	results_winner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	results_winner_label.add_theme_font_size_override("font_size", 16)
	results_winner_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	vb.add_child(results_winner_label)

	results_list = VBoxContainer.new()
	results_list.add_theme_constant_override("separation", 6)
	results_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(results_list)

	var back_btn := Button.new()
	back_btn.text = "Back to Lobby"
	back_btn.custom_minimum_size = Vector2(0, 36)
	back_btn.add_theme_stylebox_override("normal", _make_box(COL_CORAL, 8, COL_WOOD_DARK, 1, 12, 6))
	back_btn.add_theme_stylebox_override("hover", _make_box(COL_CORAL.lightened(0.08), 8, COL_WOOD_DARK, 2, 12, 6))
	back_btn.add_theme_color_override("font_color", Color.WHITE)
	back_btn.pressed.connect(func(): back_to_lobby_pressed.emit())
	vb.add_child(back_btn)

func _apply_option_style(btn: Button, bg: Color, fg: Color) -> void:
	btn.add_theme_stylebox_override("normal", _make_box(bg, 14, COL_WOOD_DARK, 2, 12, 8))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.08), 14, COL_WOOD_DARK, 2, 12, 8))
	btn.add_theme_stylebox_override("pressed", _make_box(COL_GOLD, 14, COL_WOOD_DARK, 2, 12, 8))
	btn.add_theme_stylebox_override("disabled", _make_box(bg, 14, COL_WOOD_DARK, 2, 12, 8))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_disabled_color", fg)

func _on_option_pressed(idx: int) -> void:
	if _locked_choice >= 0:
		return
	answer_selected.emit(idx)

func _make_score_card(player_name: String, score: int, token_color: Color, is_host: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(106, 92)
	card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 8, 8))

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	card.add_child(vbox)

	var token := PanelContainer.new()
	token.custom_minimum_size = Vector2(34, 34)
	token.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	token.add_theme_stylebox_override("panel", _make_box(token_color, 17, COL_WOOD_DARK, 2, 4, 4))
	vbox.add_child(token)

	var init_lbl := Label.new()
	var clean := player_name.strip_edges()
	init_lbl.text = clean.left(1).to_upper() if not clean.is_empty() else "?"
	init_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	init_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	init_lbl.add_theme_font_size_override("font_size", 15)
	init_lbl.add_theme_color_override("font_color", Color.WHITE)
	token.add_child(init_lbl)

	var name_lbl := Label.new()
	name_lbl.text = clean if not clean.is_empty() else "Player"
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", COL_INK)
	vbox.add_child(name_lbl)

	var score_lbl := Label.new()
	score_lbl.text = "%d pts" % score
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_lbl.add_theme_font_size_override("font_size", 12)
	score_lbl.add_theme_color_override("font_color", COL_GREEN if is_host else COL_TEAL)
	vbox.add_child(score_lbl)

	return card

# --- PUBLIC API FOR Trivia.gd ---

func set_player_count(count: int) -> void:
	players_count_label.text = "%d Player" % count if count == 1 else "%d Players" % count

func set_topic(topic: String) -> void:
	_current_topic = topic
	topic_badge_label.text = topic

func set_status(message: String) -> void:
	status_label.text = message

func show_topic_picker() -> void:
	results_overlay.visible = false
	topic_picker_box.visible = true
	question_badge_label.text = "PICK TOPIC"
	question_label.text = "Choose a topic to kick off the round."
	for btn in option_buttons:
		btn.visible = false

func show_question(q_text: String, options: Array, q_num: int, total_q: int, _is_host: bool = false) -> void:
	_locked_choice = -1
	results_overlay.visible = false
	topic_picker_box.visible = false
	question_badge_label.text = "Q %d / %d" % [q_num, total_q]
	question_label.text = q_text

	var letters := ["A", "B", "C", "D"]
	for i in range(option_buttons.size()):
		var btn := option_buttons[i]
		if i < options.size():
			btn.visible = true
			btn.disabled = false
			btn.text = "%s: %s" % [letters[i], str(options[i])]
			_apply_option_style(btn, COL_CREAM_CARD, COL_INK)
		else:
			btn.visible = false

func lock_answers(choice_idx: int) -> void:
	_locked_choice = choice_idx
	for i in range(option_buttons.size()):
		var btn := option_buttons[i]
		btn.disabled = true
		if i == choice_idx:
			_apply_option_style(btn, COL_GOLD, COL_INK)
		else:
			_apply_option_style(btn, COL_CREAM, COL_MUTED)

func set_next_enabled(enabled: bool, is_host: bool) -> void:
	next_btn.visible = is_host
	next_btn.disabled = not (enabled and is_host)

func update_scoreboard(players: Dictionary) -> void:
	for child in left_scores_vbox.get_children():
		child.queue_free()
	for child in right_scores_vbox.get_children():
		child.queue_free()

	var palette := [COL_CORAL, COL_VIOLET, COL_TEAL, COL_GOLD]
	var idx := 0
	var leader_name := "--"
	var leader_score := -1

	for id in players:
		var pid := int(id)
		var p: Dictionary = players[id]
		var p_name := str(p.get("name", "Player"))
		var pts := int(p.get("score", 0))
		if pts > leader_score:
			leader_score = pts
			leader_name = p_name
		var col: Color = palette[idx % palette.size()]
		var card := _make_score_card(p_name, pts, col, pid == 1)

		if idx % 2 == 0:
			left_scores_vbox.add_child(card)
		else:
			right_scores_vbox.add_child(card)
		idx += 1
	leader_label.text = "Leader: %s  •  %d pts" % [leader_name, maxi(0, leader_score)]

func show_answer_feedback(choice_idx: int, correct_idx: int, was_correct: bool, player_name: String, awarded_pts: int) -> void:
	for i in range(option_buttons.size()):
		var btn := option_buttons[i]
		if not btn.visible:
			continue
		if i == correct_idx:
			_apply_option_style(btn, COL_GREEN, Color.WHITE)
		elif i == choice_idx and not was_correct:
			_apply_option_style(btn, COL_CORAL, Color.WHITE)
		else:
			_apply_option_style(btn, COL_CREAM, COL_MUTED)
	if was_correct:
		status_label.text = "%s got it right! +%d points" % [player_name, awarded_pts]
	else:
		status_label.text = "%s missed it. The highlighted answer is correct." % player_name

func show_correct_answer(correct_idx: int) -> void:
	for i in range(option_buttons.size()):
		var btn := option_buttons[i]
		if not btn.visible:
			continue
		if i == correct_idx:
			_apply_option_style(btn, COL_GREEN, Color.WHITE)
		else:
			_apply_option_style(btn, COL_CREAM, COL_MUTED)
	status_label.text = "Question complete. Correct answer highlighted."

func show_results(summary: String, players: Dictionary = {}) -> void:
	topic_picker_box.visible = false
	next_btn.visible = false
	question_badge_label.text = "FINAL"
	question_label.text = summary
	for btn in option_buttons:
		btn.visible = false
	for child in results_list.get_children():
		child.queue_free()

	var standings: Array[Dictionary] = []
	for pid in players:
		var p: Dictionary = players[pid]
		standings.append({
			"name": str(p.get("name", "Player")),
			"trivia": int(p.get("trivia_score", 0)),
			"total": int(p.get("score", 0))
		})
	standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["trivia"]) > int(b["trivia"])
	)

	if standings.is_empty():
		results_winner_label.text = "No scores recorded."
	else:
		results_winner_label.text = "Trivia Champion: %s (%d pts)" % [standings[0]["name"], standings[0]["trivia"]]
	for i in range(standings.size()):
		var row := Label.new()
		row.text = "#%d  %s   Trivia: %d pts   Total: %d pts" % [i + 1, standings[i]["name"], standings[i]["trivia"], standings[i]["total"]]
		row.add_theme_font_size_override("font_size", 15)
		row.add_theme_color_override("font_color", COL_CREAM_CARD)
		results_list.add_child(row)
	results_overlay.visible = true
