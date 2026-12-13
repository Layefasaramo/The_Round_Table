extends Node
class_name TriviaQuestionAPI

signal questions_loaded(questions: Array)

const TRIVIA_API_BASE := "https://the-trivia-api.com/v2/questions?limit=15&difficulties=easy,medium"

const TOPIC_QUERY_MAP := {
	"pop culture": "&categories=film_and_tv,music,society_and_culture",
	"science": "&categories=science",
	"history": "&categories=history",
	"sports": "&categories=sport_and_leisure",
	"food & drinks": "&categories=food_and_drink",
	"music": "&categories=music",
	"movies & tv": "&categories=film_and_tv",
	"tech & science": "&categories=science",
}

var http_request: HTTPRequest
var question_count: int = 10
var fallback_questions: Array = []

func _ready() -> void:
	http_request = HTTPRequest.new()
	http_request.name = "TriviaHTTP"
	add_child(http_request)
	http_request.timeout = 8.0
	http_request.request_completed.connect(_on_request_completed)
	_create_fallback_questions()

func fetch_questions(topic: String, amount: int = 10) -> void:
	question_count = clampi(amount, 1, 20)
	var clean_topic := topic.strip_edges()
	var url := TRIVIA_API_BASE

	var lower := clean_topic.to_lower()
	if TOPIC_QUERY_MAP.has(lower):
		url += str(TOPIC_QUERY_MAP[lower])
	elif not clean_topic.is_empty() and lower != "pop culture":
		url += "&categories=general_knowledge"

	var err := http_request.request(url)
	if err != OK:
		_emit_fallback()

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_emit_fallback()
		return

	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		_emit_fallback()
		return

	var data = json.data
	if typeof(data) != TYPE_ARRAY:
		_emit_fallback()
		return

	var parsed: Array = []
	for item in data:
		if typeof(item) != TYPE_DICTIONARY:
			continue

		var q_raw = item.get("question", "")
		var q_str := str(q_raw.get("text", "") if typeof(q_raw) == TYPE_DICTIONARY else q_raw).strip_edges()
		var correct_str := str(item.get("correctAnswer", "")).strip_edges()
		var incorrect_raw: Array = item.get("incorrectAnswers", [])

		if q_str.is_empty() or correct_str.is_empty() or incorrect_raw.size() < 3:
			continue

		var choices: Array = [correct_str]
		for inc in incorrect_raw.slice(0, 3):
			var inc_str := str(inc).strip_edges()
			if not inc_str.is_empty() and inc_str not in choices:
				choices.append(inc_str)

		if choices.size() < 4:
			continue

		choices.shuffle()
		var ans_idx := choices.find(correct_str)
		if ans_idx == -1:
			continue

		parsed.append({
			"q": q_str,
			"options": choices,
			"answer": ans_idx
		})

		if parsed.size() >= question_count:
			break

	if parsed.size() < question_count:
		var fb_pool := fallback_questions.duplicate(true)
		fb_pool.shuffle()
		for fb in fb_pool:
			if parsed.size() >= question_count:
				break
			parsed.append(fb)

	questions_loaded.emit(parsed)

func _emit_fallback() -> void:
	var copy := fallback_questions.duplicate(true)
	copy.shuffle()
	questions_loaded.emit(copy.slice(0, mini(question_count, copy.size())))

func _create_fallback_questions() -> void:
	fallback_questions = [
		{"q": "Which fast-food chain is famous for its Frosty dessert?", "options": ["Wendy's", "KFC", "Subway", "Taco Bell"], "answer": 0},
		{"q": "What main ingredient is traditionally used to make guacamole?", "options": ["Avocado", "Cucumber", "Green apple", "Zucchini"], "answer": 0},
		{"q": "Which social platform is known for short-form vertical videos and trending sounds?", "options": ["TikTok", "LinkedIn", "Pinterest", "Tumblr"], "answer": 0},
		{"q": "What does 'POV' stand for in internet memes and captions?", "options": ["Point of View", "Piece of Value", "Player on Victory", "Post over Video"], "answer": 0},
		{"q": "Which cheese is traditionally used on a classic Margherita pizza?", "options": ["Mozzarella", "Cheddar", "Brie", "Swiss"], "answer": 0},
		{"q": "In gaming and streaming, what does 'AFK' mean?", "options": ["Away From Keyboard", "Always First Kill", "All Friends Known", "Action For Keeps"], "answer": 0},
		{"q": "Which popular drink is made from brewed tea leaves, milk, and chewy tapioca pearls?", "options": ["Bubble tea", "Espresso tonic", "Matcha latte", "Root beer float"], "answer": 0},
		{"q": "What is the main ingredient in traditional hummus?", "options": ["Chickpeas", "Black beans", "Lentils", "Kidney beans"], "answer": 0},
		{"q": "Which video game features building, battle royale rounds, and live concerts?", "options": ["Fortnite", "Tetris", "Pong", "Minesweeper"], "answer": 0},
		{"q": "What spicy condiment is fermented from chili peppers, vinegar, and salt?", "options": ["Hot sauce", "Maple syrup", "Tahini", "Wasabi paste"], "answer": 0}
	]
