extends SceneTree
# A saved app list that holds a host's stand-in ("     Desktop") beside the real
# Desktop: the stand-in is never shown or launched, and a refused number is
# never tried twice in one start.
const STAND_IN := 1894312269
const REAL := STAND_IN ^ 0x40000000

func _init():
	var both := [{"name": "     Desktop", "id": STAND_IN}, {"name": "  Resume", "id": 5},
		{"name": "Desktop", "id": REAL}, {"name": "Steam Big Picture", "id": 7}]
	for list in [both, [both[2], both[3], both[0], both[1]]]:
		var apps := WelcomeScreen.order_apps(list)
		assert(apps.size() == 2 and apps[0]["name"] == "Desktop" and apps[0]["id"] == REAL)
		assert(WelcomeScreen.untried_app_id(list, "     Desktop", [STAND_IN]) == REAL)
		assert(WelcomeScreen.untried_app_id(list, "Desktop", [REAL]) == -1)
	# Renumbered: the other number is tried, a refused one isn't repeated.
	var renumbered := [{"name": "Desktop", "id": 1}, {"name": "Desktop", "id": 2}]
	assert(WelcomeScreen.untried_app_id(renumbered, "Desktop", [2]) == 1)
	assert(WelcomeScreen.untried_app_id(renumbered, "Desktop", [1, 2]) == -1)
	# Zero-width order marks (a host option) leave the name; the app stays.
	assert(WelcomeScreen.order_apps([{"name": "\u200b\u200cDesktop", "id": 3}])[0] == {"name": "Desktop", "id": 3})
	print("test_app_numbers passed")
	quit()
