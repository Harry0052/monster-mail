extends SceneTree
## Delivery sweep: every parcel is tried with every crew the roster allows,
## both ways at the fork. The report shows that each parcel can be delivered
## with the three starters alone, what the best crew earns, and what every
## starter crew does. Written to docs/delivery_report.txt; exit status is
## non-zero if a parcel cannot be delivered with the starters or a star can
## never be earned.
##   godot --headless --path . --script res://tools/delivery_report.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	GameData.load_all()
	var problems: PackedStringArray = []
	var lines: PackedStringArray = []
	var starters: Array = []
	var everyone: Array = []
	var trained := {}
	for s in GameData.species_list():
		everyone.append(str(s["id"]))
		trained[str(s["id"])] = int(GameData.tuning["training"]["max_stars"])
		if bool(s.get("starter", false)):
			starters.append(str(s["id"]))
	lines.append("Monster Mail delivery sweep. Times in seconds. A crew is listed lead first; 'short' and 'long' are the two ways at the fork.")
	lines.append("")
	var runs := 0
	var total_reward := 0
	for p in GameData.parcels():
		var id := str(p["id"])
		var with_starters := CrewSolver.survey(p, starters)
		var with_all := CrewSolver.survey(p, everyone)
		var with_trained := CrewSolver.survey(p, everyone, trained)
		runs += with_starters.size() + with_all.size() + with_trained.size()
		var delivering := with_starters.filter(func(e: Dictionary) -> bool: return str(e["result"]["outcome"]) == "delivered")
		if delivering.is_empty():
			problems.append("%s cannot be delivered with the starters" % id)
		var swift := with_starters.any(func(e: Dictionary) -> bool: return bool(e["result"]["swift"]))
		var bonus := with_starters.any(func(e: Dictionary) -> bool: return bool(e["result"]["bonus"]))
		var both_all := with_trained.any(func(e: Dictionary) -> bool: return bool(e["result"]["swift"]) and bool(e["result"]["bonus"]))
		if not swift:
			problems.append("%s: no starter crew is swift" % id)
		if not bonus:
			problems.append("%s: no starter crew can pick up the lost stamp" % id)
		total_reward += int(GameData.tuning["rewards"]["first_delivery"]) + 3 * int(GameData.tuning["rewards"]["per_star"])
		lines.append("PARCEL %s \"%s\" on %s: limit %.1f, swift within %.1f, %d slot%s%s." % [id, str(p["title"]), str(GameData.graph(str(p["route"])).title),
			float(p["limit"]), float(p["par"]), DeliverySim.slots(p), "" if DeliverySim.slots(p) == 1 else "s", ", fork" if bool(p.get("fork", false)) else ""])
		lines.append("  starters: %d of %d crew-and-way choices deliver; swift possible: %s; lost stamp possible: %s; best: %s" % [delivering.size(), with_starters.size(), "yes" if swift else "NO", "yes" if bonus else "NO", _show(with_starters[0])])
		lines.append("  whole roster: best %s" % _show(with_all[0]))
		lines.append("  whole roster, fully trained: best %s; swift and lost stamp in one trip: %s" % [_show(with_trained[0]), "yes" if both_all else "no"])
		for e in with_starters:
			lines.append("    %s" % _show(e))
	var recruits := 0
	for s in GameData.species_list():
		recruits += int(s["cost"])
	lines.append("")
	lines.append("STAMPS: %d to be earned in all (first deliveries and stars); recruiting all three other species costs %d." % [total_reward, recruits])
	if total_reward < recruits:
		problems.append("not enough stamps in the game to recruit everyone")
	lines.append("RESULT: %s (%d deliveries simulated)" % ["every parcel can be delivered with the starters alone, and every star can be earned" if problems.is_empty() else "PROBLEMS: " + "; ".join(problems), runs])
	for l in lines:
		print(l)
	var f := FileAccess.open("res://docs/delivery_report.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	quit(1 if not problems.is_empty() else 0)


func _show(e: Dictionary) -> String:
	var r: Dictionary = e["result"]
	var who: PackedStringArray = []
	for id in e["crew"]:
		who.append(str(GameData.species(str(id))["name"]))
	var how := str(r["outcome"])
	if how == "delivered":
		how = "delivered in %.1f%s%s" % [float(r["time"]), ", swift" if bool(r["swift"]) else "", ", lost stamp" if bool(r["bonus"]) else ""]
	elif how == "blocked":
		how = "blocked at the %s after %.1f" % [str(r["blocked_terrain"]), float(r["time"])]
	else:
		how = "late"
	return "%s, %s: %s" % [" + ".join(who), str(e["branch"]), how]
