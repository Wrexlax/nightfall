// Nightfall's icon in SteamVR's dashboard bar (Steam Frame port).
//
// SteamVR shows an icon in its dashboard bar for each "dashboard overlay" an
// OpenVR overlay app creates (Recline does this). Nightfall itself talks to
// SteamVR through OpenXR, which has no such thing, so this small helper does
// it: it registers itself with SteamVR (started with SteamVR from then on),
// puts Nightfall's icon in the bar, and starts Nightfall when the icon is
// chosen. Nothing else: it reads no input and draws one still picture.
//
//   nightfall-overlay               the icon (started by SteamVR, or by
//                                   nightfall.sh the first time)
//   nightfall-overlay --unregister  take it out of SteamVR again
//   nightfall-overlay --room-view PID
//                                   started by nightfall.sh beside Nightfall
//                                   (whether or not the icon is on): writes
//                                   SteamVR's room view (passthrough) going on
//                                   and off into Nightfall's log, and its
//                                   state into logs/room-view, until PID ends
//   nightfall-overlay --surroundings PID
//                                   started by nightfall.sh too: the Background
//                                   "SteamVR" (see surroundings())
//
// It is only kept running while the install folder holds the file
// "dashboard-icon" with "yes" in it (the installer's question); otherwise it
// takes itself out of SteamVR and exits.
//
// Built by steam-frame/build-frame.sh against Valve's OpenVR SDK
// (BSD 3-clause, LICENSE-openvr.txt in the package), whose libopenvr_api.so
// comes beside it.

#include <openvr.h>

#include <cerrno>
#include <chrono>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <dirent.h>
#include <fstream>
#include <limits.h>
#include <signal.h>
#include <sys/prctl.h>
#include <spawn.h>
#include <string>
#include <sys/stat.h>
#include <sys/wait.h>
#include <atomic>
#include <thread>
#include <unistd.h>
#include <fcntl.h>
#include <sys/file.h>

extern char **environ;

static const char *APP_KEY = "user.nightfall.dashboardicon";
static const char *OVERLAY_KEY = "nightfall.frame.dashboard";

static std::string g_log_path;
static void note(const char *fmt, ...);

// SteamVR shows its dashboard when an app starts
// (steamvr/startDashboardFromAppLaunch, one setting for every app). Switching
// it off around a start from the icon doesn't skip the dashboard's "Resume"
// page (the dashboard is already open when the icon is clicked), so that is
// not done; a file left by an older helper says the setting was switched off,
// and it is put back.
static const char *DASH_SECTION = "steamvr";
static const char *DASH_KEY = "startDashboardFromAppLaunch";
static std::string g_dash_restore_file;
static std::chrono::steady_clock::time_point g_dash_restore_at;
static bool g_dash_restore_pending = false;

static void dash_setting_back() {
	vr::EVRSettingsError se = vr::VRSettingsError_None;
	vr::VRSettings()->SetBool(DASH_SECTION, DASH_KEY, true, &se);
	unlink(g_dash_restore_file.c_str());
	g_dash_restore_pending = false;
	note("SteamVR's dashboard opens on app starts again (%d)", int(se));
}

static void note(const char *fmt, ...) {
	char text[1024];
	va_list args;
	va_start(args, fmt);
	vsnprintf(text, sizeof(text), fmt, args);
	va_end(args);
	fprintf(stderr, "[dashboard-icon] %s\n", text);
	if (g_log_path.empty())
		return;
	struct stat st;
	// A small log that can't grow: started afresh past 64 KB.
	const char *mode = (stat(g_log_path.c_str(), &st) == 0 && st.st_size > 65536) ? "w" : "a";
	FILE *f = fopen(g_log_path.c_str(), mode);
	if (!f)
		return;
	time_t now = time(nullptr);
	char when[32];
	strftime(when, sizeof(when), "%Y-%m-%d %H:%M:%S", localtime(&now));
	fprintf(f, "%s %s\n", when, text);
	fclose(f);
}

static std::string exe_dir() {
	char buf[PATH_MAX];
	ssize_t n = readlink("/proc/self/exe", buf, sizeof(buf) - 1);
	if (n <= 0)
		return ".";
	buf[n] = 0;
	std::string path(buf);
	return path.substr(0, path.rfind('/'));
}

static std::string read_first_line(const std::string &path) {
	std::ifstream f(path);
	std::string line;
	if (f)
		std::getline(f, line);
	while (!line.empty() && (line.back() == '\r' || line.back() == ' ' || line.back() == '\n'))
		line.pop_back();
	return line;
}

static bool enabled(const std::string &root) {
	return read_first_line(root + "/dashboard-icon") == "yes";
}

static std::string json_escape(const std::string &s) {
	std::string out;
	for (char c : s) {
		if (c == '"' || c == '\\')
			out += '\\';
		out += c;
	}
	return out;
}

