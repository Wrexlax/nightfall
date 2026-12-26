class_name AppSettings
extends RefCounted

## Typed, side-effect-free application settings.
##
## Runtime controllers may react to these values, but this object deliberately
## owns no UI nodes, renderer objects, persistence paths, or platform checks.
## Runtime code reads this store directly; main.gd does not mirror these values.

const APP_STATE_VERSION := 1

var host: HostSettings = HostSettings.new()

const DEFAULT_BEZEL_ENABLED := true
const DEFAULT_PASSTHROUGH_ENABLED := false
const DEFAULT_BACKGROUND_MODE := 0
const DEFAULT_SHARPEN_MODE := 0
const DEFAULT_BRIGHTNESS_PCT := 0
const DEFAULT_CONTRAST_PCT := 100
const DEFAULT_GAMMA_PCT := 100
const DEFAULT_AMBIENT_MODE := 0
const DEFAULT_AMBIENT_COLOR := 0
const DEFAULT_BROWSER_RESOLUTION := 0 # 0=1080p, 1=1440p
const DEFAULT_CURSOR_MODE := 1
const DEFAULT_POINTER_STEADY := 1
const DEFAULT_DOUBLE_CLICK_MODE := 0
const DEFAULT_MOUSE_FOLLOWS_POINTER := false
const DEFAULT_HIGH_REFRESH_RATES := false
const DEFAULT_PASSTHROUGH_FADE_PCT := 0
const DEFAULT_TRACKING_MODE := 0
const DEFAULT_CODEC_PREFERENCE := 1
const DEFAULT_GRID_MODE_ENABLED := true
const DEFAULT_PERFORMANCE_OVERLAY_ENABLED := false
const DEFAULT_AI_3D_GPU_PRIORITY := 0
const DEFAULT_AUTO_RECONNECT_ENABLED := true
const DEFAULT_QUICK_START_ENABLED := false
const DEFAULT_AUDIO_BOOST_DB := 0
const DEFAULT_IDLE_TIMEOUT_MIN := 0
const DEFAULT_PIPEWIRE_RESTORE_TOKEN := ""
const DEFAULT_USB_LINK_ENABLED := false
const DEFAULT_HDR_ENABLED := false
const DEFAULT_MICROPHONE_ENABLED := false
# Empty means "follow the OS language" (see Localization.resolve_language()).
const DEFAULT_LANGUAGE := ""

