extends Node

signal state_updated
signal server_status_changed(is_online: bool, status_text: String)
signal toast_requested(message: String, is_error: bool)

const SAVE_PATH := "user://offline_save.json"
const DEFAULT_SERVER_URL := "http://127.0.0.1:8080"

var server_url: String = DEFAULT_SERVER_URL
var server_online: bool = false
var server_status_label: String = "CHECKING..."

var heroes: Array = []
var skins: Array = []
var items: Array = []
var emblems: Array = []
var spells: Array = []

var hero_by_id: Dictionary = {}
var skin_by_id: Dictionary = {}
var item_by_id: Dictionary = {}
var emblem_by_id: Dictionary = {}
var spell_by_id: Dictionary = {}

var profile: Dictionary = {}
var owned_heroes: Array = []
var owned_skins: Array = []
var preparations: Dictionary = {}
var match_history: Array = []
var daily_quest_claimed_date: String = ""

var _bootstrap_req: HTTPRequest = null


func _ready() -> void:
	_load_static_catalog()
	_load_local_save()
	sync_with_server()


func _load_static_catalog() -> void:
	heroes = _read_json_array("res://data/heroes.json")
	skins = _read_json_array("res://data/skins.json")
	items = _read_json_array("res://data/items.json")
	emblems = _read_json_array("res://data/emblems.json")
	spells = _read_json_array("res://data/spells.json")

	hero_by_id.clear()
	for h in heroes:
		hero_by_id[str(h.get("id", ""))] = h
	skin_by_id.clear()
	for s in skins:
		skin_by_id[str(s.get("id", ""))] = s
	item_by_id.clear()
	for it in items:
		item_by_id[str(it.get("id", ""))] = it
	emblem_by_id.clear()
	for emb in emblems:
		emblem_by_id[str(emb.get("id", ""))] = emb
	spell_by_id.clear()
	for sp in spells:
		spell_by_id[str(sp.get("id", ""))] = sp


func _read_json_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		push_warning("Missing catalog file: " + path)
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		return parsed
	return []


func _seed_default_state() -> void:
	profile = {
		"id": 1,
		"nickname": "TYR",
		"level": 1,
		"xp": 0,
		"rank_tier": "Offline Legend",
		"avatar_id": "avatar_crimson",
		"frame_id": "frame_gold",
		"bp": 32000,
		"tickets": 500,
		"diamonds": 1000,
		"showcase_hero_id": "kael",
		"showcase_skin_id": "kael_classic"
	}
	owned_heroes = []
	for h in heroes:
		if bool(h.get("owned_default", false)):
			owned_heroes.append(str(h["id"]))
	owned_skins = []
	for s in skins:
		if bool(s.get("owned_default", false)):
			owned_skins.append(str(s["id"]))
	preparations = {}
	for h in heroes:
		_ensure_prep_for_hero(h)
	match_history = []
	daily_quest_claimed_date = ""


func _ensure_prep_for_hero(h: Dictionary) -> void:
	var hid := str(h.get("id", ""))
	if hid.is_empty():
		return
	if preparations.has(hid):
		return
	var emb_id := str(h.get("default_emblem", "common"))
	var emb: Dictionary = emblem_by_id.get(emb_id, {})
	var talents: Dictionary = emb.get("talents", {})
	var t1_arr: Array = talents.get("tier1", [])
	var t2_arr: Array = talents.get("tier2", [])
	var t3_arr: Array = talents.get("tier3", [])
	var def_build: Array = h.get("default_build", []).duplicate()
	preparations[hid] = {
		"hero_id": hid,
		"emblem_id": emb_id,
		"talent1_id": str(t1_arr[0].get("id", "")) if t1_arr.size() > 0 else "",
		"talent2_id": str(t2_arr[0].get("id", "")) if t2_arr.size() > 0 else "",
		"talent3_id": str(t3_arr[0].get("id", "")) if t3_arr.size() > 0 else "",
		"spell_id": str(h.get("default_spell", "execute")),
		"active_build_idx": 0,
		"builds": [
			{"name": "Pro Sustain", "items": def_build.duplicate()},
			{"name": "Burst Core", "items": def_build.duplicate()},
			{"name": "Counter Tank", "items": def_build.duplicate()}
		]
	}


