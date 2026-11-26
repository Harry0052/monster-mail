"""Renders every sound in assets/audio for Monster Mail.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the music loop is stereo Ogg Vorbis.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 74  # D5 - the village tune is in D major, so every chime agrees with the music
fx = ak.SFX(key=KEY, voice="xylo", scale="major")
low = ak.SFX(key=KEY - 12, voice="pizz", scale="major")
bell = ak.SFX(key=KEY, voice="bell", scale="major")


def mono(parts):
    return ak._mono(parts)


SOUNDS = {
    # --- interface (tap layer)
    "tap": (low.tap(), dict(loud_db=-19)),
    "back": (low.back(), dict(loud_db=-19)),
    "toggle_on": (low.toggle(True), dict(loud_db=-19, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-19, max_len=0.25)),
    "pop": (fx.pop(1), dict(loud_db=-20, max_len=0.2)),
    "place": (mono([(fx.stamp(), 0.0, -2.0), (fx.pop(0), 0.02, -6.0)]), dict(loud_db=-18, max_len=0.3)),
    "start": (mono([(fx.mallet(0), 0.0, 0.0), (fx.mallet(4), 0.09, 0.0)]), dict(loud_db=-17, max_len=0.6)),
    "fork": (mono([(fx.tick(), 0.0, 0.0), (fx.tick(), 0.12, 0.0)]), dict(loud_db=-18, max_len=0.4)),
    # --- on the road (ambience of a delivery)
    "swoop": (fx.whoosh(True), dict(loud_db=-18, max_len=0.6)),
    "splash": (fx.splash(), dict(loud_db=-18, max_len=0.7)),
    "dig": (mono([(fx.dig(), 0.0, 0.0), (fx.dig(), 0.09, -2.0), (fx.crumble(), 0.05, -8.0)]), dict(loud_db=-18, max_len=0.6)),
    "handoff": (mono([(fx.pop(0), 0.0, 0.0), (fx.pop(2), 0.08, 0.0)]), dict(loud_db=-18, max_len=0.4)),
    # --- success layer
    "dropoff": (mono([(bell.chime(0), 0.0, 0.0), (bell.chime(2), 0.1, 0.0)]), dict(loud_db=-16, max_len=0.8, verb=0.2)),
    "bonus": (bell.coin(), dict(loud_db=-16, verb=0.15)),
    "delivered": (bell.success(), dict(loud_db=-15, verb=0.25)),
    "win": (bell.win(), dict(loud_db=-15, verb=0.3)),
    "recruit": (bell.unlock(), dict(loud_db=-15, verb=0.25)),
    "train": (bell.star(1), dict(loud_db=-16, verb=0.2)),
    # --- failure layer (a failed delivery keeps the parcel: these are "oops", not doom)
    "nope": (low.error(), dict(loud_db=-22, max_len=0.3)),
    "blocked": (mono([(fx.thud(), 0.0, 0.0), (low.error(), 0.08, -3.0)]), dict(loud_db=-17, max_len=0.6)),
    "late": (mono([(bell.bellring(), 0.0, 0.0), (low.lose(), 0.25, -3.0)]), dict(loud_db=-16, max_len=1.2, verb=0.2)),
    "lose": (low.lose(), dict(loud_db=-18, max_len=0.9)),
}

# Ambience layer: a bouncy village tune, light enough to sit under the delivery sounds.
THEME = dict(
    bpm=104, root=50, mode="major", bars=16, seed=83, prog=[0, 4, 5, 3, 0, 4, 1, 4],
    reverb=dict(decay=1.2, bright=0.55, wet_db=-11), peak_db=-5.0,
    tracks=[
        dict(type="pad", gain=-27, send=0.4, kw=dict(cutoff=1500.0)),
        dict(type="bass", pattern="rootfifth", gain=-14),
        dict(type="arp", inst="pizz", pattern="broken8", gain=-18, oct=1, send=0.25),
        dict(type="melody", inst="xylo", style="calm", gain=-18, oct=1, send=0.3),
        dict(type="drums", pattern="shaker", gain=-21),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    print(f"{'sound':16s} {'sec':>5s} {'peak':>7s} {'rms':>7s} {'centroid':>9s}")
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")
    song = ak.Song(THEME).render()
    assert np.isfinite(song).all()
    ak.save_ogg(os.path.join(OUT, "theme.ogg"), song)
    st = ak.stats(song)
    print(f"{'theme (music)':16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")


if __name__ == "__main__":
    main()
