# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never run on a physical phone or tablet. | Dragging a monster card into a slot and pressing the fork buttons in time depend on feel. Everything was tested with scripted touches on a software renderer. | Run `docs/MANUAL_TEST.md` on real devices. |
| 2 | Audio has not been listened to by a person. | All sounds and the village tune are synthesised by code and checked only numerically (levels, length, loop seam). | Listen on a phone speaker and headphones; tune `tools/make_audio.py` or replace files in `assets/audio`. |
| 3 | Bundle identifier is a placeholder (`com.harry0052.monstermail`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 4 | Only a debug-signed APK was built. | Store builds need a release keystore (Android App Bundle) and a Mac with Xcode (iOS). | Follow `docs/EXPORT.md`. |
| 5 | The launch content is small: six parcels on three routes. | The blueprint's first playable asks for one district and three monster types; recruits, training and the three stars add replay, but a player who earns every star is done in one or two sittings. | Add routes and parcels in `data/` (the sweep in `tools/delivery_report.gd` checks each one is deliverable). |

## P2

| # | Issue | Notes |
|---|---|---|
| 6 | The pace has only been checked by simulation. | `docs/delivery_report.txt` shows every parcel deliverable with the starters and every star reachable; whether par times feel fair to people is unknown. |
| 7 | Stamps can run past what there is to buy. | After everything is recruited and trained, stamps have no further use. |
| 8 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 9 | Shape edges are not anti-aliased (the Compatibility renderer has no 2D MSAA). | Slightly visible on low-density tablets. |
| 10 | One music loop for the whole game. | |
| 11 | English only. | All text is in code and data; no localisation tables yet. |
| 12 | On a tablet the route diorama is drawn at its largest tile size and leaves space around it. | It stays readable; the layout is not tablet-specific. |
| 13 | The debug APK manifest lists `android.permission.DUMP` (from Godot's debug template). | Confirm it is absent from the release build's manifest before upload. |
| 14 | Safe-area insets were only exercised with simulated values. | Real cut-out shapes should be checked on a notched device. |
| 15 | A delivery cannot be sped up. | The longest trips take up to about 20 seconds; a fast-forward button may be wanted for replays. |