func _load_local_save() -> void:
	_seed_default_state()
	if not FileAccess.file_exists(SAVE_PATH):
		_save_local_save()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	if d.get("server_url", "") != "":
		server_url = str(d["server_url"])
	if d.get("profile") is Dictionary:
		profile = d["profile"]
	if d.get("owned_heroes") is Array:
		owned_heroes = d["owned_heroes"]
	if d.get("owned_skins") is Array:
		owned_skins = d["owned_skins"]
	if d.get("preparations") is Dictionary:
		preparations = d["preparations"]
		for h in heroes:
			_ensure_prep_for_hero(h)
	if d.get("match_history") is Array:
		match_history = d["match_history"]
	daily_quest_claimed_date = str(d.get("daily_quest_claimed_date", ""))


func _save_local_save() -> void:
	var payload := {
		"server_url": server_url,
		"profile": profile,
		"owned_heroes": owned_heroes,
		"owned_skins": owned_skins,
		"preparations": preparations,
		"match_history": match_history,
		"daily_quest_claimed_date": daily_quest_claimed_date
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func sync_with_server() -> void:
	if _bootstrap_req != null:
		_bootstrap_req.queue_free()
	_bootstrap_req = HTTPRequest.new()
	_bootstrap_req.timeout = 1.6
	add_child(_bootstrap_req)
	_bootstrap_req.request_completed.connect(_on_bootstrap_completed)
	server_status_label = "SYNCING..."
	emit_signal("server_status_changed", server_online, server_status_label)
	var err := _bootstrap_req.request(server_url.rstrip("/") + "/api/v1/bootstrap")
	if err != OK:
		_set_offline("STANDALONE OFFLINE")


func _on_bootstrap_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_set_offline("STANDALONE OFFLINE")
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		_set_offline("STANDALONE OFFLINE")
		return
	var data: Dictionary = parsed
	if data.get("profile") is Dictionary:
		profile = data["profile"]
	if data.get("owned_heroes") is Array:
		owned_heroes = data["owned_heroes"]
	if data.get("owned_skins") is Array:
		owned_skins = data["owned_skins"]
	if data.get("preparations") is Dictionary:
		preparations = data["preparations"]
		for h in heroes:
			_ensure_prep_for_hero(h)
	if data.get("match_history") is Array:
		match_history = data["match_history"]
	server_online = true
	server_status_label = "LOCAL GO"
	_save_local_save()
	emit_signal("server_status_changed", true, server_status_label)
	emit_signal("state_updated")


func _set_offline(label_text: String) -> void:
	server_online = false
	server_status_label = label_text
	emit_signal("server_status_changed", false, server_status_label)
	emit_signal("state_updated")


func set_server_url(new_url: String) -> void:
	var cleaned := new_url.strip_edges().rstrip("/")
	if cleaned.is_empty():
		cleaned = DEFAULT_SERVER_URL
	server_url = cleaned
	_save_local_save()
	sync_with_server()


func _post_or_put_json(method: int, path: String, payload: Dictionary, on_done: Callable) -> void:
	var req := HTTPRequest.new()
	req.timeout = 2.0
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
			var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
			if parsed is Dictionary:
				server_online = true
				server_status_label = "LOCAL GO"
				emit_signal("server_status_changed", true, server_status_label)
				on_done.call(true, parsed)
				return
		server_online = false
		server_status_label = "STANDALONE OFFLINE"
		emit_signal("server_status_changed", false, server_status_label)
		on_done.call(false, {})
	)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := req.request(server_url.rstrip("/") + path, headers, method, JSON.stringify(payload))
	if err != OK:
		req.queue_free()
		on_done.call(false, {})


# --- Query Helpers ---

func get_hero(hero_id: String) -> Dictionary:
	return hero_by_id.get(hero_id, {})


func get_skin(skin_id: String) -> Dictionary:
	return skin_by_id.get(skin_id, {})