var bezel_enabled: bool = DEFAULT_BEZEL_ENABLED
var passthrough_enabled: bool = DEFAULT_PASSTHROUGH_ENABLED
var background_mode: int = DEFAULT_BACKGROUND_MODE
var sharpen_mode: int = DEFAULT_SHARPEN_MODE
var brightness_pct: int = DEFAULT_BRIGHTNESS_PCT
var contrast_pct: int = DEFAULT_CONTRAST_PCT
var gamma_pct: int = DEFAULT_GAMMA_PCT
var ambient_mode: int = DEFAULT_AMBIENT_MODE
var ambient_color: int = DEFAULT_AMBIENT_COLOR
var browser_resolution: int = DEFAULT_BROWSER_RESOLUTION
## Hidden draws no VR pointer on stream screens, for Mouse Follows Pointer,
## where the PC's own cursor already shows where you point.
const CURSOR_MODE_POINTER := 1
const CURSOR_MODE_HIDDEN := 2
var cursor_mode: int = DEFAULT_CURSOR_MODE
var pointer_steady: int = DEFAULT_POINTER_STEADY
var double_click_mode: int = DEFAULT_DOUBLE_CLICK_MODE
## Move the host cursor wherever the pointer is on the screen, without a click.
var mouse_follows_pointer: bool = DEFAULT_MOUSE_FOLLOWS_POINTER
## Offer the 200 and 207 Hz stream rates, which can glitch the headset.
var high_refresh_rates: bool = DEFAULT_HIGH_REFRESH_RATES
## How much to darken passthrough, in percent (PassthroughFade.FADE_VALUES).
var passthrough_fade_pct: int = DEFAULT_PASSTHROUGH_FADE_PCT
var tracking_mode: int = DEFAULT_TRACKING_MODE
var codec_preference: int = DEFAULT_CODEC_PREFERENCE
var grid_mode_enabled: bool = DEFAULT_GRID_MODE_ENABLED
var performance_overlay_enabled: bool = DEFAULT_PERFORMANCE_OVERLAY_ENABLED
var ai_3d_gpu_priority: int = DEFAULT_AI_3D_GPU_PRIORITY
var auto_reconnect_enabled: bool = DEFAULT_AUTO_RECONNECT_ENABLED
var quick_start_enabled: bool = DEFAULT_QUICK_START_ENABLED
## Stream audio gain in dB, one of SettingsPersistence.AUDIO_BOOST_VALUES.
var audio_boost_db: int = DEFAULT_AUDIO_BOOST_DB
## Diagnostic Android output: 0 native (default), 1 AudioTrack.
var android_audio_output: int = 0
var idle_timeout_min: int = DEFAULT_IDLE_TIMEOUT_MIN
var pipewire_restore_token: String = DEFAULT_PIPEWIRE_RESTORE_TOKEN
var usb_link_enabled: bool = DEFAULT_USB_LINK_ENABLED
## Ask the host for an HDR10 stream (10-bit, PQ) and tone-map it for the
## headset, instead of the host squashing its HDR desktop to SDR.
var hdr_enabled: bool = DEFAULT_HDR_ENABLED
## Steam Frame: ask the host to keep playing audio on the PC as well.
var play_audio_on_pc: bool = false
var show_controller_models: bool = true
# Steam Frame: a controller no hand is touching stops pointing while the
# pointer moves the PC's cursor (ControllerTouch). Set through Cursor Follow:
# Capacitive Touch (SettingsController.cycle_cursor_follow()).
var sleep_when_put_down: bool = true
## Steam Frame (Advanced Settings > Controllers & Cursor > Touch VR
## Cursor): what a controller no finger is on does with Capacitive Touch.
## 0 Hide: its pointer and cursor go away. 1 Dim: its pointer is off and
## its cursor is drawn faint, so you can see it's asleep. 2 Stay Active: it still
## points at Nightfall's own things (grab bar, icons, menu, keyboard); only
## the PC's cursor stops following it (XRInteraction.is_cursor_following()).
const PUT_DOWN_HIDDEN := 0
const PUT_DOWN_DIMMED := 1
const PUT_DOWN_STAYS := 2
var put_down_pointer: int = PUT_DOWN_DIMMED
var gamepad_face_swap: bool = false
var gamepad_layout: int = 0 # 0 Standard, 1 Swapped, 2 Custom (Buttons tab > Custom Gamepad)
var cursor_follow: bool = false
var show_pointer_ray: bool = true
## Steam Frame: the dark panel behind the icons under the screen (upstream's
## look). Off: no panel and the fainter icons the port had before 0.9.
var icon_backdrop: bool = true
## Steam Frame, Screen Res: false Full (layer pictures at the stream's size),
## true Auto (smaller while the screen looks small or far: EyeResolution).
var eye_resolution_auto: bool = false
## Steam Frame: Advanced Settings > Controllers & Cursor > Resting Circles. A
## faint circle where a controller that has been put down rests.
var rest_circles: bool = true
## Steam Frame: Advanced Settings > Controllers & Cursor > Controllers in Front.
## Off: the controllers are drawn in the 3D scene (behind the screens and
## panels, and faintly through the dark sky) instead of as layers.
var controllers_in_front: bool = true
## Steam Frame: Advanced Settings > Screen > Grab Bar. What stays
## visible under the main screen when it isn't pointed at: 0 nothing
## (Auto-Hide), 1 the bar, 2 the bar and the icons.
var frame_bar_show: int = 0
## Advanced > Cursor Size, percent of the usual size (50 to 250).
var frame_cursor_size_pct: int = 100
## Advanced > Controllers & Cursor > Beam Opacity: how solid the beam is at the
## controller, 10 to 100 percent in steps of 10.
const DEFAULT_BEAM_FADE_PCT := 50
var beam_fade_pct: int = DEFAULT_BEAM_FADE_PCT
## Beam Style (CompositionControllerRays.STYLES) and Beam Color (an index into
## main.ambient_colors, the Glow colours).
var beam_style: int = 0
var beam_color: int = 0
## Cursor Color: an index into main.ambient_colors (White first).
var cursor_color: int = 0
## Controller Color: 0 = Default (SteamVR's own), else 1 + an index into main.ambient_colors.
var controller_color: int = 0
## Colors, from the Hue and Shade sliders (SettingsController.color_pick()).
## Hue: 0-100 around the colour wheel, -2 Default (white; the controllers' own
## look), -3 Gray, or -1 while the sliders haven't been moved: the preset index
## above (cursor_color, beam_color, controller_color, ambient_color) decides.
## Tone, the Shade slider in half percents: 0 black, 100 the full colour, 200 white.
var cursor_hue: int = -1
var cursor_tone: int = 100
var beam_hue: int = -1
var beam_tone: int = 100
var controller_hue: int = -1
var controller_tone: int = 100
var glow_hue: int = -1
var glow_tone: int = 100
## The colour picker's exact colour ("#RRGGBB"), or "" while hue and tone
## decide. The nearest hue and tone are kept with it, for builds without it.
var cursor_hex: String = ""
var beam_hex: String = ""
var controller_hex: String = ""
var glow_hex: String = ""
## Beam Length: 0 Standard, 1 Adaptive (CompositionControllerRays.adaptive).
var beam_length: int = 0
## Controller Finish: 0 Matte, 1 Glossy, 2 Soft (matte plus an even glow).
var controller_finish: int = 0
## Steam Frame: Advanced Settings > Game Mode Ray. True: the pointer ray
## is hidden while a Game Controller mode is on (SettingsController.pointer_ray_shown).
var frame_pad_hides_ray: bool = false
## Steam Frame: Advanced Settings > Game Mode > Stick Click Shortcut.
## False: clicking both sticks never switches a Game Controller mode.
var frame_pad_stick_shortcut: bool = true
## Steam Frame: Advanced Settings > Game Mode > Gamepad Icon. True: the
## lone gamepad icon of a Game Controller mode stays visible.
var frame_pad_icon_always: bool = false
## Steam Frame: Control > Hide PC Cursor. True: the host has been asked to
## leave the PC's cursor out of the stream (SettingsController). Never saved,
## and Off at every stream start: a stream must not start without its
## cursor and leave someone wondering where it went.
var frame_hide_pc_cursor: bool = false
# Steam Frame: draw a flat screen in the 3D scene too (like a curved one)
# instead of as a SteamVR quad layer.
var frame_flat_3d: bool = false
# Steam Frame: the lighter minification filter for a screen drawn in the scene
# (stereo_screen_core's footprint_stream_fast). Measured on the headset with a
# 10 m wide curved screen: about 2 to 3 ms of GPU time per frame.
var frame_fast_filter: bool = true
## Steam Frame: Advanced Settings > Curved Screen (not offered). false (3D
## Scene): a curved main screen is drawn in the 3D scene. true (Layer): drawn
## sharp, each eye's view on a flat layer (FrameSharpCurve).
var frame_curved_layer: bool = false
## Steam Frame: Advanced Settings > Background Resolution, an index into
## SettingsController.BG_RES_WIDTHS (0 Auto).
var frame_bg_res: int = 0
## Picture > Resolution, an index into SettingsController.SCENE_RES_WIDTHS
## (0: SteamVR's setting, as before).
var frame_scene_res: int = 0
## The menu's heat icon (opens the Headset page): 0 Off, 1 Gauge, 2 Number.
var frame_heat_icon: int = 1
## Advanced Settings > Battery Icon: 0 Off, 1 Icon, 2 Number (the charge inside the icon).
var frame_battery_icon: int = 0
## Copy and paste between the headset and the PC during a stream.
var clipboard_sharing: bool = true
## A popup when the headset starts slowing a chip down for heat. Off by
## default: the headset slows itself down safely either way.
var frame_heat_warning: bool = false
# Steam Frame: 2x multisampling of the 3D scene (smooth edges on the curved
# screen and the controllers). It costs about 5 ms of GPU time per frame at
# 3408x3408 per eye (the budget at 72 Hz is 13.9 ms), so it is off unless
# asked for. Upstream has it off on Quest too.
# Steam Frame: the flat screen's layer pictures are drawn at the stream's
# size instead of always at 4K. See
# VRScreen.sf_match_stream.
var frame_layer_match_stream: bool = true
# Steam Frame: which on-headset depth model AI 3D uses when Meteor isn't
# making the depth (SettingsController.FRAME_DEPTH_LABELS).
# 2 is Headset: GPU (SettingsController.FRAME_DEPTH_GPU_MODEL), the choice
# for a new install: against Detail (0) on the same film it
# looks alike, uses about 2 W less, leaves the processor free and holds every
# display rate. A build without that engine or its files falls back to Detail
# by itself (SettingsController.frame_depth_model).
var frame_depth_model: int = 2
# Steam Frame: depth maps a second from the headset's own model (the AI 3D
# tab's Hz Cap there). Not the per-PC ai_3d_hz_cap: that one was hidden on the
# Frame and may hold anything.
# 0 is Auto (SettingsController.FRAME_DEPTH_RATE_AUTO), the default.
var frame_depth_rate: int = 0
# Steam Frame: keep to 90 fps while a camera add-on shows the room (Advanced
# Settings > Camera FPS Limit: 0 Auto, 1 On, 2 Off; see
# SettingsController.CAMERA_LIMIT_FPS).
var frame_camera_limit: int = 0
# Steam Frame: Advanced Settings > Background Safeguard. On: above
# SettingsController.ARTEMIS_MAX_HZ an Artemis background is shown as Black.
var frame_bg_rate_guard: bool = true
# Steam Frame: Advanced Settings > Performance > Performance Safeguards shows
# the Performance Safeguards section. Hidden: they act as their defaults
# (Camera FPS Limit Auto, Background Safeguard On), the choices kept.
var frame_safeguards_shown: bool = false
func camera_limit() -> int:
	return frame_camera_limit if frame_safeguards_shown else 0
