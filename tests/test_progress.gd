extends TestCase
## The crew roster and the stamp wallet: rewards are granted once (T04), an
## abandoned delivery pays nothing and duplicates nothing (T05), the crew is
## still there after the app is closed (T06), plus recruiting, training, the
## order parcels open in and repair of bad save data.

const STARTERS := MailFixtures.STARTERS


func test_a_new_save_has_the_three_starters_and_no_stamps() -> void:
	var d := MailFixtures.fresh()
	eq(Progress.owned(d), ["flit", "paddle", "burrow"], "Flit, Paddle and Burrow are on the crew")
	eq(int(d["stamps"]), 0, "no stamps yet")
	eq(Progress.deliveries(d), 0, "nothing delivered")
	eq(Progress.total_stars(d), 0, "no stars")
	eq(Progress.max_stars(), 18, "eighteen stars to earn")
	ok(Progress.parcel_open(d, "p1"), "the first parcel is waiting")
	no(Progress.parcel_open(d, "p2"), "the second opens after the first")
	no(Progress.parcel_open(d, "p4"), "the branch office is still closed")
	eq(Progress.next_parcel(d), "p1", "the next parcel to take out is the first")
	ok(Progress.locked_text(d, "p2").length() > 10 and Progress.locked_text(d, "p1").is_empty(), "a locked parcel says why; an open one has nothing to say")


# ---- T04 ------------------------------------------------------------------------------
func test_t04_a_reward_is_granted_once() -> void:
	var d := MailFixtures.fresh()
	var rewards: Dictionary = GameData.tuning["rewards"]
	var first := int(rewards["first_delivery"])
	var star := int(rewards["per_star"])
	var session := RunSession.new(GameData.parcel("p1"))
	var run := MailFixtures.deliver(d, session, ["flit"])
	eq(str(run["result"]["outcome"]), "delivered", "Flit delivers the first letter")
	var banked: Dictionary = run["banked"]
	ok(bool(banked["banked"]) and bool(banked["first"]), "the first delivery is paid")
	eq(banked["new_stars"], ["speed", "safe", "bonus"], "with all three stars: swift, first try, lost stamp")
	eq(int(banked["stamps"]), first + 3 * star, "the first-delivery reward and one reward per star")
	eq(int(d["stamps"]), first + 3 * star, "it is in the wallet")
	# the same finished delivery cannot be paid again
	var again := session.finish(d)
	eq(again, banked, "asking again gives the same answer")
	eq(int(d["stamps"]), first + 3 * star, "and no second payment")
	var replay := Progress.bank(d, session.attempt_id, "p1", session.sim.result(), true)
	no(bool(replay["banked"]), "the attempt id is spent")
	eq(int(d["stamps"]), first + 3 * star, "still no second payment")
	no(bool(Progress.bank(d, 999, "p1", session.sim.result(), true)["banked"]), "an attempt that was never started cannot be paid")
	no(bool(Progress.bank(d, 0, "p1", session.sim.result(), true)["banked"]), "nor attempt zero")
	# delivering the same parcel again earns nothing new
	var second := MailFixtures.deliver(d, RunSession.new(GameData.parcel("p1")), ["flit"])
	ok(bool(second["banked"]["banked"]), "the second delivery is recorded")
	eq(int(second["banked"]["stamps"]), 0, "but everything it could earn was already earned")
	eq(int(d["stamps"]), first + 3 * star, "the wallet is unchanged")
	eq(Progress.stars(d, "p1").size(), 3, "three stars, not six")
	# a star that was missing is paid when it is earned, once
	for id in ["p2", "p3"]:
		MailFixtures.deliver(d, RunSession.new(GameData.parcel(id)), [STARTERS[1] if id == "p2" else STARTERS[2]])
	var wallet := int(d["stamps"])
	var visit := RunSession.new(GameData.parcel("p4"))
	var failed := MailFixtures.deliver(d, visit, ["paddle"])
	eq(str(failed["result"]["outcome"]), "blocked", "a first attempt at the cake goes wrong")
	eq(int(d["stamps"]), wallet, "a delivery that did not arrive pays nothing")
	var short_cut := MailFixtures.deliver(d, visit, ["flit", "burrow"], "short")
	eq(short_cut["banked"]["new_stars"], ["speed"], "second attempt, by the short cut: swift, but not a first try and no lost stamp")
	eq(int(d["stamps"]), wallet + first + star, "first delivery plus one star")
	var long_way := MailFixtures.deliver(d, RunSession.new(GameData.parcel("p4")), ["flit", "paddle"], "long")
	eq(long_way["banked"]["new_stars"], ["safe", "bonus"], "a later clean trip the long way adds the other two")
	eq(int(d["stamps"]), wallet + first + 3 * star, "paid once each")
	var third := MailFixtures.deliver(d, RunSession.new(GameData.parcel("p4")), ["flit", "burrow"], "short")
	eq(int(third["banked"]["stamps"]), 0, "nothing left to earn on that parcel")
	eq(Progress.stars(d, "p4"), ["speed", "safe", "bonus"], "all three stars, each listed once")
	eq(int(d["lifetime_stamps"]), int(d["stamps"]), "lifetime stamps match (nothing spent yet)")