static bool write_manifest(const std::string &path, const std::string &binary) {
	std::ofstream f(path);
	if (!f)
		return false;
	f << "{\n"
	  << "  \"source\": \"user\",\n"
	  << "  \"applications\": [{\n"
	  << "    \"app_key\": \"" << APP_KEY << "\",\n"
	  << "    \"launch_type\": \"binary\",\n"
	  // SteamVR on the Frame (linuxarm64) skips a manifest without a
	  // binary_path for its platform ("must specify binary_path for launch_type
	  // binary"), and joins the path to the manifest's folder, as apps' own
	  // manifests give it relative to themselves. So it is given relative (the
	  // manifest sits beside the helper).
	  << "    \"binary_path\": \"" << json_escape(binary) << "\",\n"
	  << "    \"binary_path_linux\": \"" << json_escape(binary) << "\",\n"
	  << "    \"binary_path_linuxarm64\": \"" << json_escape(binary) << "\",\n"
	  << "    \"is_dashboard_overlay\": true,\n"
	  << "    \"strings\": { \"en_us\": { \"name\": \"Nightfall\",\n"
	  << "      \"description\": \"Nightfall's icon in the dashboard: choose it to start Nightfall.\" } }\n"
	  << "  }]\n"
	  << "}\n";
	return bool(f);
}

// SteamVR's game page (the one with Resume) shows a gray box with the name
// unless told otherwise: SteamVR knows Nightfall as steam.app.<shortcut id>, and Steam
// lists only its own games, with their pictures, for SteamVR
// (config/steamapps.vrmanifest); a non-Steam shortcut isn't in it ("No
// manifest" in vrserver.txt). This manifest gives SteamVR that app key with
// the library pictures from the package. Empty when the id isn't known.
static std::string steam_app_id(const std::string &root) {
	std::string appid = read_first_line(root + "/.steam_entry");
	if (appid.empty() || appid.find_first_not_of("0123456789") != std::string::npos)
		return "";
	return appid;
}

static bool write_game_manifest(const std::string &path, const std::string &root, const std::string &appid) {
	unsigned long long gameid = (std::strtoull(appid.c_str(), nullptr, 10) << 32) | 0x02000000ULL;
	std::ofstream f(path);
	if (!f)
		return false;
	f << "{\n"
	  << "  \"source\": \"user\",\n"
	  << "  \"applications\": [{\n"
	  << "    \"app_key\": \"steam.app." << appid << "\",\n"
	  << "    \"launch_type\": \"url\",\n"
	  << "    \"url\": \"steam://rungameid/" << gameid << "\",\n"
	  << "    \"image_path\": \"" << json_escape(root + "/art/capsule.png") << "\",\n"
	  // The game page asks for the tall picture
	  // (/app/image?aspect=portrait), and SteamVR answers it with a redirect
	  // to image_path_capsule as a web address; a file path there goes
	  // nowhere. The plain image_path is a file SteamVR reads itself. One
	  // entry only (Steam imports SteamVR's apps, and a second entry would
	  // show in the library as a second "Nightfall"): its plain picture is
	  // the tall one, and the capsule address is SteamVR's own address for
	  // that same picture.
	  << "    \"image_path_capsule\": \"http://127.0.0.1:27062/app/image?app_key=steam.app." << appid << "\",\n"
	  << "    \"strings\": { \"en_us\": { \"name\": \"Nightfall (Unofficial Port)\" } }\n"
	  << "  }]\n"
	  << "}\n";
	return bool(f);
}

// Nightfall's own process ("Nightfall.arm64", the whole of a comm name).
static bool nightfall_running() {
	DIR *proc = opendir("/proc");
	if (!proc)
		return false;
	bool found = false;
	while (dirent *e = readdir(proc)) {
		if (e->d_name[0] < '0' || e->d_name[0] > '9')
			continue;
		if (read_first_line(std::string("/proc/") + e->d_name + "/comm") == "Nightfall.arm64") {
			found = true;
			break;
		}
	}
	closedir(proc);
	return found;
}

// The panel picture (overlay/panel.png) and its two small text choices under
// the logo, "Keep this icon" and "Remove this icon", in the picture's pixels
// from its top-left corner (text 314-487 and 556-765 across, 637-663 down,
// with a margin so a click near the words counts). Once "Keep" is chosen the
// panel is the logo alone (overlay/panel-logo.png) and never asks again.
static const float PANEL_W = 1060.0f, PANEL_H = 720.0f;
static bool on_text_row(float y_down) {
	return y_down >= 637.0f - 24.0f && y_down <= 663.0f + 24.0f;
}
static bool on_keep_text(float x, float y_down) {
	return on_text_row(y_down) && x >= 314.0f - 24.0f && x < 521.0f;
}
static bool on_remove_button(float x, float y_down) {
	return on_text_row(y_down) && x >= 521.0f && x <= 765.0f + 24.0f;
}

