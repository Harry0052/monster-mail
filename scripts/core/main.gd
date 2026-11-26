extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Tap an address on the map to take its parcel out.\n\nThe route shows what stands in the way: a canyon needs a flier, a river a swimmer, a hill a tunneller. Each monster's card shows what it can cross.\n\nDrag a monster into each route slot (or tap its card) and press START. With two slots the parcel changes hands at the first house; the second slot may stay empty if one monster can do it all.\n\nWhen the road forks, choose before the carrier gets there: the short cut, or the long way round where a lost stamp lies.\n\nA delivery that goes wrong keeps the parcel. Try another crew."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/LilitaOne-Regular.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 700), UI.weight(body, 800), display, 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0

	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"hub": load("res://scenes/hub.tscn"),
			"assign": load("res://scenes/assign.tscn"),
			"delivery": load("res://scenes/delivery.tscn"),
			"results": load("res://scenes/results.tscn"),
			"crew": load("res://scenes/crew.tscn"),
		},
		"first": "home",
		"bg": Pal.PARCHMENT,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Monster Mail %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Monster Mail\nGame design, code, art and sound are original to this project.\n\nFonts: Nunito and Lilita One, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


## Pause menu of a delivery. Starting over or giving up abandons the attempt: it pays nothing.
func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	if App.current != null and App.current.has_method("restart"):
		m.add_action("Change the crew", "secondary", func() -> void:
			var sure: bool = await App.confirm("Call the carrier back?", "This attempt ends here. The parcel goes back to the post office and you can send a different crew.", "Call back", "Keep going")
			if sure and App.current != null and App.current.has_method("restart"):
				App.current.call("restart"), "retry", "PauseRestart")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Back to the map", "ghost", func() -> void:
		if App.current != null and App.current.has_method("leave_to_home"):
			App.current.call("leave_to_home")
		else:
			App.go("hub", {}), "map", "PauseHome")
	return m