# ---- T05 ------------------------------------------------------------------------------
func test_t05_an_aborted_delivery_pays_nothing_and_duplicates_nothing() -> void:
	var d := MailFixtures.fresh()
	var session := RunSession.new(GameData.parcel("p1"))
	ok(bool(session.start(d, ["flit"])["ok"]), "a delivery sets off")
	for i in 90:
		session.sim.step()
	no(session.sim.dead, "it is still on the road")
	var before := int(d["stamps"])
	var early := session.finish(d)
	no(bool(early["banked"]), "finishing a delivery that has not arrived pays nothing")
	var forced := Progress.bank(d, session.attempt_id, "p1", session.sim.result(), true)
	no(bool(forced["banked"]), "its unfinished result cannot be banked either")
	eq(int(d["stamps"]), before, "no stamps")
	no(Progress.delivered(d, "p1"), "and the parcel is still to deliver")
	eq(int(d["parcels"]["p1"]["attempts"]), 1, "the attempt was counted")
	# abandoned: the player leaves. A new visit delivers and is paid once.
	var back := RunSession.new(GameData.parcel("p1"))
	var run := MailFixtures.deliver(d, back, ["flit"])
	var paid := int(run["banked"]["stamps"])
	gt(float(paid), 0.0, "the next delivery is paid (%d)" % paid)
	eq(int(d["stamps"]), paid, "exactly once")
	# the abandoned attempt can never be cashed in afterwards, even with a made-up result
	var fake := {"outcome": "delivered", "time": 1.0, "swift": true, "bonus": true}
	no(bool(Progress.bank(d, session.attempt_id, "p1", fake, true)["banked"]), "the abandoned attempt is worth nothing later")
	eq(int(d["stamps"]), paid, "the wallet did not grow")
	# leaving right at the door: the delivery is over but was never banked by the screen
	var doorstep := RunSession.new(GameData.parcel("p2"))
	doorstep.start(d, ["paddle"])
	doorstep.sim.run_to_end()
	var wallet := int(d["stamps"])
	var once := doorstep.finish(d)
	var twice := doorstep.finish(d)
	eq(once, twice, "banking on the way out and again on the result screen is one payment")
	eq(int(d["stamps"]), wallet + int(once["stamps"]), "paid once")
	# starting attempts and walking away, many times over, never moves the wallet
	wallet = int(d["stamps"])
	for i in 25:
		var s := RunSession.new(GameData.parcel("p3"))
		s.start(d, ["burrow"])
		for k in i * 7:
			s.sim.step()
	eq(int(d["stamps"]), wallet, "twenty-five abandoned deliveries: not a stamp gained or lost")
	no(Progress.delivered(d, "p3"), "and the parcel is still waiting")


