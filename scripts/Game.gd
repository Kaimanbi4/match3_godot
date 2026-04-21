extends Control

const SIZE := 5
const MAX_MOVES := 20
const TILE_SIZE := 92.0
const TILE_GAP := 8.0
const GEMS := ["ruby", "emerald", "topaz", "amethyst", "sapphire"]
const LEADERBOARD_PATH := "user://leaderboard.cfg"

@onready var score_label: Label = $MarginContainer/RootVBox/StatsHBox/ScoreLabel
@onready var best_score_label: Label = $MarginContainer/RootVBox/StatsHBox/BestScoreLabel
@onready var moves_label: Label = $MarginContainer/RootVBox/StatsHBox/MovesLabel
@onready var board_area: Control = $MarginContainer/RootVBox/BoardPanel/BoardCenter/BoardArea
@onready var message_label: Label = $MarginContainer/RootVBox/MessageLabel
@onready var restart_button: Button = $MarginContainer/RootVBox/ButtonsHBox/RestartButton
@onready var exit_button: Button = $MarginContainer/RootVBox/ButtonsHBox/ExitButton
@onready var leaderboard_label: RichTextLabel = $MarginContainer/RootVBox/LeaderboardLabel
@onready var name_dialog: ConfirmationDialog = $NameDialog
@onready var name_input: LineEdit = $NameDialog/NameInput

var board: Array = []
var tile_buttons: Array[Array] = []
var selected: Vector2i = Vector2i(-1, -1)
var score: int = 0
var best_score: int = 0
var moves_left: int = MAX_MOVES
var input_locked: bool = false
var game_finished: bool = false
var player_name: String = "Игрок"
var leaderboard: Array = []


