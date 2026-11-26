# Manual test plan (physical devices)

Automated tests cover the rules, the save file and a scripted play-through.
They cannot judge feel, frame rate, sound or real fingers. Run this list on
real hardware before publishing. Mark each line PASS / FAIL and note the
device.

Suggested devices: one small Android phone (about 5.5", mid-range), one recent
iPhone with a notch or Dynamic Island, and one tablet if you intend to support
tablets.

## Install and first launch

- [ ] Fresh install starts with no network connection and reaches the home screen.
- [ ] Nothing important sits under the notch, status bar or home indicator.
- [ ] PLAY opens the map; the first address is the only one waiting.
- [ ] A new player drags Flit into the slot and presses START without being told anything (watch, do not coach).
- [ ] The player understands from the route alone why Paddle or Burrow would not get across the canyon.

## Core feel

- [ ] The route diorama is readable at a glance on the small phone: road, canyon, river, hill, houses, the lost stamp.
- [ ] The ability symbols above obstacles match the symbols on the monster cards, and are told apart without colour.
- [ ] Dragging a card lifts it after a short move; the slot under the finger lights up and so does its leg of the route.
- [ ] Tapping a card puts it in the next free slot; tapping it again takes it out.
- [ ] A crew that cannot start says why in the note above START.
- [ ] During a delivery the carrier is easy to follow; flying, swimming and tunnelling each look and sound different.
- [ ] The hand-over at the first house is noticed.
- [ ] The fork buttons are big enough and there is time to press them; the planned way shows on the route.
- [ ] A stopped delivery is read and understood, and nobody thinks they lost something.
- [ ] Frame rate looks smooth during a delivery.

## Interruptions

- [ ] Phone call / notification shade during a delivery: the game is paused when you return; the clock did not run.
- [ ] Press the home button during a delivery, wait two minutes, reopen: the pause menu is showing.
- [ ] Force-close the app during a delivery and reopen: no stamps were paid for it, the parcel is still waiting.
- [ ] Android back button: pauses a delivery, closes dialogs, goes back one screen, leaves the app from home.
- [ ] Rotate the device: the game stays in portrait.

## Settings

- [ ] Music and sound sliders change volume independently; both at zero is silent.
- [ ] Vibration off stops all vibration.
- [ ] Reduce motion stills the bobbing, the river and the confetti; the game is still fully playable.
- [ ] Larger text applies on the next screen and nothing is clipped.
- [ ] How to play opens the short guide.
- [ ] Reset progress asks first, then starts a new round but keeps settings.
- [ ] Privacy and Credits & licences open and scroll.

## Progress

- [ ] Each delivery pays what the results screen says, once; delivering again pays only new stars.
- [ ] The branch office opens after three deliveries.
- [ ] Recruiting and training cost what the buttons say, once.
- [ ] Close and reopen the app at several points: crew, training, stamps, stars and the address book are all as they were.

## Sound (not yet reviewed by ear)

- [ ] Music loops without a gap or click, and is pleasant over ten minutes.
- [ ] The "stopped" and "too late" sounds are gentle - nothing here should feel like a punishment.
- [ ] No effect is harsh or too loud relative to the others.