func bg_rate_guard() -> bool:
	return frame_bg_rate_guard or not frame_safeguards_shown
# Steam Frame: the edges of the view are drawn at lower
# resolution (fixed foveated rendering). 0 Off, 1 Low, 2 Medium, 3 High.
var frame_foveation: int = 0
## Advanced Settings > Legacy Options. Hidden (the default): the Legacy section
## is hidden and its settings act as their defaults, so a choice made there by
## accident can't make things worse; the saved choices are kept for when it
## is shown again. Code reads those settings through the functions below.
var frame_legacy_shown: bool = false
func flat_3d() -> bool:
	return frame_legacy_shown and frame_flat_3d
func fast_filter() -> bool:
	return frame_fast_filter or not frame_legacy_shown
func bg_res() -> int:
	return frame_bg_res if frame_legacy_shown else 0
func scene_res() -> int:
	return frame_scene_res if frame_legacy_shown else 0
func foveation() -> int:
	return frame_foveation if frame_legacy_shown else 0
# Steam Frame sliders (0-100). Curve: 0 = flat; the cylinder radius is
# view distance x (1 + 3 x (1 - amount)), as in Moonlight XR. -1 = not set yet
# (derived once from the old Flat/Slight/Curved choice).
var frame_curve_amount: int = -1
var ambient_strength: int = 50
var ambient_size: int = 35
# Steam Frame: show the area beside the keyboard's keys (hidden by default).
var keyboard_trackpad: bool = false
# Steam Frame: which panel that area shows - 0 Trackpad, 1 Arrows, 2 Number pad, 3 Media, 4 Window keys.
var keyboard_panel: int = 0
## The Win panel shows your Custom Shortcuts, not Windows' own shortcuts.
var keyboard_win_custom: bool = false
# Steam Frame: controller vibration - 0 Off, 1 Clicks (clicks and grabs), 2 Clicks + Hover.
var haptics: int = 1
# Steam Frame: keyboard Mic key - 0 = Nightfall voice typing, 1 = Windows dictation (Win+H).
var mic_key_mode: int = 0
# Steam Frame: the screen follows your view - 0 Off, 1 Level (stays upright), 2 Tilt (tilts with your head).
var head_lock: int = 0
var head_lock_last_on: int = 1
# Steam Frame: false (default) = put the screen in front of you at launch;
# true = keep it where it was last time, in room coordinates.
var keep_room_position: bool = false
# Steam Frame: SteamVR's room view (the Steam button pressed twice) also hides
# the screens, menu and keyboard (FrameWindowHider).
var hide_in_room_view: bool = false
## Cursor Type, Cursor Follow and Hide PC Cursor still go with the PC's host
## (FrameDefaults.apply_cursor), as on a new install. Off once one of them has
## been chosen, and for everyone who had settings before.
var frame_cursor_by_host: bool = false
# Steam Frame: how far away the screen starts (At Launch: In Front), in metres.
## 6 m for a first start.
const SCREEN_START_DISTANCE_DEFAULT := 6.0
const SCREEN_START_DISTANCE_MIN := 1.0
const SCREEN_START_DISTANCE_MAX := 10.0
var screen_start_distance: float = SCREEN_START_DISTANCE_DEFAULT
# Steam Frame: voice commands only run when they start with "Nightfall".
var voice_require_prefix: bool = false
## Steam Frame: Off types everything that is said; nothing is run as a command.
var voice_commands: bool = true
# Steam Frame: a short popup confirms each voice command.
var voice_confirm: bool = true
# Steam Frame voice typing: which speech model listens. 0 Base (142 MB),
# 1 Small (466 MB: hears more correctly, takes about
# three times the work). Falls back to Base when the file isn't installed.
var voice_model: int = 0
# Steam Frame: slow the headset's depth model right down while voice typing
# works a clip out (Advanced Settings > Faster Voice Typing).
var frame_voice_eases_depth: bool = true
## Voice typing's threads and Smooth Video (the PC's pictures shown at an even
## pace, a frame later). Neither is offered in the menu.
var frame_voice_threads: int = 3
var frame_smooth_video: bool = false
# Steam Frame: which of the headset's two links to the PC carry the picture
# and sound (FrameSecondLink.MODE_*): 0 both (Multi-Link), 1 Wi-Fi only,
# 2 the wireless adapter first (alone while its signal holds).
var frame_link_mode: int = 0
# Steam Frame: how weak the stream's Wi-Fi signal gets before a stronger node
# is looked for (FrameConnection.NODE_LEVELS): 0 When Very Weak,
# 1 When Weak, 2 When Fair, 3 No Wide Scans, 4 Default.
var node_switch_level: int = 4
# Steam Frame: Stream Connection was changed here and the PC's Meteor hasn't been told
# yet (no stream at the time), so its own older pick must not undo the change.
var frame_link_untold: bool = false
# Steam Frame: dragging the screen also moves the keyboard (its own bar moves just the keyboard).
var keyboard_follows_screen: bool = true
## Steam Frame: the AI 3D page's suggestion to install Meteor was clicked away.
var frame_meteor_hint_hidden: bool = false
# Steam Frame: Advanced Settings > Logging. Read by the launcher at the next
# start (nightfall.sh), which is what writes the log files; off on a new
# install (FrameDefaults), on for an install that never had the option.
var frame_logging: bool = true
# Steam Frame: saved default spots for the menu and keyboard, relative to you:
# [x, y, z, yaw, pitch] in a frame facing the screen. Empty = built-in spot.
var menu_spot: Array = []
var keyboard_spot: Array = []
## Send the headset microphone to Nightfall Frame Meteor (MeteorMicrophone).
var microphone_enabled: bool = DEFAULT_MICROPHONE_ENABLED
# Not reset with the other general settings: a settings reset should not
# switch the menus to another language.
var language: String = DEFAULT_LANGUAGE

