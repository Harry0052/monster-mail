extends TestCase
## The delivery rules: who may be sent (T01), what decides how a delivery
## goes (T02), what a failure tells the player (T03), and the route, relay,
## fork and bonus rules around them.

const STARTERS := MailFixtures.STARTERS
const EVERYONE := MailFixtures.EVERYONE


func test_the_content_matches_the_blueprint_counts() -> void:
	GameData.ensure_loaded()
	eq(GameData.parcels().size(), 6, "six hand-authored parcels")
	eq(GameData.routes().size(), 3, "three routes")
	eq(GameData.species_list().size(), 6, "six monster species")
	var starters: Array = GameData.species_list().filter(func(s: Dictionary) -> bool: return bool(s.get("starter", false)))
	eq(starters.size(), 3, "three starters")
	var starter_abilities: Array = starters.map(func(s: Dictionary) -> String: return str(s["abilities"][0]))
	starter_abilities.sort()
	eq(starter_abilities, ["fly", "swim", "tunnel"], "the starters fly, swim and tunnel")
	var multi := 0
	var tutorials := 0
	for p in GameData.parcels():
		if (p["stops"] as Array).size() > 1:
			multi += 1
		if bool(p.get("tutorial", false)):
			tutorials += 1
		ok(not str(p["request"]).is_empty() and not str(p["story"]).is_empty() and not str(p["recipient"]).is_empty(), "%s has a request, a recipient and a story" % str(p["id"]))
		lt(float(p["par"]), float(p["limit"]), "%s: the swift time is tighter than the time limit" % str(p["id"]))
	eq(multi, 1, "one multi-stop delivery")
	eq(tutorials, 3, "three tutorial deliveries")
	for r in GameData.routes():
		var g := GameData.graph(str(r["id"]))
		var gated := {}
		for id in g.edge_ids:
			if not g.needs(id).is_empty():
				gated[g.terrain_of(id)] = true
		eq(gated.size(), 2, "%s has two ability-gated obstacles (%s)" % [g.title, ", ".join(gated.keys())])
		eq(g.fork_node(), "fork", "%s has one fork" % g.title)
		eq(g.path("end", "short").size(), 6, "%s: the short way to the far house is six edges" % g.title)
		lt(g.length("short"), g.length("long"), "%s: the short cut is shorter than the long way round" % g.title)
		eq(g.terrain_of("long"), "road", "%s: the long way round is plain road" % g.title)
	var every_terrain := {}
	for r in GameData.routes():
		for o in r["obstacles"]:
			every_terrain[str(o)] = true
	eq(every_terrain.size(), 3, "canyon, river and hill all appear")


# ---- T01 ------------------------------------------------------------------------------
func test_t01_an_illegal_crew_cannot_start() -> void:
	var d := MailFixtures.fresh()
	var one := GameData.parcel("p1")
	var two := GameData.parcel("p4")
	d["parcels"]["p1"]["delivered"] = true
	d["parcels"]["p2"]["delivered"] = true
	d["parcels"]["p3"]["delivered"] = true
	var cases := [
		[one, [], "empty"], [one, [""], "empty"], [one, ["flit", "paddle"], "too_many"], [one, ["skimmer"], "not_owned"], [one, ["dragon"], "not_owned"],
		[two, ["", ""], "empty"], [two, ["", "flit"], "no_lead"], [two, ["flit", "flit"], "twice"], [two, ["flit", "drillbat"], "not_owned"],
		[two, ["flit", "paddle", "burrow"], "too_many"],
	]
	for c in cases:
		var parcel: Dictionary = c[0]
		var before := JSON.stringify(d)
		var check := DeliverySim.check_crew(parcel, c[1], Progress.owned(d))
		no(bool(check["ok"]), "%s with crew %s is not allowed" % [str(parcel["id"]), str(c[1])])
		eq(str(check["why"]), str(c[2]), "because: %s" % str(c[2]))
		ok(str(check["text"]).length() > 10, "and the player is told why: %s" % str(check["text"]))
		var session := RunSession.new(parcel)
		var started := session.start(d, c[1])
		no(bool(started["ok"]), "the delivery does not start")
		ok(session.sim == null, "no delivery is under way")
		eq(JSON.stringify(d), before, "and nothing is counted or changed (no attempt, no stamps)")
	# legal crews do start
	for c in [[one, ["flit"]], [one, ["paddle"]], [two, ["flit"]], [two, ["flit", ""]], [two, ["flit", "burrow"]], [two, ["paddle", "flit"]]]:
		var parcel: Dictionary = c[0]
		var session := RunSession.new(parcel)
		var attempts := int(d["parcels"][str(parcel["id"])]["attempts"])
		ok(bool(session.start(d, c[1])["ok"]), "%s with crew %s may set off" % [str(parcel["id"]), str(c[1])])
		ok(session.sim != null and not session.sim.dead, "a delivery is under way")
		eq(int(d["parcels"][str(parcel["id"])]["attempts"]), attempts + 1, "and the attempt is counted")
	# a parcel that is not open yet cannot be taken out, whoever is sent
	var locked := MailFixtures.fresh()
	var refused := RunSession.new(two).start(locked, ["flit", "burrow"])
	eq(str(refused["why"]), "locked", "a parcel of the branch office cannot start before the branch is open")
	ok(str(refused["text"]).contains("3 more deliveries"), "and says what opens it: %s" % str(refused["text"]))


