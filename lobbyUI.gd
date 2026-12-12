extends Control
class_name LobbyUI

signal host_requested(player_name: String)
signal join_requested(player_name: String, target_ip: String)
signal copy_code_requested
signal game_selected(game_id: String)
signal start_game_requested(game_id: String)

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

var header_title_label: Label
var header_sub_label: Label
var room_ip_label: Label
var status_label: Label

var top_left_token: PanelContainer
var top_left_initial: Label
var top_right_token: PanelContainer
var top_right_initial: Label

var left_seats_vbox: VBoxContainer
var right_seats_vbox: VBoxContainer

var trivia_btn: Button
var sketch_btn: Button
var start_game_btn: Button
var join_seat_btn: Button
var host_btn: Button
var copy_btn: Button

var name_input: LineEdit
var ip_input: LineEdit

var selected_game := "trivia"

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh_mode_buttons()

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
	header_title_label.text = "A Round Table"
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

	# Top-left & top-right circular tokens seated on the upper table rim
	top_left_token = PanelContainer.new()
	top_left_token.add_theme_stylebox_override("panel", _make_box(COL_CORAL, 23, COL_WOOD_DARK, 3, 2, 2))
	_set_centered_box(top_left_token, 0.325, 0.175, 46, 46)
	stage.add_child(top_left_token)

	top_left_initial = Label.new()
	top_left_initial.text = "A"
	top_left_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_left_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_left_initial.add_theme_font_size_override("font_size", 18)
	top_left_initial.add_theme_color_override("font_color", Color.WHITE)
	top_left_token.add_child(top_left_initial)

	top_right_token = PanelContainer.new()
	top_right_token.add_theme_stylebox_override("panel", _make_box(COL_VIOLET, 23, COL_WOOD_DARK, 3, 2, 2))
	_set_centered_box(top_right_token, 0.675, 0.175, 46, 46)
	stage.add_child(top_right_token)

	top_right_initial = Label.new()
	top_right_initial.text = "T"
	top_right_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_right_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_right_initial.add_theme_font_size_override("font_size", 18)
	top_right_initial.add_theme_color_override("font_color", Color.WHITE)
	top_right_token.add_child(top_right_initial)

	# Game Modes balanced inside the upper cream crescent
	trivia_btn = Button.new()
	trivia_btn.text = "Trivia"
	trivia_btn.add_theme_font_size_override("font_size", 13)
	trivia_btn.pressed.connect(
		func():
			set_selected_game("trivia")
			game_selected.emit("trivia")
	)
	_set_centered_box(trivia_btn, 0.415, 0.305, 86, 36)
	stage.add_child(trivia_btn)

	sketch_btn = Button.new()
	sketch_btn.text = "Sketch"
	sketch_btn.add_theme_font_size_override("font_size", 13)
	sketch_btn.pressed.connect(
		func():
			set_selected_game("sketch")
			game_selected.emit("sketch")
	)
	_set_centered_box(sketch_btn, 0.585, 0.305, 86, 36)
	stage.add_child(sketch_btn)

	# Center "Start game" medallion button dead-center on the compass dial
	start_game_btn = Button.new()
	start_game_btn.text = "Start\ngame"
	start_game_btn.add_theme_font_size_override("font_size", 14)
	start_game_btn.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 37, COL_WOOD_DARK, 3, 4, 4))
	start_game_btn.add_theme_stylebox_override("hover", _make_box(COL_CORAL, 37, COL_WOOD_DARK, 3, 4, 4))
	start_game_btn.add_theme_stylebox_override("disabled", _make_box(COL_CREAM, 37, COL_MUTED, 2, 4, 4))
	start_game_btn.add_theme_color_override("font_color", COL_INK)
	start_game_btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	start_game_btn.pressed.connect(func(): start_game_requested.emit(selected_game))
	_set_centered_box(start_game_btn, 0.50, 0.50, 74, 74)
	stage.add_child(start_game_btn)

	# Moved down to sit above the lower 1..10 dial without crowding the center medallion
	var rules_box := VBoxContainer.new()
	rules_box.alignment = BoxContainer.ALIGNMENT_CENTER
	rules_box.add_theme_constant_override("separation", 2)
	_set_centered_box(rules_box, 0.50, 0.73, 175, 48)
	stage.add_child(rules_box)

	var rules_lbl := Label.new()
	rules_lbl.text = "10 Questions"
	rules_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rules_lbl.add_theme_font_size_override("font_size", 12)
	rules_lbl.add_theme_color_override("font_color", COL_CREAM_CARD)
	rules_box.add_child(rules_lbl)

	var ip_row := HBoxContainer.new()
	ip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ip_row.add_theme_constant_override("separation", 5)
	rules_box.add_child(ip_row)

	room_ip_label = Label.new()
	room_ip_label.text = "127.0.0.1"
	room_ip_label.add_theme_font_size_override("font_size", 12)
	room_ip_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	ip_row.add_child(room_ip_label)

	copy_btn = Button.new()
	copy_btn.text = "Copy"
	copy_btn.add_theme_font_size_override("font_size", 11)
	copy_btn.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 8, COL_WOOD_DARK, 1, 7, 2))
	copy_btn.add_theme_stylebox_override("hover", _make_box(COL_GOLD, 8, COL_WOOD_DARK, 1, 7, 2))
	copy_btn.add_theme_color_override("font_color", COL_INK)
	copy_btn.pressed.connect(func(): copy_code_requested.emit())
	ip_row.add_child(copy_btn)

	# --- LEFT & RIGHT PLAYER SEAT CARDS ---
	left_seats_vbox = VBoxContainer.new()
	left_seats_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	left_seats_vbox.add_theme_constant_override("separation", 14)
	_set_rect_anchors(left_seats_vbox, 0.14, 0.25, 0.28, 0.80)
	root.add_child(left_seats_vbox)

	right_seats_vbox = VBoxContainer.new()
	right_seats_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	right_seats_vbox.add_theme_constant_override("separation", 14)
	_set_rect_anchors(right_seats_vbox, 0.72, 0.25, 0.86, 0.80)
	root.add_child(right_seats_vbox)

	# --- BOTTOM HOST / JOIN BAR ---
	var seat_bar := PanelContainer.new()
	seat_bar.add_theme_stylebox_override("panel", _make_box(COL_CREAM, 14, COL_WOOD_DARK, 2, 12, 6))
	_set_rect_anchors(seat_bar, 0.14, 0.87, 0.86, 0.945)
	root.add_child(seat_bar)

	var bar_hbox := HBoxContainer.new()
	bar_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_hbox.add_theme_constant_override("separation", 8)
	seat_bar.add_child(bar_hbox)

	name_input = LineEdit.new()
	name_input.placeholder_text = "Your name"
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_input.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 8, COL_WOOD_DARK, 1, 10, 4))
	name_input.add_theme_color_override("font_color", COL_INK)
	bar_hbox.add_child(name_input)

	ip_input = LineEdit.new()
	ip_input.placeholder_text = "Host IP"
	ip_input.text = "127.0.0.1"
	ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_input.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 8, COL_WOOD_DARK, 1, 10, 4))
	ip_input.add_theme_color_override("font_color", COL_INK)
	bar_hbox.add_child(ip_input)

	host_btn = Button.new()
	host_btn.text = "Host Table"
	host_btn.custom_minimum_size = Vector2(102, 32)
	host_btn.add_theme_stylebox_override("normal", _make_box(COL_GOLD, 10, COL_WOOD_DARK, 2, 10, 3))
	host_btn.add_theme_stylebox_override("hover", _make_box(COL_GOLD.lightened(0.12), 10, COL_WOOD_DARK, 2, 10, 3))
	host_btn.add_theme_color_override("font_color", COL_INK)
	host_btn.pressed.connect(func(): host_requested.emit(name_input.text.strip_edges()))
	bar_hbox.add_child(host_btn)

	join_seat_btn = Button.new()
	join_seat_btn.text = "Join Seat"
	join_seat_btn.custom_minimum_size = Vector2(102, 32)
	join_seat_btn.add_theme_stylebox_override("normal", _make_box(COL_TEAL, 10, COL_WOOD_DARK, 2, 10, 3))
	join_seat_btn.add_theme_stylebox_override("hover", _make_box(COL_TEAL.lightened(0.12), 10, COL_WOOD_DARK, 2, 10, 3))
	join_seat_btn.add_theme_color_override("font_color", Color.WHITE)
	join_seat_btn.pressed.connect(func(): join_requested.emit(name_input.text.strip_edges(), ip_input.text.strip_edges()))
	bar_hbox.add_child(join_seat_btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override("font_color", COL_CREAM)
	_set_rect_anchors(status_label, 0.14, 0.95, 0.86, 0.99)
	root.add_child(status_label)

func _refresh_mode_buttons() -> void:
	if trivia_btn != null:
		var sel := (selected_game == "trivia")
		trivia_btn.add_theme_stylebox_override("normal", _make_box(COL_CORAL if sel else COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 10, 5))
		trivia_btn.add_theme_color_override("font_color", Color.WHITE if sel else COL_INK)
	if sketch_btn != null:
		var sel := (selected_game == "sketch")
		sketch_btn.add_theme_stylebox_override("normal", _make_box(COL_TEAL if sel else COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 10, 5))
		sketch_btn.add_theme_color_override("font_color", Color.WHITE if sel else COL_INK)

func _make_seat_card(player_name: String, badge_text: String, token_color: Color, is_host: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(106, 96)
	card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 8, 8))

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	var token := PanelContainer.new()
	token.custom_minimum_size = Vector2(36, 36)
	token.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	token.add_theme_stylebox_override("panel", _make_box(token_color, 18, COL_WOOD_DARK, 2, 4, 4))
	vbox.add_child(token)

	var init_lbl := Label.new()
	var clean := player_name.strip_edges()
	init_lbl.text = clean.left(1).to_upper() if not clean.is_empty() else "?"
	init_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	init_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	init_lbl.add_theme_font_size_override("font_size", 16)
	init_lbl.add_theme_color_override("font_color", Color.WHITE)
	token.add_child(init_lbl)

	var name_lbl := Label.new()
	name_lbl.text = clean if not clean.is_empty() else "Open Seat"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", COL_INK)
	vbox.add_child(name_lbl)

	var role_lbl := Label.new()
	role_lbl.text = badge_text
	role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_lbl.add_theme_font_size_override("font_size", 12)
	role_lbl.add_theme_color_override("font_color", COL_GREEN if is_host else COL_MUTED)
	vbox.add_child(role_lbl)

	return card