// How long Steam's client has been running, in seconds (-1: not found).
// Asked for in its first seconds, Steam can take a launch request and then
// sit on it for good: on Dec 14 a tap 9 s after Steam started stopped at
// Steam's pre-launch step ("waiting for user response to ShowInterstitials")
// and later taps were ignored until that launch was cancelled. Every launch
// asked for later went straight through.
static double steam_age_s() {
	std::ifstream up("/proc/uptime");
	double uptime = 0.0;
	if (!(up >> uptime))
		return -1.0;
	DIR *proc = opendir("/proc");
	if (!proc)
		return -1.0;
	double age = -1.0;
	const long hz = sysconf(_SC_CLK_TCK);
	while (dirent *e = readdir(proc)) {
		if (e->d_name[0] < '0' || e->d_name[0] > '9')
			continue;
		std::string dir = std::string("/proc/") + e->d_name;
		if (read_first_line(dir + "/comm") != "steam")
			continue;
		// Field 22 of stat, after the ")" that ends the name: start time in ticks.
		std::string stat = read_first_line(dir + "/stat");
		size_t close = stat.rfind(')');
		if (close == std::string::npos || hz <= 0)
			continue;
		const char *p = stat.c_str() + close + 2;
		for (int field = 3; field < 22 && *p; field++) {
			p = std::strchr(p, ' ');
			if (!p)
				break;
			p++;
		}
		if (!p || !*p)
			continue;
		double started = std::strtod(p, nullptr) / double(hz);
		double a = uptime - started;
		if (a >= 0.0 && (age < 0.0 || a > age))
			age = a; // the oldest steam process: the client itself
	}
	closedir(proc);
	return age;
}

// Steam is given this long after it starts before a launch is asked for.
static const double STEAM_SETTLE_S = 20.0;
static std::atomic<bool> g_launch_waiting{false};

static void ask_steam(const std::string &url);

static void start_nightfall(const std::string &root) {
	if (nightfall_running()) {
		note("chosen: Nightfall is running already");
		return;
	}
	if (g_launch_waiting.load()) {
		note("chosen: Nightfall's start is already waiting for Steam");
		return;
	}
	std::string appid = read_first_line(root + "/.steam_entry");
	if (appid.empty() || appid.find_first_not_of("0123456789") != std::string::npos) {
		note("chosen, but the Steam library entry isn't known (.steam_entry); run the installer again");
		return;
	}
	// Steam starts a shortcut by its game id: the shortcut's app id in the
	// top 32 bits, 0x02000000 below.
	unsigned long long gameid = (std::strtoull(appid.c_str(), nullptr, 10) << 32) | 0x02000000ULL;
	std::string url = "steam://rungameid/" + std::to_string(gameid);
	double age = steam_age_s();
	if (age >= 0.0 && age < STEAM_SETTLE_S) {
		int wait_s = int(STEAM_SETTLE_S - age + 0.999);
		note("chosen: Steam started %.0f s ago; asking it to start Nightfall in %d s", age, wait_s);
		g_launch_waiting = true;
		std::thread([url, wait_s] {
			std::this_thread::sleep_for(std::chrono::seconds(wait_s));
			if (!nightfall_running())
				ask_steam(url);
			g_launch_waiting = false;
		}).detach();
		return;
	}
	ask_steam(url);
}

static void ask_steam(const std::string &url) {
	pid_t pid = 0;
	int rc = ENOENT;
	for (const char *steam : { "/usr/bin/steam", "steam" }) {
		const char *argv[] = { steam, url.c_str(), nullptr };
		rc = posix_spawnp(&pid, steam, nullptr, nullptr, const_cast<char **>(argv), environ);
		if (rc == 0)
			break;
	}
	if (rc == 0) {
		note("chosen: asked Steam to start Nightfall (%s)", url.c_str());
		// Not waited on for long: the call hands the URL to the running Steam.
		std::thread([pid] { int status; waitpid(pid, &status, 0); }).detach();
	} else {
		note("chosen, but Steam couldn't be asked (%s)", strerror(rc));
	}
}

static int unregister(const std::string &manifest) {
	vr::EVRInitError err = vr::VRInitError_None;
	vr::VR_Init(&err, vr::VRApplication_Utility);
	if (err != vr::VRInitError_None) {
		note("--unregister: SteamVR isn't reachable (%s)", vr::VR_GetVRInitErrorAsEnglishDescription(err));
		return 1;
	}
	vr::VRApplications()->SetApplicationAutoLaunch(APP_KEY, false);
	vr::EVRApplicationError e = vr::VRApplications()->RemoveApplicationManifest(manifest.c_str());
	note("taken out of SteamVR (%d)", int(e));
	const std::string game = manifest.substr(0, manifest.rfind('/')) + "/nightfall-game.vrmanifest";
	// The game page picture's manifest is keyed to Nightfall's own app
	// (steam.app.<id>). Taken out while Nightfall runs, SteamVR stops applying
	// that app's settings, such as the display rate Nightfall asks for, until
	// Nightfall restarts. So while it runs, it stays; the next start of
	// Nightfall (nightfall.sh) takes it out.
	if (nightfall_running()) {
		note("Nightfall is running: game page picture left until it closes");
	} else if (access(game.c_str(), F_OK) == 0) {
		vr::VRApplications()->RemoveApplicationManifest(game.c_str());
		unlink(game.c_str());
	}
	vr::VR_Shutdown();
	return 0;
}