func get_skins_for_hero(hero_id: String) -> Array:
	var out: Array = []
	for s in skins:
		if str(s.get("hero_id", "")) == hero_id:
			out.append(s)
	return out


func get_item(item_id: String) -> Dictionary:
	return item_by_id.get(item_id, {})


func get_emblem(emblem_id: String) -> Dictionary:
	return emblem_by_id.get(emblem_id, {})


func get_spell(spell_id: String) -> Dictionary:
	return spell_by_id.get(spell_id, {})


func get_preparation(hero_id: String) -> Dictionary:
	if not preparations.has(hero_id):
		var h := get_hero(hero_id)
		if not h.is_empty():
			_ensure_prep_for_hero(h)
	return preparations.get(hero_id, {}).duplicate(true)


func is_hero_owned(hero_id: String) -> bool:
	return owned_heroes.has(hero_id)


func is_skin_owned(skin_id: String) -> bool:
	return owned_skins.has(skin_id)


func xp_needed_for_level(lvl: int) -> int:
	return 300 + (lvl - 1) * 120


func can_claim_daily_quest() -> bool:
	var today := Time.get_date_string_from_system()
	return daily_quest_claimed_date != today


# --- State Mutations (Local-First + Async Go Server Sync) ---

func claim_daily_quest() -> void:
	if not can_claim_daily_quest():
		emit_signal("toast_requested", "Daily Offline Quest already claimed today.", false)
		return
	daily_quest_claimed_date = Time.get_date_string_from_system()
	grant_sandbox_currency(1500, 100, 150)
	emit_signal("toast_requested", "Claimed Daily Offline Bonus: +1,500 BP, +100 Tickets, +150 Diamonds!", false)


func update_profile(updates: Dictionary) -> void:
	for k in updates.keys():
		profile[k] = updates[k]
	_save_local_save()
	emit_signal("state_updated")
	if server_online:
		_post_or_put_json(HTTPClient.METHOD_PUT, "/api/v1/profile", updates, func(ok: bool, resp: Dictionary) -> void:
			if ok and resp.get("profile") is Dictionary:
				profile = resp["profile"]
				_save_local_save()
				emit_signal("state_updated")
		)


func grant_sandbox_currency(bp_add: int, tickets_add: int, diamonds_add: int) -> void:
	profile["bp"] = int(profile.get("bp", 0)) + bp_add
	profile["tickets"] = int(profile.get("tickets", 0)) + tickets_add
	profile["diamonds"] = int(profile.get("diamonds", 0)) + diamonds_add
	_save_local_save()
	emit_signal("state_updated")
	if server_online:
		_post_or_put_json(HTTPClient.METHOD_POST, "/api/v1/profile/grant-currency", {
			"bp": bp_add,
			"tickets": tickets_add,
			"diamonds": diamonds_add
		}, func(ok: bool, resp: Dictionary) -> void:
			if ok and resp.get("profile") is Dictionary:
				profile = resp["profile"]
				_save_local_save()
				emit_signal("state_updated")
		)