# --- PUBLIC API FOR lobby.gd ---

func set_selected_game(game_id: String) -> void:
	selected_game = game_id
	_refresh_mode_buttons()

func set_room_info(ip_text: String, _hint_text: String = "") -> void:
	room_ip_label.text = ip_text

func set_connection_state(connected: bool, is_host: bool) -> void:
	start_game_btn.visible = (not connected) or is_host
	start_game_btn.disabled = not (connected and is_host)
	if host_btn != null:
		host_btn.disabled = connected
	if join_seat_btn != null:
		join_seat_btn.disabled = connected
	if not connected:
		header_sub_label.text = "Gather 'round the digital table."
	elif is_host:
		header_sub_label.text = "You are hosting the table."
	else:
		header_sub_label.text = "Seated at the table — waiting for host."
func set_status(message: String) -> void:
	status_label.text = message

func update_players(players: Dictionary, host_id: int = 1) -> void:
	for child in left_seats_vbox.get_children():
		child.queue_free()
	for child in right_seats_vbox.get_children():
		child.queue_free()

	var palette := [COL_CORAL, COL_VIOLET, COL_TEAL, COL_GOLD]
	var idx := 0
	var initials: Array[String] = []

	for id in players:
		var p: Dictionary = players[id]
		var pid := int(id)
		var is_host := (pid == host_id or pid == 1)
		var p_name := str(p.get("name", "Player")).strip_edges()
		var initial := p_name.left(1).to_upper() if not p_name.is_empty() else "P"
		initials.append(initial)
		var col: Color = palette[idx % palette.size()]
		var seat := _make_seat_card(p_name, "Host" if is_host else "Ready", col, is_host)

		if idx % 2 == 0:
			left_seats_vbox.add_child(seat)
		else:
			right_seats_vbox.add_child(seat)
		idx += 1

	top_left_initial.text = initials[0] if initials.size() > 0 else "A"
	top_right_initial.text = initials[1] if initials.size() > 1 else "T"

	if players.is_empty():
		left_seats_vbox.add_child(_make_seat_card("Seat 1", "Host", COL_CORAL, true))
		right_seats_vbox.add_child(_make_seat_card("Seat 2", "Open", COL_TEAL, false))
func reset_lobby(local_ip: String = "127.0.0.1") -> void:
	selected_game = "trivia"
	_refresh_mode_buttons()

	if name_input != null:
		name_input.text = ""
	if ip_input != null:
		ip_input.text = local_ip

	set_room_info(local_ip, "")
	set_status("")
	set_connection_state(false, false)

	if host_btn != null:
		host_btn.disabled = false
	if join_seat_btn != null:
		join_seat_btn.disabled = false

	update_players({}, 1)