// --room-view: SteamVR's compositor sends VREvent_RoomViewShown/Hidden when
// its room view (the Steam button pressed twice) goes on and off. Test
//: written to Nightfall's log only; nothing acts on it yet. The
// first time each other kind of SteamVR event arrives it is noted too, in
// case room view turns out to show as something else.
static int room_view(const std::string &root, pid_t watched) {
	// Its own process name: switching the dashboard icon off stops the icon's
	// helper by name (pkill -x nightfall-overl), which took this one too.
	prctl(PR_SET_NAME, "nf-room-view", 0, 0, 0);
	vr::EVRInitError err = vr::VRInitError_None;
	vr::VR_Init(&err, vr::VRApplication_Background);
	if (err != vr::VRInitError_None) {
		printf("[ROOMVIEW] SteamVR isn't reachable (%s): not watched this run\n", vr::VR_GetVRInitErrorAsEnglishDescription(err));
		fflush(stdout);
		return 1;
	}
	const std::string state = root + "/logs/room-view";
	auto stamp = [] {
		static char t[24];
		timespec ts;
		clock_gettime(CLOCK_REALTIME, &ts);
		size_t n = strftime(t, sizeof(t), "%H:%M:%S", localtime(&ts.tv_sec));
		snprintf(t + n, sizeof(t) - n, ".%03ld", ts.tv_nsec / 1000000);
		return t;
	};
	auto write_state = [&](const char *v) {
		FILE *f = fopen(state.c_str(), "w");
		if (f) { fprintf(f, "%s\n", v); fclose(f); }
	};
	write_state("unknown");
	printf("[ROOMVIEW] %s watching SteamVR's room view\n", stamp());
	fflush(stdout);
	bool seen[2048] = {};
	// [COMPOSITOR]: SteamVR's own frame record, to catch the short
	// display blips that Nightfall's frames and SteamVR's session state don't
	// show. Each frame the compositor put on the display: dropped vsyncs (the
	// previous picture scanned out again), a frame shown on another vsync
	// than planned, a gap of 3+ refresh periods between frames, or the
	// compositor's own GPU work running over a period. A line each time
	// (at most 20 a second), and a summary every 10 s.
	float hz = vr::VRSystem() ? vr::VRSystem()->GetFloatTrackedDeviceProperty(vr::k_unTrackedDeviceIndex_Hmd, vr::Prop_DisplayFrequency_Float) : 0.0f;
	uint32_t last_index = 0;
	double last_time = 0.0;
	int poll = 0, lines_this_s = 0;
	time_t line_s = 0, sum_start = time(nullptr);
	bool timing_seen = false, timing_missing_noted = false;
	unsigned s_frames = 0, s_dropped = 0, s_mis = 0, s_twice = 0, s_gaps = 0;
	double s_max_gap = 0.0, s_max_gpu = 0.0;
	auto compositor_frames = [&] {
		vr::IVRCompositor *c = vr::VRCompositor();
		if (!c) return;
		static vr::Compositor_FrameTiming ft[48];
		for (auto &f : ft) f.m_nSize = sizeof(vr::Compositor_FrameTiming);
		const uint32_t n = c->GetFrameTimings(ft, 48);
		if (n == 0) {
			if (!timing_seen && !timing_missing_noted && time(nullptr) - sum_start > 10) {
				timing_missing_noted = true;
				printf("[COMPOSITOR] %s SteamVR gives no frame record to this helper: not logged this run\n", stamp());
			}
			return;
		}
		if (!timing_seen) {
			timing_seen = true;
			printf("[COMPOSITOR] %s frame record on (%.0f Hz)\n", stamp(), hz);
		}
		const float period = hz > 1.0f ? 1000.0f / hz : 11.1f;
		for (uint32_t i = 0; i < n; i++) {
			const vr::Compositor_FrameTiming &f = ft[i];
			if (f.m_nFrameIndex <= last_index) continue;
			const double gap = last_time > 0.0 ? (f.m_flSystemTimeInSeconds - last_time) * 1000.0 : 0.0;
			last_index = f.m_nFrameIndex;
			last_time = f.m_flSystemTimeInSeconds;
			s_frames++;
			s_dropped += f.m_nNumDroppedFrames;
			s_mis += f.m_nNumMisPresented;
			if (f.m_nNumFramePresents > 1) s_twice++;
			if (gap > s_max_gap) s_max_gap = gap;
			if (f.m_flCompositorRenderGpuMs > s_max_gpu) s_max_gpu = f.m_flCompositorRenderGpuMs;
			const bool long_gap = gap > 3.0 * period && gap < 60000.0;
			if (long_gap) s_gaps++;
			if (f.m_nNumDroppedFrames > 0 || f.m_nNumMisPresented > 0 || long_gap || f.m_flCompositorRenderGpuMs > period) {
				const time_t now = time(nullptr);
				if (now != line_s) { line_s = now; lines_this_s = 0; }
				if (++lines_this_s <= 20)
					printf("[COMPOSITOR] %s frame %u: %u dropped, %u mispresented, shown %u, %.1f ms since last frame, compositor GPU %.2f ms, app GPU %.2f ms, reprojection 0x%x\n",
						stamp(), f.m_nFrameIndex, f.m_nNumDroppedFrames, f.m_nNumMisPresented, f.m_nNumFramePresents,
						gap, f.m_flCompositorRenderGpuMs, f.m_flPreSubmitGpuMs, f.m_nReprojectionFlags);
			}
		}
		if (time(nullptr) - sum_start >= 10) {
			hz = vr::VRSystem() ? vr::VRSystem()->GetFloatTrackedDeviceProperty(vr::k_unTrackedDeviceIndex_Hmd, vr::Prop_DisplayFrequency_Float) : hz;
			printf("[COMPOSITOR] %s 10 s: %u frames at %.0f Hz, %u dropped, %u mispresented, %u shown more than once, %u gaps of 3+ periods (longest %.1f ms), compositor GPU up to %.2f ms\n",
				stamp(), s_frames, hz, s_dropped, s_mis, s_twice, s_gaps, s_max_gap, s_max_gpu);
			sum_start = time(nullptr);
			s_frames = s_dropped = s_mis = s_twice = s_gaps = 0;
			s_max_gap = s_max_gpu = 0.0;
		}
		fflush(stdout);
	};
	while (kill(watched, 0) == 0 || errno == EPERM) {
		if (++poll % 3 == 0) compositor_frames();
		vr::VREvent_t ev;
		while (vr::VRSystem() && vr::VRSystem()->PollNextEvent(&ev, sizeof(ev))) {
			const uint32_t t = ev.eventType;
			if (t == vr::VREvent_RoomViewShown || t == vr::VREvent_RoomViewHidden) {
				const bool on = t == vr::VREvent_RoomViewShown;
				write_state(on ? "on" : "off");
				printf("[ROOMVIEW] %s room view %s\n", stamp(), on ? "on" : "off");
			} else if ((t == vr::VREvent_ButtonPress || t == vr::VREvent_ButtonUnpress)
					&& ev.data.controller.button == vr::k_EButton_System) {
				// The Steam button: how long room view takes to follow it.
				printf("[ROOMVIEW] %s Steam button %s\n", stamp(), t == vr::VREvent_ButtonPress ? "down" : "up");
			} else if (t == vr::VREvent_TrackedDeviceUserInteractionStarted
					|| t == vr::VREvent_TrackedDeviceUserInteractionEnded) {
				// The headset's proximity sensor: SteamVR takes the app off
				// the display while it says nobody is wearing the headset,
				// which shows as a short black blip if it misfires.
				if (ev.trackedDeviceIndex == vr::k_unTrackedDeviceIndex_Hmd)
					printf("[PRESENCE] %s headset %s\n", stamp(),
						t == vr::VREvent_TrackedDeviceUserInteractionStarted ? "worn again" : "sensor says not worn");
			} else if (t == vr::VREvent_SceneApplicationStateChanged
					|| (t >= vr::VREvent_Compositor_DisplayDisconnected && t <= vr::VREvent_Compositor_RequestDisconnectReconnect)) {
				// Every time, not only the first: display and app-state
				// changes beside a blip.
				printf("[COMPOSITOR] %s SteamVR event %u (%s)\n", stamp(), t,
					vr::VRSystem()->GetEventTypeNameFromEnum(vr::EVREventType(t)));
			} else if (t == vr::VREvent_Quit) {
				vr::VRSystem()->AcknowledgeQuit_Exiting();
				printf("[ROOMVIEW] %s SteamVR is closing\n", stamp());
				fflush(stdout);
				write_state("unknown");
				vr::VR_Shutdown();
				return 0;
			} else if (t < 2048 && !seen[t]) {
				seen[t] = true;
				printf("[ROOMVIEW] %s first SteamVR event of kind %u (%s)\n", stamp(), t,
					vr::VRSystem()->GetEventTypeNameFromEnum(vr::EVREventType(t)));
			}
			fflush(stdout);
		}
		std::this_thread::sleep_for(std::chrono::milliseconds(20));
	}
	write_state("unknown");
	vr::VR_Shutdown();
	return 0;
}