func _ready() -> void:
	randomize()
	restart_button.pressed.connect(_on_restart_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	leaderboard = _read_leaderboard()
	player_name = await _request_player_name()
	best_score = _get_player_best_score(player_name)
	_create_tile_buttons()
	_restart_game()


func _request_player_name() -> String:
	name_dialog.popup_centered(Vector2i(360, 120))
	name_input.grab_focus()
	await name_dialog.confirmed
	var normalized: String = name_input.text.strip_edges()
	if normalized.is_empty():
		return "Игрок"
	return normalized.substr(0, mini(18, normalized.length()))


func _create_tile_buttons() -> void:
	tile_buttons.clear()
	board_area.custom_minimum_size = Vector2(_board_pixels(), _board_pixels())
	board_area.size = board_area.custom_minimum_size
	_create_board_backplates()
	for row in range(SIZE):
		var row_buttons: Array = []
		for col in range(SIZE):
			var tile: GemTile = GemTile.new()
			tile.custom_minimum_size = Vector2(TILE_SIZE, TILE_SIZE)
			tile.size = tile.custom_minimum_size
			tile.position = _cell_position(row, col)
			tile.z_index = 5
			tile.pressed.connect(_on_tile_pressed.bind(row, col))
			board_area.add_child(tile)
			row_buttons.append(tile)
		tile_buttons.append(row_buttons)


func _on_tile_pressed(row: int, col: int) -> void:
	if input_locked or moves_left <= 0:
		return

	var current: Vector2i = Vector2i(row, col)
	if selected.x == -1:
		selected = current
		_set_message("Выбрана плитка. Теперь выберите соседнюю.")
		_render_board()
		return

	if selected == current:
		selected = Vector2i(-1, -1)
		_set_message("Выбор отменен.")
		_render_board()
		return

	if not _neighbors(selected, current):
		selected = current
		_set_message("Нужно выбрать соседнюю плитку.")
		_render_board()
		return

	await _commit_turn(current)


func _commit_turn(current: Vector2i) -> void:
	input_locked = true
	_swap_tiles(selected, current)
	_render_board()
	await _delay(0.15)

	var matched: Dictionary = _find_matches()
	if matched.is_empty():
		_swap_tiles(selected, current)
		selected = Vector2i(-1, -1)
		input_locked = false
		_set_message("Совпадений нет. Ход не засчитан.")
		_render_board()
		return

	moves_left -= 1
	selected = Vector2i(-1, -1)
	await _clear_matches_animated(matched)
	await _collapse_board_animated()
	await _resolve_cascades()

	if moves_left <= 0:
		game_finished = true
		_set_message("Игра окончена! Итоговые очки: %d. Нажмите \"Новая игра\"." % score)
	else:
		if not _has_any_valid_move():
			var shuffled: bool = _shuffle_existing_tiles_until_playable()
			if shuffled:
				_set_message("Ходов больше нет - плитки перемешаны. Продолжаем!")
			else:
				_set_message("Не удалось найти удачную перестановку. Нажмите \"Новая игра\".")
		else:
			_set_message("Отлично! Сделайте следующий ход.")

	input_locked = false
	_render_board()


func _on_restart_pressed() -> void:
	_restart_game()


func _on_exit_pressed() -> void:
	if not game_finished and score > 0:
		_upsert_player_result(player_name, score)
	game_finished = true
	input_locked = true
	_set_message("Игра завершена. Закройте окно игры.")
	_render_board()


func _restart_game() -> void:
	score = 0
	moves_left = MAX_MOVES
	selected = Vector2i(-1, -1)
	input_locked = false
	game_finished = false
	_create_board_without_matches()
	_set_message("%s, игра началась! У вас %d ходов." % [player_name, MAX_MOVES])
	_render_board()


func _set_message(text: String) -> void:
	message_label.text = text


func _update_stats() -> void:
	score_label.text = "Очки: %d" % score
	best_score_label.text = "Лучший: %d" % best_score
	moves_label.text = "Ходы: %d" % moves_left
	_render_leaderboard()


func _render_leaderboard() -> void:
	if leaderboard.is_empty():
		leaderboard_label.text = "Пока нет результатов."
		return

	var lines: PackedStringArray = PackedStringArray()
	for i in range(leaderboard.size()):
		var entry: Dictionary = leaderboard[i]
		lines.append("%d. %s - %d" % [i + 1, entry.get("name", "Игрок"), int(entry.get("score", 0))])
	leaderboard_label.text = "\n".join(lines)


func _render_board() -> void:
	for row in range(SIZE):
		for col in range(SIZE):
			var tile: GemTile = tile_buttons[row][col]
			var gem_value: Variant = board[row][col]
			var gem_name: String = ""
			if gem_value is String:
				gem_name = gem_value
			tile.gem_type = gem_name
			tile.disabled = input_locked or moves_left <= 0
			tile.is_selected = selected == Vector2i(row, col)
			tile.position = _cell_position(row, col)
			tile.modulate = Color.WHITE
			tile.scale = Vector2.ONE
	_update_stats()


func _random_gem() -> String:
	return GEMS[randi() % GEMS.size()]


func _neighbors(a: Vector2i, b: Vector2i) -> bool:
	return abs(a.x - b.x) + abs(a.y - b.y) == 1


func _swap_tiles(a: Vector2i, b: Vector2i) -> void:
	var temp: String = board[a.x][a.y]
	board[a.x][a.y] = board[b.x][b.y]
	board[b.x][b.y] = temp


func _find_matches() -> Dictionary:
	var matched: Dictionary = {}

	for row in range(SIZE):
		var streak_start := 0
		for col in range(1, SIZE + 1):
			var same_color: bool = col < SIZE and board[row][col] == board[row][streak_start]
			if not same_color:
				var streak_len := col - streak_start
				if board[row][streak_start] != null and streak_len >= 3:
					for c in range(streak_start, col):
						matched["%d-%d" % [row, c]] = true
				streak_start = col

	for col in range(SIZE):
		var streak_start_v := 0
		for row in range(1, SIZE + 1):
			var same_color_v: bool = row < SIZE and board[row][col] == board[streak_start_v][col]
			if not same_color_v:
				var streak_len_v := row - streak_start_v
				if board[streak_start_v][col] != null and streak_len_v >= 3:
					for r in range(streak_start_v, row):
						matched["%d-%d" % [r, col]] = true
				streak_start_v = row

	return matched


func _clear_matches(matched: Dictionary) -> void:
	for key in matched.keys():
		var parts := String(key).split("-")
		var r := int(parts[0])
		var c := int(parts[1])
		board[r][c] = null

	score += matched.size() * 10
	if score > best_score:
		best_score = score
	_upsert_player_result(player_name, score)


func _clear_matches_animated(matched: Dictionary) -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	for key in matched.keys():
		var parts := String(key).split("-")
		var r := int(parts[0])
		var c := int(parts[1])
		var tile: GemTile = tile_buttons[r][c]
		tween.tween_property(tile, "modulate:a", 0.0, 0.15)
		tween.tween_property(tile, "scale", Vector2(0.6, 0.6), 0.15)
	await tween.finished
	_clear_matches(matched)
	for key in matched.keys():
		var parts := String(key).split("-")
		var r := int(parts[0])
		var c := int(parts[1])
		var tile: GemTile = tile_buttons[r][c]
		tile.modulate = Color.WHITE
		tile.scale = Vector2.ONE


func _collapse_board() -> void:
	for col in range(SIZE):
		var write_row := SIZE - 1
		for row in range(SIZE - 1, -1, -1):
			if board[row][col] != null:
				board[write_row][col] = board[row][col]
				if write_row != row:
					board[row][col] = null
				write_row -= 1
		while write_row >= 0:
			board[write_row][col] = _random_gem()
			write_row -= 1


func _collapse_board_animated() -> void:
	var new_board: Array = []
	for row in range(SIZE):
		var new_row: Array = []
		for _col in range(SIZE):
			new_row.append(null)
		new_board.append(new_row)

	var tween := create_tween()
	tween.set_parallel(true)
	for col in range(SIZE):
		var write_row := SIZE - 1
		var spawned := 0
		for row in range(SIZE - 1, -1, -1):
			var gem = board[row][col]
			if gem != null:
				new_board[write_row][col] = gem
				var tile_existing: GemTile = tile_buttons[write_row][col]
				tile_existing.gem_type = str(gem)
				tile_existing.position = _cell_position(row, col)
				tween.tween_property(tile_existing, "position", _cell_position(write_row, col), 0.18)
				write_row -= 1
		while write_row >= 0:
			spawned += 1
			var new_gem := _random_gem()
			new_board[write_row][col] = new_gem
			var tile_new: GemTile = tile_buttons[write_row][col]
			tile_new.gem_type = new_gem
			tile_new.position = _cell_position(-spawned, col)
			tween.tween_property(tile_new, "position", _cell_position(write_row, col), 0.22)
			write_row -= 1

	board = new_board
	await tween.finished
	for row in range(SIZE):
		for col in range(SIZE):
			var tile: GemTile = tile_buttons[row][col]
			tile.position = _cell_position(row, col)


func _has_any_valid_move() -> bool:
	for row in range(SIZE):
		for col in range(SIZE):
			var current: Vector2i = Vector2i(row, col)
			var candidates: Array = [Vector2i(row, col + 1), Vector2i(row + 1, col)]
			for next in candidates:
				if next.x >= SIZE or next.y >= SIZE:
					continue
				_swap_tiles(current, next)
				var creates_match: bool = not _find_matches().is_empty()
				_swap_tiles(current, next)
				if creates_match:
					return true
	return false


func _write_flat_to_board(flat: Array) -> void:
	for i in range(flat.size()):
		var row: int = int(i / SIZE)
		var col: int = i % SIZE
		board[row][col] = flat[i]


func _shuffle_array(items: Array) -> Array:
	var copy: Array = items.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j := randi() % (i + 1)
		var temp = copy[i]
		copy[i] = copy[j]
		copy[j] = temp
	return copy


func _shuffle_existing_tiles_until_playable(max_attempts: int = 1200) -> bool:
	var pool: Array = []
	for row in board:
		pool.append_array(row)

	for _attempt in range(max_attempts):
		var shuffled := _shuffle_array(pool)
		_write_flat_to_board(shuffled)
		if _find_matches().is_empty() and _has_any_valid_move():
			return true
	return false


func _rebuild_board_with_valid_moves() -> void:
	while true:
		board.clear()
		for row in range(SIZE):
			var row_values: Array = []
			for _col in range(SIZE):
				row_values.append(_random_gem())
			board.append(row_values)

		while true:
			var matches := _find_matches()
			if matches.is_empty():
				break
			for key in matches.keys():
				var parts := String(key).split("-")
				var r := int(parts[0])
				var c := int(parts[1])
				board[r][c] = _random_gem()

		if _has_any_valid_move():
			return


func _create_board_without_matches() -> void:
	_rebuild_board_with_valid_moves()


func _resolve_cascades() -> void:
	while true:
		var matched := _find_matches()
		if matched.is_empty():
			break
		await _clear_matches_animated(matched)
		await _collapse_board_animated()
		_render_board()


func _delay(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _read_leaderboard() -> Array:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(LEADERBOARD_PATH) != OK:
		return []

	var raw: Variant = cfg.get_value("leaderboard", "entries", [])
	if not (raw is Array):
		return []

	var parsed: Array = []
	for entry in raw:
		if entry is Dictionary and entry.has("name") and entry.has("score"):
			var player_id := str(entry["name"])
			var points := maxi(0, int(entry["score"]))
			parsed.append({"name": player_id, "score": points})

	parsed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	if parsed.size() > 10:
		parsed.resize(10)
	return parsed


func _save_leaderboard() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("leaderboard", "entries", leaderboard)
	cfg.save(LEADERBOARD_PATH)


func _get_player_best_score(player_id: String) -> int:
	for entry in leaderboard:
		if entry.get("name", "") == player_id:
			return int(entry.get("score", 0))
	return 0


func _upsert_player_result(player_id: String, result_score: int) -> void:
	var existing_index := -1
	for i in range(leaderboard.size()):
		if leaderboard[i].get("name", "") == player_id:
			existing_index = i
			break

	if existing_index >= 0:
		leaderboard[existing_index]["score"] = maxi(int(leaderboard[existing_index]["score"]), result_score)
	else:
		leaderboard.append({"name": player_id, "score": result_score})

	leaderboard.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	if leaderboard.size() > 10:
		leaderboard.resize(10)
	best_score = _get_player_best_score(player_id)
	_save_leaderboard()


func _cell_position(row: int, col: int) -> Vector2:
	return Vector2(col * (TILE_SIZE + TILE_GAP), row * (TILE_SIZE + TILE_GAP))


func _board_pixels() -> float:
	return SIZE * TILE_SIZE + (SIZE - 1) * TILE_GAP


func _create_board_backplates() -> void:
	for row in range(SIZE):
		for col in range(SIZE):
			var plate := ColorRect.new()
			plate.color = Color(0.80, 0.90, 0.98, 1.0)
			plate.custom_minimum_size = Vector2(TILE_SIZE, TILE_SIZE)
			plate.size = plate.custom_minimum_size
			plate.position = _cell_position(row, col)
			plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
			plate.z_index = 0
			board_area.add_child(plate)