func reset_display() -> void:
	bezel_enabled = DEFAULT_BEZEL_ENABLED
	passthrough_enabled = DEFAULT_PASSTHROUGH_ENABLED
	background_mode = DEFAULT_BACKGROUND_MODE
	sharpen_mode = DEFAULT_SHARPEN_MODE
	brightness_pct = DEFAULT_BRIGHTNESS_PCT
	contrast_pct = DEFAULT_CONTRAST_PCT
	gamma_pct = DEFAULT_GAMMA_PCT
	ambient_mode = DEFAULT_AMBIENT_MODE
	ambient_color = DEFAULT_AMBIENT_COLOR
	glow_hue = -1
	glow_tone = 100
	glow_hex = ""

func reset_general() -> void:
	browser_resolution = DEFAULT_BROWSER_RESOLUTION
	cursor_mode = DEFAULT_CURSOR_MODE
	pointer_steady = DEFAULT_POINTER_STEADY
	double_click_mode = DEFAULT_DOUBLE_CLICK_MODE
	mouse_follows_pointer = DEFAULT_MOUSE_FOLLOWS_POINTER
	high_refresh_rates = DEFAULT_HIGH_REFRESH_RATES
	passthrough_fade_pct = DEFAULT_PASSTHROUGH_FADE_PCT
	tracking_mode = DEFAULT_TRACKING_MODE
	codec_preference = DEFAULT_CODEC_PREFERENCE
	grid_mode_enabled = DEFAULT_GRID_MODE_ENABLED
	performance_overlay_enabled = DEFAULT_PERFORMANCE_OVERLAY_ENABLED
	ai_3d_gpu_priority = DEFAULT_AI_3D_GPU_PRIORITY
	auto_reconnect_enabled = DEFAULT_AUTO_RECONNECT_ENABLED
	quick_start_enabled = DEFAULT_QUICK_START_ENABLED
	audio_boost_db = DEFAULT_AUDIO_BOOST_DB
	android_audio_output = 0
	microphone_enabled = DEFAULT_MICROPHONE_ENABLED
	idle_timeout_min = DEFAULT_IDLE_TIMEOUT_MIN
	pipewire_restore_token = DEFAULT_PIPEWIRE_RESTORE_TOKEN
	usb_link_enabled = DEFAULT_USB_LINK_ENABLED
	hdr_enabled = DEFAULT_HDR_ENABLED
