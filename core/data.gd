extends Node
## Loads everything in res://data once. Add content by editing the JSON, not the code.

const STAT_IDS: Array[String] = ["boxing", "kicking", "wrestling", "defence", "ground", "cardio", "chin", "power"]

var stats: Dictionary
var actions: Dictionary = {}
var action_order: Array = []
var staff: Dictionary = {}
var staff_order: Array = []
var upgrades: Dictionary = {}
var upgrade_order: Array = []
var gym_levels: Array
var buffs: Dictionary
var moves: Dictionary      ## fight rules for each move
var clips: Dictionary      ## animation lengths and hit times, written by the character exporter
var people: Dictionary
var orgs: Array
var announcer: Dictionary  ## what he says, by event
var food: Dictionary = {}
var food_order: Array = []
var events: Dictionary = {}
var questions: Dictionary
var stamps: Dictionary = {}      ## what a planned day looks like
var stamp_order: Array = []
var weeks: Dictionary = {}       ## ready-made weeks, Monday first
var week_order: Array = []

func _init() -> void:
	stats = _read("res://data/stats.json")
	for a in _read("res://data/actions.json"):
		actions[a.id] = a
		action_order.append(a.id)
	for s in _read("res://data/staff.json"):
		staff[s.id] = s
		staff_order.append(s.id)
	for u in _read("res://data/upgrades.json"):
		upgrades[u.id] = u
		upgrade_order.append(u.id)
	gym_levels = _read("res://data/gym_levels.json")
	buffs = _read("res://data/buffs.json")
	moves = _read("res://data/fight_moves.json")
	clips = _read("res://assets/characters/moves.json")
	people = _read("res://data/people.json")
	orgs = _read("res://data/orgs.json")
	announcer = _read("res://data/announcer.json")
	for p in _read("res://data/food.json"):
		food[p.id] = p
		food_order.append(p.id)
	for e in _read("res://data/events.json"):
		events[e.id] = e
	questions = _read("res://data/questions.json")
	for s in _read("res://data/stamps.json"):
		stamps[s.id] = s
		stamp_order.append(s.id)
	for w in _read("res://data/weeks.json"):
		weeks[w.id] = w
		week_order.append(w.id)

func _read(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	assert(parsed != null, "Could not read " + path)
	return parsed

func actions_for(menu: String) -> Array:
	return action_order.filter(func(id: String) -> bool: return actions[id].menu == menu)

func stat_name(id: String) -> String:
	return stats[id].name

func stat_short(id: String) -> String:
	return stats[id].short