# ---- T06 ------------------------------------------------------------------------------
func test_t06_the_crew_persists_between_sessions() -> void:
	var path := temp_path("crew")
	var store := SaveStore.new(path, Progress.DEFAULTS, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	eq(store.load_data(), "new", "a first launch")
	var d := store.data
	eq(Progress.owned(d), ["flit", "paddle", "burrow"], "the starters are there from the first launch")
	for id in ["p1", "p2", "p3"]:
		var who := "flit" if id == "p1" else ("paddle" if id == "p2" else "burrow")
		MailFixtures.deliver(d, RunSession.new(GameData.parcel(id)), [who])
	ok(bool(Progress.recruit(d, "skimmer")["ok"]), "Skimmer is recruited")
	ok(bool(Progress.train(d, "flit")["ok"]), "Flit earns a training star")
	MailFixtures.deliver(d, RunSession.new(GameData.parcel("p5")), ["paddle", "skimmer"], "short")
	var stamps := int(d["stamps"])
	ok(store.save_data(), "the app saves and is closed")

	var again := SaveStore.new(path, Progress.DEFAULTS, Progress.SAVE_VERSION)
	again.sanitize_fn = Progress.sanitize
	eq(again.load_data(), "ok", "the next launch reads the save")
	var e := again.data
	eq(Progress.owned(e), ["flit", "paddle", "burrow", "skimmer"], "the recruit is still on the crew")
	eq(Progress.stars_of(e, "flit"), 1, "Flit kept its training star")
	near(float(Progress.carrier(e, "flit")["speed"]), float(GameData.species("flit")["speed"]) * (1.0 + float(GameData.tuning["training"]["speed_per_star"])), 0.0001, "and is as fast as before")
	eq(int(e["stamps"]), stamps, "the wallet is the same")
	eq(e["parcels"]["p5"]["crew"], ["paddle", "skimmer"], "the crew last sent with a parcel is remembered")
	eq(Progress.deliveries(e), 4, "four parcels delivered")
	ok(Progress.delivered(e, "p5") and Progress.stars(e, "p5").has("speed"), "with their stars")
	ok(Progress.parcel_open(e, "p6"), "and the branch office is still open")
	# and it can be played on
	var run := MailFixtures.deliver(e, RunSession.new(GameData.parcel("p4")), ["flit", "burrow"], "short")
	ok(bool(run["banked"]["banked"]), "a delivery after the restart is paid as usual")
	again.delete_files()


# ---- recruiting and training -------------------------------------------------------------
func test_recruiting_and_training_cost_stamps_once() -> void:
	var d := MailFixtures.fresh()
	var refused := Progress.recruit(d, "skimmer")
	eq(str(refused["why"]), "short", "no stamps: no recruit")
	ok(str(refused["text"]).contains("20 stamps"), "the refusal names the price: %s" % str(refused["text"]))
	no(Progress.is_owned(d, "skimmer"), "nothing happened")
	d["stamps"] = 100
	ok(bool(Progress.recruit(d, "skimmer")["ok"]), "with enough stamps Skimmer joins")
	eq(int(d["stamps"]), 80, "for 20 stamps")
	eq(str(Progress.recruit(d, "skimmer")["why"]), "owned", "a monster cannot be recruited twice")
	eq(int(d["stamps"]), 80, "and is not paid for twice")
	eq(str(Progress.recruit(d, "flit")["why"]), "owned", "a starter is already on the crew")
	eq(str(Progress.recruit(d, "dragon")["why"]), "unknown", "an unknown monster is refused")
	eq(str(Progress.train(d, "drillbat")["why"]), "not_owned", "a monster that is not on the crew cannot be trained")
	var costs: Array = GameData.tuning["training"]["costs"]
	var wallet := int(d["stamps"])
	for i in 3:
		eq(Progress.train_cost(d, "paddle"), int(costs[i]), "star %d costs %d" % [i + 1, int(costs[i])])
		ok(bool(Progress.train(d, "paddle")["ok"]), "trained")
		wallet -= int(costs[i])
		eq(int(d["stamps"]), wallet, "paid")
	eq(Progress.stars_of(d, "paddle"), 3, "three stars")
	eq(Progress.train_cost(d, "paddle"), -1, "nothing more to buy")
	eq(str(Progress.train(d, "paddle")["why"]), "max", "a fully trained monster cannot be trained further")
	eq(int(d["stamps"]), wallet, "and that costs nothing")
	d["stamps"] = 3
	eq(str(Progress.train(d, "flit")["why"]), "short", "training needs stamps too")
	eq(int(d["stamps"]), 3, "a refused purchase takes nothing")


func test_nobody_has_to_grind() -> void:
	# everything the game pays, earned once: enough to recruit all three other species
	var rewards: Dictionary = GameData.tuning["rewards"]
	var total := GameData.parcels().size() * (int(rewards["first_delivery"]) + 3 * int(rewards["per_star"]))
	var recruits := 0
	for s in GameData.species_list():
		recruits += int(s["cost"])
	ge(float(total), float(recruits), "the stamps on offer (%d) cover every recruit (%d)" % [total, recruits])
	# a careful first pass with the starters alone (best crew each time) already affords a recruit
	var d := MailFixtures.fresh()
	for p in GameData.parcels():
		var best := CrewSolver.best(p, Progress.owned(d))
		ok(not best.is_empty(), "%s: the starters can deliver it" % str(p["id"]))
		MailFixtures.deliver(d, RunSession.new(p), best["crew"], str(best["branch"]))
	eq(Progress.deliveries(d), 6, "all six parcels delivered with the three starters")
	var cheapest := 1000000
	for s in GameData.species_list():
		if not bool(s.get("starter", false)):
			cheapest = mini(cheapest, int(s["cost"]))
	ge(float(int(d["stamps"])), float(cheapest) * 2.0, "and the stamps earned on the way (%d) recruit at least two more monsters" % int(d["stamps"]))


func test_parcels_open_in_order_and_the_branch_office_after_three() -> void:
	var d := MailFixtures.fresh()
	var opened: Array = []
	for step in 3:
		var next := Progress.next_parcel(d)
		opened.append(next)
		for other in ["p4", "p5", "p6"]:
			no(Progress.parcel_open(d, other), "%s stays closed until three deliveries are made" % other)
		var who := "flit" if next == "p1" else ("paddle" if next == "p2" else "burrow")
		MailFixtures.deliver(d, RunSession.new(GameData.parcel(next)), [who])
	eq(opened, ["p1", "p2", "p3"], "the tutorial parcels come one after another")
	ok(Progress.branch_open(d), "three deliveries open the branch office")
	for other in ["p4", "p5", "p6"]:
		ok(Progress.parcel_open(d, other), "%s is open" % other)
	eq(Progress.next_parcel(d), "p4", "the next parcel is the first of the branch office")


func test_bad_save_data_is_repaired() -> void:
	var d := MailFixtures.fresh()
	d["stamps"] = -40
	d["lifetime_stamps"] = -5
	d["roster"] = {"flit": 99, "dragon": 2, "skimmer": "yes", "mudskip": 1.0}
	d["parcels"] = {"p1": {"delivered": true, "stars": ["speed", "speed", "luck", "bonus"], "best_time": -3.0, "attempts": -2, "crew": ["flit", "paddle", "burrow"]},
		"p2": {"delivered": "yes", "stars": ["speed"], "crew": "flit"}, "p9": {"delivered": true}, "p4": 7}
	d["next_attempt_id"] = -1
	d["last_banked_attempt"] = 50
	Progress.sanitize(d)
	eq(int(d["stamps"]), 0, "negative stamps become zero")
	eq(Progress.stars_of(d, "flit"), 3, "training stars are capped")
	eq(Progress.owned(d), ["flit", "paddle", "burrow", "mudskip"], "unknown monsters and broken entries are dropped; the starters are always there")
	eq(Progress.stars(d, "p1"), ["speed", "bonus"], "stars are listed once; unknown ones are dropped")
	eq(d["parcels"]["p1"]["crew"], ["flit"], "a remembered crew fits the parcel's slots")
	eq(float(d["parcels"]["p1"]["best_time"]), 0.0, "a negative best time is cleared")
	no(Progress.delivered(d, "p2"), "a broken 'delivered' flag is not trusted")
	eq(Progress.stars(d, "p2").size(), 0, "nor the stars that came with it")
	no((d["parcels"] as Dictionary).has("p9"), "unknown parcels are dropped")
	eq((d["parcels"] as Dictionary).size(), 6, "every real parcel has a record")
	gt(float(int(d["next_attempt_id"])), 50.0, "new attempts get fresh ids")
	var snapshot := JSON.stringify(d)
	Progress.sanitize(d)
	eq(JSON.stringify(d), snapshot, "repairing again changes nothing")
	var run := MailFixtures.deliver(d, RunSession.new(GameData.parcel("p2")), ["paddle"])
	ok(bool(run["banked"]["banked"]), "and the repaired save can be played on")


func test_random_play_keeps_the_wallet_honest() -> void:
	var rng := RandomNumberGenerator.new()
	for seed_value in [11, 12, 13]:
		rng.seed = seed_value
		var d := MailFixtures.fresh()
		var earned := 0
		var spent := 0
		var ids: Array = GameData.parcels().map(func(p: Dictionary) -> String: return str(p["id"]))
		var everyone := MailFixtures.EVERYONE
		for i in 1500:
			var wallet := int(d["stamps"])
			match rng.randi() % 6:
				0, 1, 2:
					var p := GameData.parcel(str(ids[rng.randi() % ids.size()]))
					var crew: Array = [str(everyone[rng.randi() % everyone.size()])]
					if rng.randf() < 0.6:
						crew.append(str(everyone[rng.randi() % everyone.size()]))
					var session := RunSession.new(p)
					var started := session.start(d, crew)
					if bool(started["ok"]):
						session.sim.choose("short" if rng.randf() < 0.5 else "long")
						if rng.randf() < 0.25:
							for k in rng.randi_range(0, 200):
								session.sim.step()  # abandoned on the way
						else:
							session.sim.run_to_end()
						earned += int(session.finish(d)["stamps"])
						earned += int(session.finish(d)["stamps"]) * 0
					else:
						eq(int(d["stamps"]), wallet, "a refused start changes no stamps")
				3:
					var r := Progress.recruit(d, str(everyone[rng.randi() % everyone.size()]))
					spent += int(r.get("cost", 0)) if bool(r["ok"]) else 0
				4:
					var r := Progress.train(d, str(everyone[rng.randi() % everyone.size()]))
					spent += int(r.get("cost", 0)) if bool(r["ok"]) else 0
				5:
					Progress.sanitize(d)
			ge(float(int(d["stamps"])), 0.0, "the wallet is never negative")
			eq(int(d["stamps"]), earned - spent, "the wallet is what was earned minus what was spent")
		le(float(earned), float(GameData.parcels().size() * (int(GameData.tuning["rewards"]["first_delivery"]) + 3 * int(GameData.tuning["rewards"]["per_star"]))), "seed %d: never more earned than the game has to give (%d)" % [seed_value, earned])
		le(float(Progress.total_stars(d)), float(Progress.max_stars()), "seed %d: never more stars than there are" % seed_value)
