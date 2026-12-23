class_name Fighter
extends RefCounted
## One fighter: yours or an opponent. Holds state only; Game changes it.

const STYLES: Array[String] = ["boxer", "kickboxer", "wrestler", "grappler", "brawler"]

var id := 0
var first_name := ""
var last_name := ""
var age := 24
var style := "boxer"
var look := {}:      ## his face shows his age
	get:
		look["age"] = age
		return look
var stats := {}
var potential := {}
var traits: Array = []
var height := 0                     ## inches
var reach := 0                      ## inches, fingertip to fingertip
var weight := 155.0                 ## pounds at the weigh-in, everyone fights at 155

var energy := 85.0
var health := 100.0
var mood := 70.0
var trust := 60.0
var sharp := 45.0

var wins := 0
var losses := 0
var log: Array = []                 ## finished fights, newest last
var history := {}                   ## stat id -> last values, for the graphs

var used := 0                       ## share of today already spent, 0..100
var day_over := false
var action := ""                    ## the last thing he did today, "" in the morning
var picks: Array = []               ## action ids done today
var today := {}                     ## running totals for the day's report
var idle_days := 0                  ## days in a row without training

var nutrition := 40.0
var food := "takeaway"              ## id in data/food.json
var meals := 0                      ## days of home cooking left in the fridge
var fans := 100.0

var booking := {}                   ## the next fight, {} when none
var scouted := 0.0
var camp: Array = []                ## staff ids hired for this fight
var camp_counts := {}               ## buff id -> sessions done this camp
var camp_buffs: Array = []
var request := {}                   ## time off or today's special day, waiting for your answer
var invite := {}                    ## a call about a special day some days ahead, {} when none
var dates: Array = []               ## special days already agreed, soonest first

var week: Array = Data.weeks.balanced.days.duplicate()   ## his usual stamps, Monday first
var marks := {}                     ## day as text -> stamp painted on that date only
var focus := ""                     ## the art he trains every training day, "" for balanced
var sessions := {}                  ## art -> day he last trained it
var diary := {}                     ## day as text -> how it went, for the last two weeks
var last_rest := -99                ## last day without training, fights and special days aside
var ready_since := -1               ## the day he became free and fit to fight, -1 when he is not
var ready_told := false             ## and you have heard about it

func full_name() -> String:
	return first_name + " " + last_name

func record() -> String:
	return "%d–%d" % [wins, losses]

## 70 as 5'10"
static func feet(inches: int) -> String:
	return "%d'%d\"" % [inches / 12, inches % 12]

## Fills in height, reach and weight, and makes the body in his look match them. A save from before they existed keeps its looks.
func measure(rng: RandomNumberGenerator) -> void:
	if height > 0:
		return
	if look.has("height"):
		height = roundi(float(look.height) * 70.0)
	else:
		height = rng.randi_range(68, 73)
		look["height"] = height / 70.0
	reach = height + [-1, 0, 1, 1, 2, 2, 3, 4][rng.randi() % 8]
	look["arm"] = clampf(1.0 + (reach - height - 1.5) * 0.022, 0.95, 1.06)
	weight = 153.0 + rng.randi_range(0, 6) * 0.5

func rating() -> float:
	var total := 0.0
	for k in Data.STAT_IDS:
		total += stats[k]
	return total / Data.STAT_IDS.size()

func left() -> int:
	return 0 if day_over else 100 - used

## 0 for an unknown, 1 for a star with 100,000 fans.
func fame() -> float:
	return clampf(log(maxf(fans, 100.0) / 100.0) / log(1000.0), 0.0, 1.0)

func nutrition_word() -> String:
	return ["Poor", "OK", "Good", "Great"][nutrition_level()]

func nutrition_level() -> int:
	return 0 if nutrition < 35.0 else (1 if nutrition < 60.0 else (2 if nutrition < 85.0 else 3))

func trait_mult(key: String) -> float:
	var m := 1.0
	for t in traits:
		m *= float(Data.people.traits[t].get(key, 1.0))
	return m

func remember_stats() -> void:
	for k in Data.STAT_IDS:
		var h: Array = history.get(k, [])
		h.append(snappedf(stats[k], 0.1))
		if h.size() > 12:
			h.pop_front()
		history[k] = h

## Buffs that come from how he feels and how camp went. The fight adds corner buffs on top.
func fight_buffs() -> Array:
	var out: Array = camp_buffs.duplicate()
	if sharp >= 75.0: out.append("razor_sharp")
	if sharp < 30.0: out.append("rusty")
	if energy < 45.0: out.append("drained")
	if health < 55.0: out.append("banged_up")
	if trust < 35.0: out.append("distracted")
	if trust >= 80.0: out.append("believer")
	return out

static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var l: Dictionary = Data.people.looks
	return {
		"skin": l.skin[rng.randi() % l.skin.size()],
		"hair": l.hair[rng.randi() % l.hair.size()],
		"shorts": l.shorts[rng.randi() % l.shorts.size()],
		"beard": [0.0, 0.0, 0.35, 0.7, 1.0][rng.randi() % 5],
		"bald": rng.randf() < 0.16,
		"bulk": rng.randf_range(0.97, 1.05),
	}

static func generate(rng: RandomNumberGenerator, target: float, want_style := "", used := []) -> Fighter:
	var f := Fighter.new()
	var firsts: Array = Data.people.first
	var lasts: Array = Data.people.last
	for _i in 40:
		f.first_name = firsts[rng.randi() % firsts.size()]
		f.last_name = lasts[rng.randi() % lasts.size()]
		if not used.has(f.last_name):
			break
	f.age = rng.randi_range(20, 31)
	f.style = want_style if want_style != "" else STYLES[rng.randi() % STYLES.size()]
	f.look = random_look(rng)
	f.measure(rng)
	var lean := {
		"boxer": {"boxing": 11, "power": 3, "kicking": -5, "wrestling": -8, "ground": -6},
		"kickboxer": {"kicking": 12, "boxing": 4, "wrestling": -8, "defence": -3, "ground": -7},
		"wrestler": {"wrestling": 13, "defence": 6, "ground": 4, "boxing": -8, "kicking": -11},
		"grappler": {"ground": 14, "wrestling": 6, "boxing": -8, "power": -5, "kicking": -6},
		"brawler": {"power": 10, "chin": 8, "boxing": 2, "defence": -6, "cardio": -8, "ground": -5},
	}
	for k in Data.STAT_IDS:
		var v := target + float(lean[f.style].get(k, 0)) + rng.randf_range(-4.0, 4.0)
		f.stats[k] = clampf(v, 12.0, 97.0)
		f.potential[k] = clampf(v + rng.randf_range(18.0, 40.0), 40.0, 99.0)
	f.sharp = 60.0
	return f

func add_trait(t: String) -> void:
	traits.append(t)
	var bonus: Dictionary = Data.people.traits[t].get("stat", {})
	for k in bonus:
		stats[k] = clampf(stats[k] + float(bonus[k]), 5.0, 97.0)
		potential[k] = clampf(maxf(potential[k], stats[k] + 14.0), 40.0, 99.0)

func to_dict() -> Dictionary:
	var d := {}
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			d[p.name] = get(p.name)
	return d

static func from_dict(d: Dictionary) -> Fighter:
	var f := Fighter.new()
	for k in d:
		if k in f:
			f.set(k, d[k])
	if f.height <= 0:
		var r := RandomNumberGenerator.new()
		r.seed = hash(f.full_name())
		f.measure(r)
	return f
