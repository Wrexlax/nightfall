#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
NIGHTFALL_TEST_DATA_ROOT="${NIGHTFALL_TEST_DATA_ROOT:-${TMPDIR:-/tmp}/nightfall-gdscript-tests}"

if [[ -n "${NIGHTFALL_GODOT_EDITOR:-}" ]]; then
	NIGHTFALL_TEST_GODOT="$NIGHTFALL_GODOT_EDITOR"
elif command -v godot >/dev/null 2>&1; then
	NIGHTFALL_TEST_GODOT="$(command -v godot)"
else
	NIGHTFALL_TEST_GODOT="/var/home/tyrone/Applications/Godot_v4.7-stable_linux.x86_64"
fi

if [[ ! -x "$NIGHTFALL_TEST_GODOT" ]]; then
	echo "Godot executable not found: $NIGHTFALL_TEST_GODOT" >&2
	echo "Set NIGHTFALL_GODOT_EDITOR to a Godot 4.7 executable." >&2
	exit 1
fi

mkdir -p "$NIGHTFALL_TEST_DATA_ROOT"

tests=(
	"test/test_stream_launch_failure.gd"
	"test/test_primary_controller_shortcuts.gd"
	"test/test_startup_hand_fallback.gd"
	"test/test_pcvr_stream_telemetry.gd"
	"test/test_pcvr_timing_policy.gd"
	"test/test_pcvr_stream_settings.gd"
	"test/test_pcvr_menu.gd"
	"test/test_pcvr_session.gd"
	"test/test_meteor_xr_control.gd"
	"test/test_pcvr_app_library.gd"
	"test/test_xr_diagnostic_ledger.gd"
	"test/test_pcvr_test_controller.gd"
	"test/test_pcvr_workspace_handover.gd"
	"test/test_pcvr_wristwatch.gd"
	"test/test_composition_layer_order.gd"
	"test/test_browser_depth_policy.gd"
	"test/test_screen_primary_selection.gd"
	"test/test_stream_browser_workspace.gd"
	"test/test_screen_tab_hit_physics.gd"
	"test/test_screen_tab_strip.gd"
	"test/test_browser_gamepad.gd"
	"test/test_browser_presentation_isolation.gd"
	"test/test_shared_screen_controls.gd"
	"test/test_depth_welcome_restore.gd"
	"test/test_app_settings.gd"
	"test/test_ai3d_defaults.gd"
	"test/test_menu_schema.gd"
	"test/test_menu_sliders.gd"
	"test/test_localization.gd"
	"test/test_licences.gd"
	"test/test_ui_tooltips.gd"
	"test/test_performance_telemetry.gd"
	"test/test_ai3d_adaptive_pacer.gd"
	"test/test_welcome_screen.gd"
	"test/test_app_numbers.gd"
	"test/test_session_lifecycle.gd"
	"test/test_monitor_grid.gd"
	"test/test_screen_registry.gd"
	"test/test_screen_shortcut_bar.gd"
	"test/test_virtual_keyboard.gd"
	"test/test_screen_layout.gd"
	"test/test_monitor_presets.gd"
	"test/test_video_presentation.gd"
	"test/test_native_xr_screens.gd"
	"test/test_meteor_client.gd"
	"test/test_meteor_host_pairing.gd"
	"test/test_controller_layout.gd"
	"test/test_hand_aim.gd"
	"test/test_pointer_input.gd"
	"test/test_cursor_visibility.gd"
	"test/test_frame_colors.gd"
	"test/test_frame_cursors.gd"
	"test/test_frame_follow_asleep.gd"
	"test/test_frame_pc_mouse.gd"
	"test/test_frame_start_settings.gd"
	"test/test_frame_color_picker.gd"
	"test/test_host_permissions.gd"
	"test/test_refresh_rates.gd"
	"test/test_usb_link.gd"
	"test/test_passthrough_fade.gd"
	"test/test_voice_commands.gd"
	"test/test_voice_sentences.gd"
	"test/test_frame_5j.gd"
	"test/test_frame_5r.gd"
	"test/test_frame_hidden_hand.gd"
	"test/test_frame_5t.gd"
	"test/test_frame_6f.gd"
	"test/test_frame_6l.gd"
	"test/test_frame_6n.gd"
	"test/test_frame_6o.gd"
	"test/test_frame_6p.gd"
	"test/test_frame_6q.gd"
	"test/test_frame_6r.gd"
	"test/test_frame_6s.gd"
	"test/test_frame_6x.gd"
	"test/test_frame_7b.gd"
	"test/test_frame_7k.gd"
	"test/test_frame_7z.gd"
	"test/test_frame_8a.gd"
	"test/test_frame_8b.gd"
	"test/test_frame_8h.gd"
	"test/test_custom_macros.gd"
	"test/test_frame_8i.gd"
	"test/test_frame_8l.gd"
	"test/test_frame_8o.gd"
	"test/test_frame_8r.gd"
	"test/test_frame_8v.gd"
	"test/test_frame_8w.gd"
	"test/test_frame_8z.gd"
	"test/test_frame_9b.gd"
	"test/test_frame_9c.gd"
	"test/test_frame_9d.gd"
	"test/test_frame_9k.gd"
	"test/test_frame_9m.gd"
	"test/test_frame_9n.gd"
	"test/test_frame_9o.gd"
	"test/test_frame_9y.gd"
	"test/test_notice_layers.gd"
	"test/test_clipboard_sharing.gd"
	"test/test_frame_node_search.gd"
	"test/test_frame_scan_hold.gd"
	"test/test_frame_wifi_return.gd"
	"test/test_frame_steamvr_view.gd"
	"test/test_frame_window_hider.gd"
	"test/test_content_tabs.gd"
	"test/test_screen_sources.gd"
	"test/test_browser_prototype.gd"
	"test/test_primary_media.gd"
	"test/test_browser_close.gd"
	"test/test_dev_bridge.gd"
	"test/test_native_stream_shutdown.gd"
)

for test_file in "${tests[@]}"; do
	test_name="$(basename "$test_file" .gd)"
	output_file="$NIGHTFALL_TEST_DATA_ROOT/$test_name.out"
	log_file="$NIGHTFALL_TEST_DATA_ROOT/$test_name.log"
	user_data_dir="$NIGHTFALL_TEST_DATA_ROOT/user-data-$test_name"
	mkdir -p "$user_data_dir"

	echo "Running $test_file"
	if ! XDG_DATA_HOME="$user_data_dir" "$NIGHTFALL_TEST_GODOT" \
		--headless \
		--xr-mode off \
		--log-file "$log_file" \
		--path "$PROJECT_ROOT" \
		--script "$test_file" 2>&1 | tee "$output_file"; then
		echo "$test_file exited unsuccessfully" >&2
		exit 1
	fi

	# GDScript assertions are reported as script errors but Godot can still exit
	# with status zero. Treat either marker as a failed test explicitly.
	if grep -qE "SCRIPT ERROR:|Assertion failed" "$output_file"; then
		echo "$test_file reported a script failure" >&2
		exit 1
	fi
done

echo "All GDScript test scripts passed"