# ---- T02 ------------------------------------------------------------------------------
func test_t02_outcomes_depend_only_on_what_the_route_shows() -> void:
	var runs := 0
	var outcomes := {}
	for p in GameData.parcels():
		var id := str(p["id"])
		var branches := ["long", "short"] if bool(p.get("fork", false)) else ["long"]
		for crew_ids in CrewSolver.crews(p, EVERYONE):
			for branch in branches:
				var want := MailFixtures.foretell(id, crew_ids, str(branch))
				var got := CrewSolver.run(p, crew_ids, str(branch))
				runs += 1
				outcomes[str(got["outcome"])] = int(outcomes.get(str(got["outcome"]), 0)) + 1
				eq(str(got["outcome"]), str(want["outcome"]), "%s, %s, %s way: the outcome is what the ground and the abilities say" % [id, str(crew_ids), str(branch)])
				if str(want["outcome"]) == "delivered":
					near(float(got["time"]), float(want["time"]), 0.06, "%s, %s, %s way: the time is lengths over speeds, plus the stops" % [id, str(crew_ids), str(branch)])
					eq(bool(got["bonus"]), bool(want["bonus"]), "%s, %s, %s way: the lost stamp is picked up exactly when its edge is walked" % [id, str(crew_ids), str(branch)])
				elif str(want["outcome"]) == "blocked":
					eq(str(got["blocked_edge"]), str(want["blocked_edge"]), "%s, %s, %s way: stopped at the first ground the carrier cannot cross" % [id, str(crew_ids), str(branch)])
				# nothing hidden: the same delivery again is the same delivery
				eq(JSON.stringify(CrewSolver.run(p, crew_ids, str(branch))), JSON.stringify(got), "%s, %s, %s way: run again, it ends the same" % [id, str(crew_ids), str(branch)])
	gt(float(runs), 150.0, "every parcel with every crew of the six species, both ways (%d deliveries)" % runs)
	for kind in ["delivered", "blocked", "late"]:
		gt(float(int(outcomes.get(kind, 0))), 0.0, "some deliveries end '%s' (%d)" % [kind, int(outcomes.get(kind, 0))])


func test_t02_when_the_choice_at_the_fork_is_made_does_not_matter() -> void:
	var results: Array[String] = []
	for when in [0, 30, 200, 300, -1]:
		var sim := MailFixtures.sim("p4", ["flit", "burrow"])
		if int(when) == 0:
			sim.choose("short")
		var chose := int(when) == 0
		while not sim.dead:
			if not chose and ((int(when) > 0 and sim.tick >= int(when)) or (int(when) < 0 and sim.window_open())):
				chose = sim.choose("short")
			sim.step()
		results.append(JSON.stringify(sim.result()))
	for k in results.size():
		eq(results[k], results[0], "choosing the short cut at the start, on the way or at the last moment gives the same delivery")
	var late_choice := MailFixtures.sim("p4", ["flit", "burrow"])
	while not late_choice.fork_passed and not late_choice.dead:
		late_choice.step()
	no(late_choice.choose("short"), "once the fork is behind the carrier there is nothing left to choose")
	eq(late_choice.run_to_end()["branch"], "long", "and the way already taken stands")
	var no_fork := MailFixtures.sim("p1", ["flit"])
	no(no_fork.can_choose() or no_fork.window_open(), "a delivery that ends before the fork offers no choice")


func test_the_fork_window_opens_before_the_fork() -> void:
	var sim := MailFixtures.sim("p5", ["paddle", "flit"])
	var opened_at := -1.0
	var opened := 0
	while not sim.dead:
		sim.step()
		for e in sim.events:
			if str(e["type"]) == "window_open":
				opened += 1
				opened_at = sim.distance_to_fork()
		sim.events.clear()
	eq(opened, 1, "the choice is offered once")
	near(opened_at, float(GameData.tuning["junction_window_tiles"]), 0.05, "when the carrier is two and a half tiles from the fork")
	var window := MailFixtures.sim("p5", ["paddle", "flit"])
	var ticks_open := 0
	while not window.dead:
		if window.window_open():
			ticks_open += 1
		window.step()
	gt(float(ticks_open) / 60.0, 1.5, "which leaves more than a second and a half to decide (%.1f s)" % (float(ticks_open) / 60.0))