// --surroundings: the Background "SteamVR". SteamVR's own surroundings (what
// it shows between apps: the picture or moving scene chosen in its settings)
// are put behind Nightfall's layers with IVRCompositor::FadeGrid, which SteamVR
// offers for loading screens. Only an OpenVR app can ask, so it is done here.
// Nightfall writes "on" or "off" into logs/surroundings-want; what was done
// goes into logs/surroundings-state. SteamVR is not connected to until the
// first "on". Switched off again when Nightfall ends or this is stopped.
static volatile sig_atomic_t g_stop = 0;

static int surroundings(const std::string &root, pid_t watched) {
	prctl(PR_SET_NAME, "nf-surround", 0, 0, 0);
	signal(SIGTERM, [](int) { g_stop = 1; });
	signal(SIGINT, [](int) { g_stop = 1; });
	signal(SIGHUP, [](int) { g_stop = 1; });
	const std::string want_file = root + "/logs/surroundings-want";
	const std::string state_file = root + "/logs/surroundings-state";
	auto write_state = [&](const char *v) {
		FILE *f = fopen(state_file.c_str(), "w");
		if (f) { fprintf(f, "%s\n", v); fclose(f); }
	};
	auto say = [](const char *fmt, auto... a) {
		char t[24];
		time_t now = time(nullptr);
		strftime(t, sizeof(t), "%H:%M:%S", localtime(&now));
		printf("[SURROUNDINGS] %s ", t);
		printf(fmt, a...);
		printf("\n");
		fflush(stdout);
	};
	using clock = std::chrono::steady_clock;
	bool connected = false, on = false, was_up = false, refusal_said = false;
	auto next_try = clock::now(), asked_at = clock::now();
	auto off = [&] {
		if (connected && on && vr::VRCompositor()) {
			vr::VRCompositor()->FadeGrid(0.3f, false);
			// Time for SteamVR to take it before this disconnects.
			std::this_thread::sleep_for(std::chrono::milliseconds(400));
			say("off (grid now %.2f)", double(vr::VRCompositor()->GetCurrentGridAlpha()));
		}
		on = was_up = false;
		write_state("off");
	};
	write_state("off");
	while (!g_stop && (kill(watched, 0) == 0 || errno == EPERM)) {
		const bool want = read_first_line(want_file) == "on";
		if (want && !connected && clock::now() >= next_try) {
			vr::EVRInitError err = vr::VRInitError_None;
			vr::VR_Init(&err, vr::VRApplication_Overlay);
			connected = err == vr::VRInitError_None && vr::VRCompositor() != nullptr;
			if (!connected) {
				if (err == vr::VRInitError_None)
					vr::VR_Shutdown();
				if (!refusal_said)
					say("SteamVR isn't reachable (%s); trying again every 5 s", vr::VR_GetVRInitErrorAsEnglishDescription(err));
				refusal_said = true;
				next_try = clock::now() + std::chrono::seconds(5);
			} else if (vr::VRSettings()) {
				// Which kind is chosen, to read the cost by. The picture's file
				// name only, no folders.
				char bg[512] = "";
				vr::EVRSettingsError e1 = vr::VRSettingsError_None, e2 = vr::VRSettingsError_None;
				vr::VRSettings()->GetString("steamvr", "background", bg, sizeof(bg), &e1);
				const int mode = vr::VRSettings()->GetInt32("steamvr", "environmentMode", &e2);
				const char *slash = strrchr(bg, '/');
				say("SteamVR's choice: environment mode %d (%d), picture %s (%d)", mode, int(e2),
					bg[0] ? (slash ? slash + 1 : bg) : "default", int(e1));
			}
		}
		if (connected && want && !on) {
			vr::VRCompositor()->FadeGrid(0.5f, true);
			on = true;
			was_up = false;
			asked_at = clock::now();
			write_state("on");
			say("%s", "on");
		} else if (on && !want) {
			off();
		}
		if (on) {
			// Something else took them down (seen up, then gone): ask again.
			const float a = vr::VRCompositor()->GetCurrentGridAlpha();
			if (a > 0.9f && !was_up) {
				was_up = true;
				say("%s", "fully up");
			} else if (was_up && a < 0.5f && clock::now() - asked_at > std::chrono::seconds(2)) {
				say("SteamVR took them down (%.2f): asking again", double(a));
				vr::VRCompositor()->FadeGrid(0.5f, true);
				was_up = false;
				asked_at = clock::now();
			}
		}
		vr::VREvent_t ev;
		while (connected && vr::VRSystem() && vr::VRSystem()->PollNextEvent(&ev, sizeof(ev))) {
			if (ev.eventType == vr::VREvent_Quit) {
				vr::VRSystem()->AcknowledgeQuit_Exiting();
				off();
				vr::VR_Shutdown();
				return 0;
			}
		}
		std::this_thread::sleep_for(std::chrono::milliseconds(50));
	}
	off();
	if (connected)
		vr::VR_Shutdown();
	return 0;
}

