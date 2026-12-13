extends PanelContainer
class_name HighScoreModal

signal reset_scores_requested()

const COL_WOOD_DARK := Color("#3D2310")
const COL_CREAM_CARD := Color("#F7EEDB")
const COL_CREAM_SOFT := Color("#EFE0C4")
const COL_INK := Color("#23160D")
const COL_MUTED := Color("#6E5039")
const COL_CORAL := Color("#E25A3B")
const COL_GOLD := Color("#D99B26")
const COL_TEAL := Color("#1E8C7A")

var _winners_grid: GridContainer
var _standings_vbox: VBoxContainer
var _reset_btn: Button

func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", _make_box(Color(0.14, 0.08, 0.03, 0.96), 16, COL_GOLD, 2, 18, 14))
	_build_ui()

func _build_ui() -> void:
	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	add_child(root_vb)

	var top_bar := HBoxContainer.new()
	root_vb.add_child(top_bar)

	var title := Label.new()
	title.text = "Table High Scores & Game Winners"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", COL_GOLD)
	top_bar.add_child(title)

	var close_btn := _make_pill_button("Close", COL_CREAM_SOFT, COL_INK, 12)
	close_btn.pressed.connect(func(): visible = false)
	top_bar.add_child(close_btn)

	_winners_grid = GridContainer.new()
	_winners_grid.columns = 2
	_winners_grid.add_theme_constant_override("h_separation", 10)
	_winners_grid.add_theme_constant_override("v_separation", 10)
	root_vb.add_child(_winners_grid)

	var standings_cap := Label.new()
	standings_cap.text = "Full Standings (Grand Total | Trivia | Sketch | Word Scramble)"
	standings_cap.add_theme_font_size_override("font_size", 12)
	standings_cap.add_theme_color_override("font_color", COL_CREAM_SOFT)
	root_vb.add_child(standings_cap)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 140)
	root_vb.add_child(scroll)

	_standings_vbox = VBoxContainer.new()
	_standings_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_standings_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_standings_vbox)

	var bottom_row := HBoxContainer.new()
	bottom_row.alignment = BoxContainer.ALIGNMENT_END
	bottom_row.add_theme_constant_override("separation", 10)
	root_vb.add_child(bottom_row)

	_reset_btn = _make_pill_button("Reset All Scores", COL_CORAL, Color.WHITE, 12)
	_reset_btn.pressed.connect(func(): reset_scores_requested.emit())
	bottom_row.add_child(_reset_btn)

func refresh_scores(players: Dictionary, is_host: bool) -> void:
	if _reset_btn != null:
		_reset_btn.visible = is_host

	if _winners_grid == null or _standings_vbox == null:
		return

	for c in _winners_grid.get_children():
		c.queue_free()
	for c in _standings_vbox.get_children():
		c.queue_free()

	var list: Array[Dictionary] = []
	for pid in players:
		var p_var: Variant = players[pid]
		if typeof(p_var) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = p_var
		var t_s: int = int(p.get("trivia_score", 0))
		var s_s: int = int(p.get("sketch_score", 0))
		var w_s: int = int(p.get("word_score", 0))
		var g_s: int = maxi(int(p.get("score", 0)), t_s + s_s + w_s)
		list.append({
			"name": str(p.get("name", "Player")),
			"trivia_score": t_s,
			"sketch_score": s_s,
			"word_score": w_s,
			"score": g_s
		})

	if list.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Host or join a table to load scores."
		empty_lbl.add_theme_color_override("font_color", COL_CREAM_CARD)
		_standings_vbox.add_child(empty_lbl)
		return

	var trivia_win := _best_for_key(list, "trivia_score")
	var sketch_win := _best_for_key(list, "sketch_score")
	var word_win := _best_for_key(list, "word_score")
	var grand_win := _best_for_key(list, "score")

	_winners_grid.add_child(_make_winner_card("Trivia Winner", trivia_win, "trivia_score", COL_TEAL))
	_winners_grid.add_child(_make_winner_card("Sketch Winner", sketch_win, "sketch_score", COL_CORAL))
	_winners_grid.add_child(_make_winner_card("Word Scramble Winner", word_win, "word_score", COL_GOLD))
	_winners_grid.add_child(_make_winner_card("Grand Champion", grand_win, "score", Color("#F5B700")))

	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"])
	)

	for i in range(list.size()):
		var row: Dictionary = list[i]
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 8, COL_WOOD_DARK, 1, 12, 6))
		_standings_vbox.add_child(line)

		var lbl := Label.new()
		lbl.text = "#%d  %s  —  Total: %d pts   (Trivia: %d | Sketch: %d | Word: %d)" % [
			i + 1,
			str(row["name"]),
			int(row["score"]),
			int(row["trivia_score"]),
			int(row["sketch_score"]),
			int(row["word_score"])
		]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", COL_INK)
		line.add_child(lbl)

func _best_for_key(list: Array[Dictionary], key: String) -> Dictionary:
	var best: Dictionary = list[0]
	for item in list:
		if int(item.get(key, 0)) > int(best.get(key, 0)):
			best = item
	return best

func _make_winner_card(title_txt: String, winner: Dictionary, key: String, accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 10, accent, 2, 12, 8))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	card.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 12)
	t_lbl.add_theme_color_override("font_color", COL_MUTED)
	vb.add_child(t_lbl)

	var pts: int = int(winner.get(key, 0))
	var w_name: String = str(winner.get("name", "—")) if pts > 0 else "No winner yet"

	var n_lbl := Label.new()
	n_lbl.text = w_name
	n_lbl.add_theme_font_size_override("font_size", 16)
	n_lbl.add_theme_color_override("font_color", COL_INK)
	vb.add_child(n_lbl)

	var p_lbl := Label.new()
	p_lbl.text = "%d pts" % pts
	p_lbl.add_theme_font_size_override("font_size", 13)
	p_lbl.add_theme_color_override("font_color", accent.darkened(0.2))
	vb.add_child(p_lbl)

	return card

func _make_pill_button(txt: String, bg_col: Color, fg_col: Color, f_size: int) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.add_theme_font_size_override("font_size", f_size)
	btn.add_theme_color_override("font_color", fg_col)
	btn.add_theme_color_override("font_hover_color", fg_col)
	btn.add_theme_color_override("font_pressed_color", fg_col)
	btn.add_theme_stylebox_override("normal", _make_box(bg_col, 8, COL_WOOD_DARK, 1, 12, 6))
	btn.add_theme_stylebox_override("hover", _make_box(bg_col.lightened(0.08), 8, COL_WOOD_DARK, 2, 12, 6))
	btn.add_theme_stylebox_override("pressed", _make_box(bg_col.darkened(0.1), 8, COL_WOOD_DARK, 2, 12, 6))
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
