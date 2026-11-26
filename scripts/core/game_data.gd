class_name GameData
extends RefCounted
## Loads the authored JSON content: tuning, the monster species, the three
## routes and the six parcels.

static var tuning: Dictionary = {}
static var _monsters: Dictionary = {}
static var _routes: Dictionary = {}
static var _parcels: Dictionary = {}
static var _graphs: Dictionary = {}


static func load_all() -> void:
	tuning = read_json("res://data/tuning.json")
	_monsters = read_json("res://data/monsters.json")
	_routes = read_json("res://data/routes.json")
	_parcels = read_json("res://data/parcels.json")
	_graphs.clear()


static func ensure_loaded() -> void:
	if tuning.is_empty():
		load_all()


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is missing or not a JSON object" % path)
		return {}
	return parsed


static func species_list() -> Array:
	ensure_loaded()
	return _monsters.get("species", [])


static func species(id: String) -> Dictionary:
	for s in species_list():
		if str(s["id"]) == id:
			return s
	return {}


static func abilities() -> Array:
	ensure_loaded()
	return _monsters.get("abilities", [])


static func ability(id: String) -> Dictionary:
	for a in abilities():
		if str(a["id"]) == id:
			return a
	return {}


static func parcels() -> Array:
	ensure_loaded()
	return _parcels.get("parcels", [])


static func parcel(id: String) -> Dictionary:
	for p in parcels():
		if str(p["id"]) == id:
			return p
	return {}


static func routes() -> Array:
	ensure_loaded()
	return _routes.get("routes", [])


static func route_def(id: String) -> Dictionary:
	for r in routes():
		if str(r["id"]) == id:
			return r
	return {}


## The route a parcel travels, as a graph (built once and shared: graphs are never changed).
static func graph(route_id: String) -> RouteGraph:
	ensure_loaded()
	if not _graphs.has(route_id):
		_graphs[route_id] = RouteGraph.new(route_def(route_id), tuning)
	return _graphs[route_id]


## A carrier for the simulation: a species with its trained speed.
static func carrier(species_id: String, stars: int = 0) -> Dictionary:
	var s := species(species_id)
	if s.is_empty():
		return {}
	var per_star := float(tuning["training"]["speed_per_star"])
	return {"id": species_id, "name": str(s["name"]), "abilities": (s["abilities"] as Array).duplicate(), "speed": float(s["speed"]) * (1.0 + per_star * float(stars))}