func buy_item(kind: String, id: String, currency: String) -> Dictionary:
	var price := 0
	if kind == "hero":
		if is_hero_owned(id):
			var msg := "Hero already owned."
			emit_signal("toast_requested", msg, true)
			return {"ok": false, "error": msg}
		var h := get_hero(id)
		if h.is_empty():
			return {"ok": false, "error": "Unknown hero"}
		price = int(h.get("price_bp", 0)) if currency == "bp" else int(h.get("price_diamonds", 0))
	elif kind == "skin":
		if is_skin_owned(id):
			var msg2 := "Skin already owned."
			emit_signal("toast_requested", msg2, true)
			return {"ok": false, "error": msg2}
		var sk := get_skin(id)
		if sk.is_empty():
			return {"ok": false, "error": "Unknown skin"}
		price = int(sk.get("price_bp", 0)) if currency == "bp" else int(sk.get("price_diamonds", 0))
	else:
		return {"ok": false, "error": "Invalid purchase kind"}

	var balance := int(profile.get("bp", 0)) if currency == "bp" else int(profile.get("diamonds", 0))
	if balance < price:
		var short_msg := "Not enough " + ("BP" if currency == "bp" else "Diamonds") + " (need " + str(price) + ")"
		emit_signal("toast_requested", short_msg, true)
		return {"ok": false, "error": short_msg}

	if currency == "bp":
		profile["bp"] = balance - price
	else:
		profile["diamonds"] = balance - price

	if kind == "hero":
		owned_heroes.append(id)
		var classic := id + "_classic"
		if skin_by_id.has(classic) and not owned_skins.has(classic):
			owned_skins.append(classic)
	else:
		owned_skins.append(id)

	_save_local_save()
	emit_signal("state_updated")
	emit_signal("toast_requested", "Unlocked " + id + "!", false)

	if server_online:
		_post_or_put_json(HTTPClient.METHOD_POST, "/api/v1/shop/buy", {
			"kind": kind,
			"id": id,
			"currency": currency
		}, func(ok: bool, resp: Dictionary) -> void:
			if ok:
				if resp.get("profile") is Dictionary:
					profile = resp["profile"]
				if resp.get("owned_heroes") is Array:
					owned_heroes = resp["owned_heroes"]
				if resp.get("owned_skins") is Array:
					owned_skins = resp["owned_skins"]
				_save_local_save()
				emit_signal("state_updated")
		)
	return {"ok": true}


func save_preparation(hero_id: String, prep: Dictionary) -> void:
	prep["hero_id"] = hero_id
	preparations[hero_id] = prep.duplicate(true)
	_save_local_save()
	emit_signal("state_updated")
	emit_signal("toast_requested", "Preparation saved for " + str(get_hero(hero_id).get("name", hero_id)), false)
	if server_online:
		_post_or_put_json(HTTPClient.METHOD_PUT, "/api/v1/preparation/" + hero_id, prep, func(ok: bool, resp: Dictionary) -> void:
			if ok and resp.get("preparation") is Dictionary:
				preparations[hero_id] = resp["preparation"]
				_save_local_save()
				emit_signal("state_updated")
		)


func record_match(record: Dictionary) -> Dictionary:
	var kills := int(record.get("kills", 0))
	var assists := int(record.get("assists", 0))
	var dur := int(record.get("duration_sec", 0))
	var res := str(record.get("result", "WIN")).to_upper()
	var is_mvp := bool(record.get("mvp", false))

	var bp_gain := 180 + kills * 15 + assists * 8
	var xp_gain := 120 + int(dur / 6)
	var tkt_gain := 15
	if res == "WIN":
		bp_gain += 220
		xp_gain += 140
		tkt_gain += 25
	if is_mvp:
		bp_gain += 80
		xp_gain += 60

	var cur_lvl := int(profile.get("level", 1))
	var cur_xp := int(profile.get("xp", 0)) + xp_gain
	var leveled_up := false
	while cur_xp >= xp_needed_for_level(cur_lvl):
		cur_xp -= xp_needed_for_level(cur_lvl)
		cur_lvl += 1
		leveled_up = true

	profile["level"] = cur_lvl
	profile["xp"] = cur_xp
	profile["bp"] = int(profile.get("bp", 0)) + bp_gain
	profile["tickets"] = int(profile.get("tickets", 0)) + tkt_gain

	var local_entry := record.duplicate(true)
	local_entry["created_at"] = Time.get_datetime_string_from_system(true)
	match_history.push_front(local_entry)
	if match_history.size() > 30:
		match_history.resize(30)

	_save_local_save()
	emit_signal("state_updated")

	if server_online:
		_post_or_put_json(HTTPClient.METHOD_POST, "/api/v1/matches", record, func(ok: bool, resp: Dictionary) -> void:
			if ok:
				if resp.get("profile") is Dictionary:
					profile = resp["profile"]
				if resp.get("match") is Dictionary and match_history.size() > 0:
					match_history[0] = resp["match"]
				_save_local_save()
				emit_signal("state_updated")
		)

	return {
		"bp_gained": bp_gain,
		"xp_gained": xp_gain,
		"tickets_gained": tkt_gain,
		"leveled_up": leveled_up
	}