func test_the_parcel_changes_hands_at_the_relay() -> void:
	var sim := MailFixtures.sim("p4", ["flit", "burrow"])
	sim.choose("short")
	var log: PackedStringArray = []
	var handoff_at := ""
	while not sim.dead:
		sim.step()
		for e in sim.events:
			log.append(str(e["type"]))
			if str(e["type"]) == "handoff":
				handoff_at = str(e["node"])
		sim.events.clear()
	eq(handoff_at, "relay", "the parcel changes hands at the relay")
	eq(log.count("handoff"), 1, "once")
	eq(sim.carrier, 1, "the second monster carries it to the door")
	eq(sim.result()["outcome"], "delivered", "and it arrives")
	# one carrier going the whole way never hands over, and saves the time of the handoff
	var alone := MailFixtures.sim("p4", ["drillbat"])
	alone.choose("short")
	var saw_handoff := false
	while not alone.dead:
		alone.step()
		for e in alone.events:
			saw_handoff = saw_handoff or str(e["type"]) == "handoff"
		alone.events.clear()
	no(saw_handoff, "a lone carrier does not hand over")
	eq(alone.result()["outcome"], "delivered", "a monster with both abilities can do the whole trip")


func test_the_multi_stop_delivery_stops_at_both_doors() -> void:
	var sim := MailFixtures.sim("p6", ["burrow", "paddle"])
	sim.choose("short")
	var drops: Array = []
	var order: PackedStringArray = []
	while not sim.dead:
		sim.step()
		for e in sim.events:
			if str(e["type"]) in ["dropoff", "handoff"]:
				order.append(str(e["type"]))
			if str(e["type"]) == "dropoff":
				drops.append(str(e["node"]))
		sim.events.clear()
	eq(drops, ["relay", "end"], "two stops, in order: the first house, then the far one")
	eq(Array(order), ["dropoff", "handoff", "dropoff"], "deliver at the first door, hand over, deliver at the second")
	eq(sim.stops_done, 2, "both delivered")
	# stopped on the second leg: the first parcel was delivered, the trip was not
	var half := MailFixtures.sim("p6", ["burrow", "flit"])
	half.choose("short")
	var r := half.run_to_end()
	eq(str(r["outcome"]), "blocked", "a flier cannot take the river short cut")
	eq(int(r["stops_done"]), 1, "the first stop was made before it was stopped")


func test_the_lost_stamp_is_on_the_long_way_round() -> void:
	for id in ["p4", "p5", "p6"]:
		var p := GameData.parcel(id)
		var best_long := {}
		var best_short := {}
		for entry in CrewSolver.survey(p, STARTERS):
			if str(entry["result"]["outcome"]) != "delivered":
				continue
			if str(entry["branch"]) == "long" and best_long.is_empty():
				best_long = entry
			if str(entry["branch"]) == "short" and best_short.is_empty():
				best_short = entry
		ok(not best_long.is_empty() and not best_short.is_empty(), "%s can be delivered both ways with the starters" % id)
		ok(bool(best_long["result"]["bonus"]), "%s: the long way round picks up the lost stamp" % id)
		no(bool(best_short["result"]["bonus"]), "%s: the short cut does not" % id)
		ok(bool(best_short["result"]["swift"]), "%s: the short cut is swift" % id)
		no(bool(best_long["result"]["swift"]), "%s: with the starters the long way is not - a real choice" % id)
		lt(float(best_short["result"]["time"]), float(best_long["result"]["time"]), "%s: the short cut is quicker" % id)


func test_every_parcel_can_be_delivered_with_the_starters() -> void:
	var trained := {}
	for id in EVERYONE:
		trained[id] = int(GameData.tuning["training"]["max_stars"])
	for p in GameData.parcels():
		var id := str(p["id"])
		var best := CrewSolver.best(p, STARTERS)
		ok(not best.is_empty(), "%s can be delivered on time with the three starters alone" % id)
		var survey := CrewSolver.survey(p, STARTERS)
		ok(survey.any(func(e: Dictionary) -> bool: return bool(e["result"]["swift"])), "%s: a starter crew can be swift" % id)
		ok(survey.any(func(e: Dictionary) -> bool: return bool(e["result"]["bonus"])), "%s: a starter crew can pick up the lost stamp" % id)
		ok(CrewSolver.survey(p, EVERYONE, trained).any(func(e: Dictionary) -> bool: return bool(e["result"]["swift"]) and bool(e["result"]["bonus"])), "%s: a trained crew can do both in one trip" % id)
		if bool(p.get("tutorial", false)):
			var who: Array = survey.filter(func(e: Dictionary) -> bool: return str(e["result"]["outcome"]) == "delivered")
			eq(who.size(), 1, "%s (tutorial): exactly one starter can make this delivery - the lesson is which" % id)
			ok(bool(who[0]["result"]["swift"]) and bool(who[0]["result"]["bonus"]), "%s (tutorial): and that one earns both stars of the trip" % id)


