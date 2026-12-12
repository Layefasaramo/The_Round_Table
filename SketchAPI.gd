extends Node
class_name SketchAPI

signal sketch_ready(prompt_text: String, image: Image, source_label: String)

const CF_IMAGE_MODEL := "@cf/black-forest-labs/flux-1-schnell"
const REQUEST_TIMEOUT_SEC := 12.0

var _http: HTTPRequest
var _pending_prompt := ""
var _timeout_timer: SceneTreeTimer
var _cf_account_id := ""
var _cf_api_token := ""

func _ready() -> void:
	_load_credentials()

	_http = HTTPRequest.new()
	_http.name = "SketchHTTPRequest"
	_http.timeout = REQUEST_TIMEOUT_SEC
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

func _load_credentials() -> void:
	var env_map := _parse_key_value_file("res://key.cfg")

	_cf_account_id = _first_non_empty([
		OS.get_environment("CF_ACCOUNT_ID"),
		str(env_map.get("CF_ACCOUNT_ID", "")),
		str(env_map.get("account_id", ""))
	])
	_cf_api_token = _first_non_empty([
		OS.get_environment("CF_AI_TOKEN"),
		OS.get_environment("CF_API_TOKEN"),
		str(env_map.get("CF_AI_TOKEN", "")),
		str(env_map.get("CF_API_TOKEN", "")),
		str(env_map.get("api_token", ""))
	])

	for cfg_path in ["res://key.cfg", "res://secrets.cfg"]:
		if (_cf_account_id.is_empty() or _cf_api_token.is_empty()) and FileAccess.file_exists(cfg_path):
			var cfg := ConfigFile.new()
			if cfg.load(cfg_path) == OK:
				if _cf_account_id.is_empty():
					_cf_account_id = _first_non_empty([
						str(cfg.get_value("cloudflare", "account_id", "")),
						str(cfg.get_value("cloudflare", "CF_ACCOUNT_ID", ""))
					])
				if _cf_api_token.is_empty():
					_cf_api_token = _first_non_empty([
						str(cfg.get_value("cloudflare", "api_token", "")),
						str(cfg.get_value("cloudflare", "CF_AI_TOKEN", "")),
						str(cfg.get_value("cloudflare", "CF_API_TOKEN", ""))
					])

func _parse_key_value_file(res_path: String) -> Dictionary:
	var result := {}
	if not FileAccess.file_exists(res_path):
		return result

	var file := FileAccess.open(res_path, FileAccess.READ)
	if file == null:
		return result

	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#") or line.begins_with("["):
			continue
		if line.begins_with("export "):
			line = line.substr(7).strip_edges()
		var eq_idx := line.find("=")
		if eq_idx <= 0:
			continue
		var key := line.substr(0, eq_idx).strip_edges()
		var val := line.substr(eq_idx + 1).strip_edges()
		if val.length() >= 2 and ((val.begins_with("\"") and val.ends_with("\"")) or (val.begins_with("'") and val.ends_with("'"))):
			val = val.substr(1, val.length() - 2)
		result[key] = val

	file.close()
	return result

func _first_non_empty(candidates: Array[String]) -> String:
	for c in candidates:
		var trimmed := c.strip_edges()
		if not trimmed.is_empty() and not trimmed.begins_with("your_"):
			return trimmed
	return ""

func request_sketch(prompt_text: String) -> void:
	var clean: String = prompt_text.strip_edges()
	if clean.is_empty():
		clean = "tiger"
	_pending_prompt = clean

	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()

	if _cf_account_id.is_empty() or _cf_api_token.is_empty():
		_emit_word_fallback(clean)
		return

	var url: String = "https://api.cloudflare.com/client/v4/accounts/%s/ai/run/%s" % [_cf_account_id, CF_IMAGE_MODEL]
	var headers: PackedStringArray = PackedStringArray([
		"Authorization: Bearer %s" % _cf_api_token,
		"Content-Type: application/json"
	])
	var payload: Dictionary = {
		"prompt": "colorful cartoony illustration of %s, cute casual party game art style, centered on a solid warm light cream background (#FAF0DC), no text or labels" % clean
	}

	var err: int = _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		push_warning("SketchAPI request error: %d" % err)
		_emit_word_fallback(clean)
		return

	_timeout_timer = get_tree().create_timer(REQUEST_TIMEOUT_SEC + 1.0)
	_timeout_timer.timeout.connect(
		func():
			if _pending_prompt == clean and _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
				_http.cancel_request()
				_emit_word_fallback(clean)
	)

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var prompt: String = _pending_prompt
	if prompt.is_empty():
		return
	_pending_prompt = ""

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300 or body.is_empty():
		push_warning("SketchAPI HTTP %d (result=%d): %s" % [response_code, result, body.get_string_from_utf8().left(300)])
		_emit_word_fallback(prompt)
		return

	var img := _decode_cloudflare_image(body)
	if img == null or img.is_empty():
		push_warning("SketchAPI could not decode image from response: %s" % body.get_string_from_utf8().left(240))
		_emit_word_fallback(prompt)
		return

	img.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	sketch_ready.emit(prompt, img, "Cartoon AI")

func _decode_cloudflare_image(body: PackedByteArray) -> Image:
	var direct_img := Image.new()
	if direct_img.load_png_from_buffer(body) == OK or direct_img.load_jpg_from_buffer(body) == OK or direct_img.load_webp_from_buffer(body) == OK:
		return direct_img

	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return null

	var data: Dictionary = json.data
	var result_var: Variant = data.get("result", {})
	if typeof(result_var) != TYPE_DICTIONARY:
		return null

	var b64_str: String = str((result_var as Dictionary).get("image", ""))
	if b64_str.is_empty():
		return null

	var raw_bytes: PackedByteArray = Marshalls.base64_to_raw(b64_str)
	if raw_bytes.is_empty():
		return null

	var b64_img := Image.new()
	if b64_img.load_png_from_buffer(raw_bytes) == OK or b64_img.load_jpg_from_buffer(raw_bytes) == OK or b64_img.load_webp_from_buffer(raw_bytes) == OK:
		return b64_img

	return null

func _emit_word_fallback(prompt: String) -> void:
	_pending_prompt = ""
	sketch_ready.emit(prompt, null, "Word Prompt")
