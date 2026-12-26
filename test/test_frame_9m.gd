extends SceneTree

# Steam Frame 9m: "Back to Desktop" on the connection screen, and no PCVR
# link in the Frame's menu (the headset's part of PC VR isn't in this build).

func _init() -> void:
	var apps := WelcomeScreen.order_apps([
		{"name": "Hades II", "id": 5}, {"name": "Steam Big Picture", "id": 2},
		{"name": " Desktop ", "id": 1}, {"name": "Dome Keeper", "id": 9}])
	assert(WelcomeScreen.desktop_index(apps) == 0, "Desktop is found, and order_apps() has put it first")
	assert(WelcomeScreen.desktop_index([{"name": "Hades II", "id": 5}]) == -1)
	assert(WelcomeScreen.desktop_index([]) == -1)
	var ws := FileAccess.get_file_as_string("res://src/welcome_screen.gd")
	assert(ws.contains('desktop_btn.name = "WelcomeDesktopBtn"') and ws.contains("desktop_btn.button_down.connect(func(): select_desktop())"))
	assert(ws.count("refresh_desktop_btn()") >= 5, "kept in step wherever the App button changes")
	var ui := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	var at := ui.find("func pcvr_settings_available() -> bool:")
	assert(at >= 0 and ui.substr(at, 400).contains('if main.get("device_is_steam_frame") == true:\n\t\treturn false'))
	print("All frame 9m tests passed")
	quit()
