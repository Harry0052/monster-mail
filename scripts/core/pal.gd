class_name Pal
extends RefCounted
## Monster Mail palette. The four blueprint tokens are PARCHMENT, PURPLE, TEAL
## and CORAL; the rest are derived to sit with them.

const PARCHMENT := Color("E8CF9E")
const PURPLE := Color("5846A7")
const TEAL := Color("60BFB0")
const CORAL := Color("F47C66")

const INK := Color("2E2552")
const INK_SOFT := Color("6B6190")
const CREAM := Color("FBF3DF")
const PARCHMENT_DEEP := Color("D4B67C")
const PARCHMENT_PALE := Color("F3E4BF")
const PURPLE_DEEP := Color("3F3180")
const PURPLE_PALE := Color("D9D2F2")
const TEAL_DEEP := Color("3E9A8C")
const TEAL_PALE := Color("CFEDE7")
const CORAL_DEEP := Color("D85A45")
const GOLD := Color("F2B33D")
const GRASS := Color("9CC97A")
const GRASS_DEEP := Color("7BAF5C")
const WATER := Color("5FB4E0")
const WATER_DEEP := Color("3E8FC0")
const ROCK := Color("9A8C7A")
const ROCK_DEEP := Color("75695A")
const SHADOW := Color("3A2F5E")
const WHITE := Color("FFFFFF")

const TERRAIN := {"road": PARCHMENT_DEEP, "canyon": Color("8A5A44"), "river": WATER, "hill": GRASS_DEEP}
const ABILITY := {"fly": TEAL, "swim": WATER, "tunnel": CORAL}


static func ui() -> Dictionary:
	return {
		"bg": PARCHMENT,
		"surface": CREAM,
		"surface_alt": PURPLE_PALE,
		"primary": PURPLE,
		"on_primary": CREAM,
		"accent": TEAL,
		"on_accent": INK,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL_DEEP,
		"success": TEAL_DEEP,
		"outline": Color(INK.r, INK.g, INK.b, 0.2),
	}
