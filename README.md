# Monster Mail

**[Play it in your browser](https://harry0052.github.io/monster-mail/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original route-planning delivery game for phones, built with **Godot 4.7**
and GDScript.

You run a tiny post office whose couriers are monsters. Every parcel's route is
drawn as a little toy-box diorama, and what stands in the way is plain to see:
a canyon needs a flier, a river a swimmer, a hill a tunneller. Pick the crew,
press START and watch them go - the parcel changes hands at the first house,
and at the fork you choose the short cut or the long way round, where a lost
stamp lies. Earn stamps, recruit new monsters, train them, and fill the
address book.

Portrait, fully offline. No accounts, ads, analytics or purchases.

| Home | The post round | Choose the crew | The fork | Delivered | Over the canyon | Stopped | The crew |
|---|---|---|---|---|---|---|---|
| ![Home](store/screenshots/01_home.png) | ![Map](store/screenshots/02_post_round.png) | ![Crew](store/screenshots/03_choose_the_crew.png) | ![Fork](store/screenshots/04_the_fork.png) | ![Delivered](store/screenshots/05_delivered.png) | ![Canyon](store/screenshots/06_over_the_canyon.png) | ![Stopped](store/screenshots/07_stopped.png) | ![Crew](store/screenshots/08_crew.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:** automated tests of the delivery rules (who may be sent,
  what stops a carrier, the hand-over, the fork, the clock, rewards, save
  repair); an automated play-through that drives every screen with real touch
  input at four screen sizes, with larger text, and on a notched phone; a
  20-minute random-input soak; a sweep that simulates every crew on every
  parcel; and a debug Android build. Numbers and raw evidence are in
  [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:** play on a physical phone or tablet (how dragging a
  monster card feels under a real thumb), frame rate on real hardware, and how
  the sound actually sounds (it is synthesised by code and has not been
  listened to by a person). See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md) for
  the device checklist to run before publishing.
- **Needs you:** developer accounts, signing keys, a final bundle identifier and
  the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

1. **Pick a parcel.** The map shows six addresses on three routes. The first
   three are short trips that teach one ability each; three more open with the
   branch office once three parcels are delivered.
2. **Read the route.** Each obstacle carries the symbol of the ability it asks
   for. The parcel card says who it is for, the time limit ("on time") and the
   time for the Swift star.
3. **Choose the crew.** Drag a monster card into a route slot, or tap the card.
   A trip with two slots changes hands at the first house: the first slot
   carries it there, the second carries it on. The second slot may stay empty
   if one monster can do the whole trip.
4. **Press START** and watch. Before the carrier reaches the fork, choose the
   **short cut** (it needs an ability) or the **long way round** (plain road,
   with a lost stamp on it). The choice can be changed until the carrier gets
   there.
5. **Results.** A delivery that is stopped or late keeps the parcel: nothing is
   lost, the screen says exactly what stopped it, and TRY AGAIN goes straight
   back to the crew.

### Who can cross what

| Ground | Needs | Monsters |
|---|---|---|
| Road | nothing | everyone |
| Canyon | fly | Flit, Skimmer, Drillbat |
| River | swim | Paddle, Skimmer, Mudskip |
| Hill | tunnel | Burrow, Mudskip, Drillbat |

Flit, Paddle and Burrow are on the crew from the start. Skimmer (fly + swim,
20 stamps), Mudskip (swim + tunnel, 28) and Drillbat (tunnel + fly, 36) are
recruited. Rivers slow a carrier down, canyons are quick to fly over, and
tunnelling is slow.

### Stars and stamps

Each parcel has three stars: **Swift** (within its par time), **First try**
(delivered without a failed attempt on that visit) and **Lost stamp** (picked
up on the way). The first delivery of a parcel pays 6 stamps and each star 4,
once. Delivering again pays only stars not yet earned. A delivery abandoned
from the pause menu pays nothing. Stamps recruit monsters and buy training
stars (6, 10, 14 stamps), each making a monster 12% faster.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

On a desktop the mouse acts as a single finger.

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. Run a subset with
`-- --only=<text>`, for example `-- --only=test_delivery`.

The automated play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/mail-shots 390x844
```

It writes screenshots and a `report.json` to the output folder and exits
non-zero on any failure or engine error. `tools/collect_evidence.sh` runs
everything and refreshes `docs/evidence/`; `tools/make_test_report.py` then
rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, hub, assign, delivery, results, crew (thin wrappers around scripts/ui)
scripts/core/           boot, palette, content loading, the save model (crew roster, stamp wallet)
scripts/game/           route graph, delivery simulation, crew solver, run session (no rendering code)
scripts/ui/             screens, the isometric route view, cards, slots and all drawing code
kit/                    shared foundation: save file, audio, screen flow, widgets, test tools
data/                   tuning.json, monsters.json, routes.json, parcels.json
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (audio, icons, delivery sweep, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

How the blueprint's subsystems map to code:

| Subsystem | Where |
|---|---|
| RouteGraph | `data/routes.json`, read into `RouteGraph` (`scripts/game/route_graph.gd`) |
| MonsterAbilityData | `data/monsters.json`; `GameData.carrier` (speed with training) |
| AssignmentValidator | `DeliverySim.check_crew` and `slots`; used by `RunSession.start` |
| DeliverySimulation | `DeliverySim` (fixed 1/60 s steps: legs, hand-over, fork, stops, clock) |
| CrewRoster | `Progress.recruit`, `train`, `owned`, `stars_of` |
| StampWallet | `Progress.bank` (pays once per attempt id), `begin_attempt` |
| SaveV1 | `Progress.DEFAULTS`, `SAVE_VERSION`, `sanitize` |

The delivery rules never touch nodes: `DeliverySim` is stepped at a fixed rate
and reports events, so the same crew gives the same delivery at any frame rate,
and the whole content can be simulated in a test.

## Tuning and content

- Terrain speeds, time windows, rewards and training live in
  `data/tuning.json`; the monsters in `data/monsters.json`; the three routes
  (nodes, edges and what each edge is made of) in `data/routes.json`; parcels,
  time limits, par times and where the lost stamp lies in `data/parcels.json`.
- After changing any of them, check that every parcel can still be delivered
  with the three starters and every star earned:

```bash
godot --headless --path . --script res://tools/delivery_report.gd
```

  It simulates every crew and both ways at every fork on every parcel and
  rewrites `docs/delivery_report.txt`.
- Sound is rendered by `tools/make_audio.py` (needs `numpy`, `scipy`,
  `soundfile`). Icons are rasterised from `icon.svg` by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, code, art and audio in this repository are original to this
project. See [LICENSE.md](LICENSE.md) for terms and third-party notices
(Godot Engine, and the Nunito and Lilita One fonts under the SIL Open Font
License). The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