int main(int argc, char **argv) {
	const std::string dir = exe_dir();                      // <install>/overlay
	const std::string root = dir.substr(0, dir.rfind('/')); // <install>
	const std::string manifest = dir + "/nightfall.vrmanifest";
	mkdir((root + "/logs").c_str(), 0755);
	g_log_path = root + "/logs/dashboard-icon.log";

	if (argc > 1 && std::strcmp(argv[1], "--unregister") == 0)
		return unregister(manifest);
	if (argc > 2 && std::strcmp(argv[1], "--room-view") == 0)
		return room_view(root, pid_t(std::atol(argv[2])));
	if (argc > 2 && std::strcmp(argv[1], "--surroundings") == 0)
		return surroundings(root, pid_t(std::atol(argv[2])));

	// One copy at a time. SteamVR may start it with itself while the
	// icon's watcher (icon-service.sh) starts it too.
	int lock_fd = open((dir + "/.running").c_str(), O_RDWR | O_CREAT | O_CLOEXEC, 0644);
	if (lock_fd >= 0 && flock(lock_fd, LOCK_EX | LOCK_NB) != 0) {
		note("already running; this copy leaves");
		return 0;
	}

	vr::EVRInitError err = vr::VRInitError_None;
	vr::VR_Init(&err, vr::VRApplication_Overlay);
	if (err != vr::VRInitError_None) {
		note("SteamVR isn't reachable (%s)", vr::VR_GetVRInitErrorAsEnglishDescription(err));
		return 1;
	}
	g_dash_restore_file = dir + "/dashboard-setting-off";
	if (access(g_dash_restore_file.c_str(), F_OK) == 0)
		dash_setting_back(); // a start from the icon that this helper didn't see through
	if (!enabled(root)) {
		vr::VRApplications()->SetApplicationAutoLaunch(APP_KEY, false);
		vr::VRApplications()->RemoveApplicationManifest(manifest.c_str());
		vr::VRApplications()->RemoveApplicationManifest((dir + "/nightfall-game.vrmanifest").c_str());
		note("switched off in the installer: taken out of SteamVR");
		vr::VR_Shutdown();
		return 0;
	}

	// Registered on every start, so a moved install still points right.
	bool autolaunch_set = false;
	if (write_manifest(manifest, "nightfall-overlay")) {
		vr::EVRApplicationError e = vr::VRApplications()->AddApplicationManifest(manifest.c_str(), false);
		note("manifest given to SteamVR (%d)", int(e));
	} else {
		note("couldn't write %s", manifest.c_str());
	}
	const std::string appid = steam_app_id(root);
	const std::string game_manifest = dir + "/nightfall-game.vrmanifest";
	// Keyed to Nightfall's own app (steam.app.<id>): given again while
	// Nightfall runs, SteamVR stops applying that app's settings (the display
	// rate Nightfall asks for) until Nightfall restarts. So with Nightfall
	// running (the icon switched on in its settings), it waits until Nightfall
	// has closed.
	bool game_given = false;
	auto give_game_manifest = [&]() {
		game_given = true;
		if (appid.empty()) {
			note("game page picture: the library entry's id isn't known yet (it is after Nightfall's next start)");
		} else if (write_game_manifest(game_manifest, root, appid)) {
			vr::EVRApplicationError g = vr::VRApplications()->AddApplicationManifest(game_manifest.c_str(), false);
			note("game page picture given to SteamVR for steam.app.%s (%d)", appid.c_str(), int(g));
		}
	};
	if (nightfall_running())
		note("Nightfall is running: game page picture given once it closes");
	else
		give_game_manifest();
	// SteamVR reads a manifest after AddApplicationManifest returns; asked at
	// once, it doesn't know the app yet ("start with SteamVR 104", unknown
	// application). Asked again for a while, until it knows it.
	auto try_autolaunch = [&](int attempt) {
		if (autolaunch_set)
			return;
		bool known = vr::VRApplications()->IsApplicationInstalled(APP_KEY);
		vr::EVRApplicationError a = known ? vr::VRApplications()->SetApplicationAutoLaunch(APP_KEY, true)
		                                  : vr::VRApplicationError_UnknownApplication;
		if (a == vr::VRApplicationError_None) {
			autolaunch_set = true;
			note("SteamVR will start the icon with itself (after %d s)", attempt);
		} else if (attempt == 30) {
			note("SteamVR doesn't know the icon's app after 30 s (%d): it won't start with SteamVR", int(a));
		}
	};
	try_autolaunch(0);

	note("starts with SteamVR: %s", vr::VRApplications()->GetApplicationAutoLaunch(APP_KEY) ? "yes" : "no");

	// The icon is only in the bar while Nightfall isn't running: with
	// Nightfall running, SteamVR shows Nightfall itself there, and a second
	// icon for the same app would only confuse.
	vr::VROverlayHandle_t panel = vr::k_ulOverlayHandleInvalid, thumb = vr::k_ulOverlayHandleInvalid;
	bool panel_has_button = false;
	auto show_icon = [&]() -> bool {
		vr::EVROverlayError oe = vr::VROverlay()->CreateDashboardOverlay(OVERLAY_KEY, "Nightfall", &panel, &thumb);
		if (oe != vr::VROverlayError_None) {
			note("couldn't make the dashboard icon (%s)", vr::VROverlay()->GetOverlayErrorNameFromEnum(oe));
			panel = thumb = vr::k_ulOverlayHandleInvalid;
			return false;
		}
		vr::VROverlay()->SetOverlayFromFile(thumb, (root + "/art/icon.png").c_str());
		// The panel shown when the icon is chosen: the logo without its black
		// background (overlay/panel.png), or the library header. panel.png
		// has room around the logo for its glow to fade out (1060 px wide
		// where the header is 920), so it is drawn wider to keep the logo the
		// same size. Named after the build (overlay/panel-<build>.png):
		// SteamVR keeps a picture it has loaded by its file name, so a new
		// logo under the same name wouldn't show until SteamVR restarted.
		std::string build;
		{
			std::ifstream vf(root + "/VERSION");
			std::getline(vf, build);
		}
		// "Keep this icon" chosen before: the logo alone, no choices.
		bool kept = read_first_line(root + "/dashboard-icon-kept") == "yes";
		std::string kind = kept ? "panel-logo" : "panel";
		std::string panel_art = root + "/overlay/" + kind + "-" + build + ".png";
		if (build.empty() || access(panel_art.c_str(), R_OK) != 0)
			panel_art = root + "/overlay/" + kind + ".png";
		float panel_width = 2.0f * 1060.0f / 920.0f;
		if (access(panel_art.c_str(), R_OK) != 0) {
			panel_art = root + "/art/header.png";
			panel_width = 2.0f;
		}
		vr::VROverlay()->SetOverlayFromFile(panel, panel_art.c_str());
		vr::VROverlay()->SetOverlayWidthInMeters(panel, panel_width);
		// panel.png has "Keep this icon" and "Remove this icon" under the
		// logo: the panel takes laser clicks, in the picture's own pixels.
		panel_has_button = !kept && panel_art.find("/overlay/panel") != std::string::npos;
		if (panel_has_button) {
			vr::VROverlay()->SetOverlayInputMethod(panel, vr::VROverlayInputMethod_Mouse);
			vr::HmdVector2_t scale = { { PANEL_W, PANEL_H } };
			vr::VROverlay()->SetOverlayMouseScale(panel, &scale);
		}
		note("icon in the dashboard bar");
		return true;
	};
	auto hide_icon = [&]() {
		if (panel != vr::k_ulOverlayHandleInvalid) {
			vr::VROverlay()->DestroyOverlay(panel); // takes its thumbnail with it
			note("icon out of the bar while Nightfall runs");
		}
		panel = thumb = vr::k_ulOverlayHandleInvalid;
	};

	bool running = true;
	bool was_active = false;
	int ticks = 0;
	// SteamVR adds a new icon at the right end of the bar. Put back the moment
	// Nightfall closes, it would land where the user is about to click
	// (Nightfall's own icon goes, the rest move left, ours appears where the
	// SteamOS desktop's had been). So it comes back ICON_BACK_AFTER_S after
	// Nightfall closed (the bar settles within about 2 s), always, also when
	// the dashboard happens to be closed at that moment: leaving through
	// Nightfall's own menu closes Nightfall before SteamVR opens the
	// dashboard.
	const int ICON_BACK_AFTER_S = 4;
	int closed_for = 0;   // seconds since Nightfall was last seen running
	while (running) {
		// Once a second: Nightfall started or stopped since?
		if (ticks++ % 10 == 0) {
			if (ticks / 10 <= 30)
				try_autolaunch(ticks / 10);
			bool nf = nightfall_running();
			closed_for = nf ? 0 : closed_for + 1;
			if (!nf && !game_given)
				give_game_manifest();
			if (nf && panel != vr::k_ulOverlayHandleInvalid)
				hide_icon();
			// The helper's own first second (Nightfall not running when SteamVR
			// started it): at once.
			else if (!nf && panel == vr::k_ulOverlayHandleInvalid && (closed_for >= ICON_BACK_AFTER_S || ticks <= 10))
				show_icon();
		}
		if (panel != vr::k_ulOverlayHandleInvalid) {
			vr::VREvent_t ev;
			bool chosen = false;
			bool remove = false, keep = false;
			while (vr::VROverlay()->PollNextOverlayEvent(panel, &ev, sizeof(ev))) {
				if (ev.eventType == vr::VREvent_OverlayShown)
					chosen = true;
				if (ev.eventType == vr::VREvent_MouseButtonUp && panel_has_button) {
					// OpenVR counts the panel's y from its bottom edge.
					float x = ev.data.mouse.x, y_down = PANEL_H - ev.data.mouse.y;
					note("panel clicked at %.0f, %.0f", x, y_down);
					if (on_remove_button(x, y_down))
						remove = true;
					else if (on_keep_text(x, y_down))
						keep = true;
				}
			}
			if (keep && !remove) {
				// Kept: never asked again. The picture changes to the logo
				// alone from the next time the icon is put in the bar (it is
				// taken out while Nightfall runs, which this click starts).
				std::ofstream(root + "/dashboard-icon-kept") << "yes\n";
				note("Keep this icon chosen: the panel shows the logo alone from now on");
			}
			if (remove) {
				// As Settings > Dashboard Icon Off: the file says no, the icon
				// and its SteamVR entry go, and the watcher stops with this
				// helper. Nightfall itself (already asked for) still starts.
				std::ofstream(root + "/dashboard-icon") << "no\n";
				hide_icon();
				vr::VRApplications()->SetApplicationAutoLaunch(APP_KEY, false);
				vr::VRApplications()->RemoveApplicationManifest(manifest.c_str());
				note("Remove this icon chosen: icon off (Settings > Dashboard Icon turns it back on)");
				running = false;
				continue;
			}
			// Also seen directly: the dashboard open on this overlay's page.
			bool active = vr::VROverlay()->IsDashboardVisible() && vr::VROverlay()->IsActiveDashboardOverlay(panel);
			if (active && !was_active)
				chosen = true;
			was_active = active;
			if (chosen)
				start_nightfall(root);
		}
		vr::VREvent_t ev;
		while (vr::VRSystem() && vr::VRSystem()->PollNextEvent(&ev, sizeof(ev))) {
			if (ev.eventType == vr::VREvent_Quit) {
				vr::VRSystem()->AcknowledgeQuit_Exiting();
				running = false;
			}
		}
		if (g_dash_restore_pending && std::chrono::steady_clock::now() >= g_dash_restore_at)
			dash_setting_back();
		std::this_thread::sleep_for(std::chrono::milliseconds(100));
	}
	if (g_dash_restore_pending)
		dash_setting_back();
	note("SteamVR is closing");
	vr::VR_Shutdown();
	return 0;
}
