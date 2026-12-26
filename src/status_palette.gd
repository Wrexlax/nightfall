class_name StatusPalette
extends RefCounted
## The menu's status icons (battery, heat, signal bars) share these colours,
## so side by side they read as one set.

const WHITE := Color(1, 1, 1, 0.85)       # all well: the menu buttons' text white
const AMBER := Color(1.0, 0.72, 0.25, 1.0) # attention
const RED := Color(1.0, 0.4, 0.35, 1.0)    # trouble
const GREEN := Color(0.45, 0.95, 0.55, 1.0) # charging
const NO_READING := Color(1, 1, 1, 0.5)    # nothing to show yet
## The unlit part of an icon (empty bars, the gauge's track): its colour at this opacity.
const TRACK_ALPHA := 0.22

static func track(color: Color) -> Color:
	return Color(color.r, color.g, color.b, TRACK_ALPHA)