# ---- T03 ------------------------------------------------------------------------------
func test_t03_a_failure_names_the_ground_that_stopped_the_carrier() -> void:
	var blocked := 0
	var words := {"fly": "fly", "swim": "swim", "tunnel": "tunnel"}
	for p in GameData.parcels():
		var branches := ["long", "short"] if bool(p.get("fork", false)) else ["long"]
		for crew_ids in CrewSolver.crews(p, EVERYONE):
			for branch in branches:
				var r := CrewSolver.run(p, crew_ids, str(branch))
				if str(r["outcome"]) != "blocked":
					continue
				blocked += 1
				var g := GameData.graph(str(p["route"]))
				ok(g.edges.has(str(r["blocked_edge"])), "the result names the edge (%s)" % str(r["blocked_edge"]))
				eq(str(r["blocked_terrain"]), g.terrain_of(str(r["blocked_edge"])), "and the ground it is made of")
				eq(str(r["needs"]), g.needs(str(r["blocked_edge"])), "and the ability it asks for")
				var who := str(GameData.species(str(r["carrier"]))["name"])
				no((GameData.species(str(r["carrier"]))["abilities"] as Array).has(str(r["needs"])), "the carrier named really lacks that ability")
				var text := str(r["text"])
				ok(text.contains(who) and text.contains(str(r["blocked_terrain"])) and text.contains("cannot " + str(words[str(r["needs"])])), "the sentence says who, where and why: %s" % text)
				eq(text.contains("long way round"), str(r["blocked_edge"]) == "short", "and mentions the long way round exactly when the short cut was the problem")
	gt(float(blocked), 60.0, "every blocked delivery was checked (%d)" % blocked)
	eq(DeliverySim.explain_block("Paddle", "canyon", "fly", false), "Paddle was stopped at the canyon: Paddle cannot fly. That leg needs a flier.", "the sentence, word for word")
	eq(DeliverySim.explain_block("Flit", "hill", "tunnel", true), "Flit was stopped at the hill: Flit cannot tunnel. Take the long way round, or send a tunneller on that leg.", "and for a short cut")
	# a blocked carrier stops in front of the obstacle: it never enters it
	var sim := MailFixtures.sim("p1", ["paddle"])
	var r := sim.run_to_end()
	eq(str(r["blocked_edge"]), "first", "Paddle is stopped at the canyon on Canyon Lane")
	eq(sim.pos, GameData.graph("canyon_lane").nodes["gate"], "at its near edge")
	no(sim.walked.has("first"), "without setting foot on it")
	# a late delivery says so, and why
	var slow := GameData.parcel("p4").duplicate(true)
	slow["limit"] = 6.0
	var late := DeliverySim.new(GameData.graph("canyon_lane"), slow, [GameData.carrier("flit")], GameData.tuning).run_to_end()
	eq(str(late["outcome"]), "late", "a delivery still on the road at the time limit is late")
	near(float(late["time"]), 6.0, 0.02, "it ends at the limit")
	ok(str(late["text"]).contains("6 seconds") and str(late["text"]).contains("faster"), "and says what would help: %s" % str(late["text"]))


# ---- time ------------------------------------------------------------------------------
func test_30_fps_and_60_fps_give_the_same_delivery() -> void:
	var results: Array[String] = []
	for frame in [1.0 / 60.0, 1.0 / 30.0, 1.0 / 144.0, 0.05]:
		var sim := MailFixtures.sim("p6", ["burrow", "paddle"])
		sim.choose("short")
		var clock := SimClock.new()
		var frames := 0
		while not sim.dead and frames < 100000:
			frames += 1
			for i in clock.advance(float(frame)):
				sim.step()
		results.append("%d|%s" % [sim.tick, JSON.stringify(sim.result())])
	for k in results.size():
		eq(results[k], results[0], "the delivery takes the same number of ticks and ends the same at any frame rate")


func test_training_makes_a_carrier_faster() -> void:
	var per_star := float(GameData.tuning["training"]["speed_per_star"])
	var base := CrewSolver.run(GameData.parcel("p3"), ["burrow"], "long")
	var times: Array[float] = [float(base["time"])]
	for stars in [1, 2, 3]:
		var r := CrewSolver.run(GameData.parcel("p3"), ["burrow"], "long", {"burrow": stars})
		lt(float(r["time"]), times[times.size() - 1], "%d training star%s: quicker than before" % [stars, "" if stars == 1 else "s"])
		times.append(float(r["time"]))
	near(GameData.carrier("burrow", 3)["speed"], float(GameData.species("burrow")["speed"]) * (1.0 + 3.0 * per_star), 0.0001, "three stars add 36% speed")
