extends Node
class_name SketchAPI

signal sketch_ready(prompt_text: String, image: Image, source_label: String)

const CF_IMAGE_MODEL := "@cf/black-forest-labs/flux-1-schnell"
const REQUEST_TIMEOUT_SEC := 25.0

var _http: HTTPRequest
var _request_timer: Timer
var _pending_prompt := ""
var _request_serial := 0
var _request_in_flight := false
var _cf_account_id := ""
var _cf_api_token := ""

func _ready() -> void:
	_load_credentials()

	_http = HTTPRequest.new()
	_http.name = "SketchHTTPRequest"
	_http.timeout = REQUEST_TIMEOUT_SEC
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	_request_timer = Timer.new()
	_request_timer.name = "SketchRequestTimeout"
	_request_timer.one_shot = true
	_request_timer.wait_time = REQUEST_TIMEOUT_SEC + 2.0
	_request_timer.timeout.connect(_on_request_timeout)
	add_child(_request_timer)

func _load_credentials() -> void:
	var cfg_account := ""
	var cfg_token := ""

	var cfg := ConfigFile.new()
	var cfg_result := cfg.load("res://key.cfg")
	if cfg_result == OK:
		cfg_account = _config_first_non_empty(cfg, [
			["cloudflare", "account_id"],
			["cloudflare", "CF_ACCOUNT_ID"],
			["default", "CF_ACCOUNT_ID"]
		])
		cfg_token = _config_first_non_empty(cfg, [
			["cloudflare", "api_token"],
			["cloudflare", "ai_token"],
			["cloudflare", "CF_API_TOKEN"],
			["cloudflare", "CF_AI_TOKEN"],
			["default", "CF_API_TOKEN"],
			["default", "CF_AI_TOKEN"]
		])
	else:
		print("SketchAPI: res://key.cfg unavailable (error %d); using environment variables." % cfg_result)

	_cf_account_id = _first_non_empty([
		cfg_account,
		OS.get_environment("CF_ACCOUNT_ID")
	])
	_cf_api_token = _first_non_empty([
		cfg_token,
		OS.get_environment("CF_AI_TOKEN"),
		OS.get_environment("CF_API_TOKEN")
	])
	if _cf_account_id.is_empty():
		push_warning("SketchAPI: CF_ACCOUNT_ID is missing; image generation will use Word Prompt fallback.")
	if _cf_api_token.is_empty():
		push_warning("SketchAPI: CF_AI_TOKEN/CF_API_TOKEN is missing; image generation will use Word Prompt fallback.")
	if OS.has_feature("web") and not _cf_api_token.is_empty():
		push_warning("SketchAPI: direct Cloudflare calls from WebGL expose the token and may be blocked by CORS; use a server-side proxy for production.")

func _config_first_non_empty(cfg: ConfigFile, candidates: Array) -> String:
	for candidate in candidates:
		if candidate is Array and candidate.size() == 2:
			var value := str(cfg.get_value(str(candidate[0]), str(candidate[1]), ""))
			if not value.strip_edges().is_empty():
				return value.strip_edges()
	return ""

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
	_request_serial += 1
	var request_serial := _request_serial
	_request_in_flight = false
	_request_timer.stop()

	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()

	if _cf_account_id.is_empty() or _cf_api_token.is_empty():
		print("SketchAPI: request skipped because Cloudflare credentials are incomplete.")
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
		push_warning("SketchAPI: could not start Cloudflare request (error %d)." % err)
		_emit_word_fallback(clean)
		return

	_request_in_flight = true
	_request_timer.start()
	print("SketchAPI: requesting Cloudflare image for '%s' (request %d)." % [clean, request_serial])

func _on_request_timeout() -> void:
	if not _request_in_flight:
		return
	var prompt := _pending_prompt
	_request_in_flight = false
	_pending_prompt = ""
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()
	push_warning("SketchAPI: Cloudflare request timed out after %.1f seconds for '%s'." % [REQUEST_TIMEOUT_SEC, prompt])
	_emit_word_fallback(prompt)

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not _request_in_flight:
		print("SketchAPI: ignoring stale Cloudflare callback.")
		return
	var prompt: String = _pending_prompt
	_request_in_flight = false
	_request_timer.stop()
	if prompt.is_empty():
		return
	_pending_prompt = ""

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300 or body.is_empty():
		push_warning("SketchAPI: Cloudflare HTTP failure status=%d result=%d body=%s" % [response_code, result, body.get_string_from_utf8().left(500)])
		_emit_word_fallback(prompt)
		return

	var img := _decode_cloudflare_image(body)
	if img == null or img.is_empty():
		push_warning("SketchAPI: Cloudflare response did not contain a decodable image: %s" % body.get_string_from_utf8().left(500))
		_emit_word_fallback(prompt)
		return

	img.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	sketch_ready.emit(prompt, img, "Cartoon AI")

func _decode_cloudflare_image(body: PackedByteArray) -> Image:
	var direct_img := _load_image_from_buffer(body)
	if direct_img != null:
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

	var b64_img := _load_image_from_buffer(raw_bytes)
	if b64_img != null:
		return b64_img

	return null

func _load_image_from_buffer(raw_bytes: PackedByteArray) -> Image:
	# Select the decoder from the file signature to avoid PNG errors for JPEG data.
	if raw_bytes.size() >= 8 and raw_bytes[0] == 0x89 and raw_bytes[1] == 0x50 and raw_bytes[2] == 0x4E and raw_bytes[3] == 0x47:
		var png_img := Image.new()
		return png_img if png_img.load_png_from_buffer(raw_bytes) == OK else null
	if raw_bytes.size() >= 2 and raw_bytes[0] == 0xFF and raw_bytes[1] == 0xD8:
		var jpg_img := Image.new()
		return jpg_img if jpg_img.load_jpg_from_buffer(raw_bytes) == OK else null
	if raw_bytes.size() >= 12 and raw_bytes[0] == 0x52 and raw_bytes[1] == 0x49 and raw_bytes[2] == 0x46 and raw_bytes[3] == 0x46 and raw_bytes[8] == 0x57 and raw_bytes[9] == 0x45 and raw_bytes[10] == 0x42 and raw_bytes[11] == 0x50:
		var webp_img := Image.new()
		return webp_img if webp_img.load_webp_from_buffer(raw_bytes) == OK else null
	return null

func _emit_word_fallback(prompt: String) -> void:
	print("SketchAPI: using Word Prompt fallback for '%s'." % prompt)
	_request_in_flight = false
	_pending_prompt = ""
	_request_timer.stop()
	sketch_ready.emit(prompt, null, "Word Prompt")
