//! One bundled host: which binary, which base port, and its own config
//! folder. Vibepollo reads `CONFIGURATION_DIRECTORY` before the XDG
//! folders, so the child gets that and nothing else changes in its
//! environment.

use std::path::PathBuf;
use std::process::Command;

pub struct Instance {
    pub binary: PathBuf,
    pub base: u16,
    /// `CONFIGURATION_DIRECTORY` for the child.
    pub dir: PathBuf,
    /// `host_env` from meteor.toml.
    pub env: Vec<(String, String)>,
}

/// Settings Meteor owns: rewritten on every start.
const MANAGED: [&str; 1] = ["port"];

impl Instance {
    /// Vibepollo's data folder: config, state, credentials and logs.
    pub fn appdata(&self) -> PathBuf {
        #[cfg(windows)]
        {
            // Steam Frame port: each Windows account's own folder. Windows
            // Vibepollo's default is beside its executable (shared_appdata).
            // write_config points the host's files here instead.
            return crate::config::data_dir().join("host-config");
        }
        #[cfg(not(windows))]
        self.dir.join("vibepollo")
    }

    /// Where Windows Vibepollo keeps what isn't moved by its config file
    /// (game covers, a display cache), and where Meteor up to 0.9.0-sf31 kept
    /// the host's settings and pairings: `config` beside the executable.
    #[cfg_attr(not(windows), allow(dead_code))]
    pub fn shared_appdata(&self) -> PathBuf {
        self.binary.parent().unwrap_or(&self.dir).join("config")
    }

    /// Steam Frame port, Windows: the host's own files, in appdata(). Set on
    /// every start, so they follow the folder. Paths use forward slashes
    /// (the config file treats `#` as a comment, nothing else).
    #[cfg_attr(not(windows), allow(dead_code))]
    fn windows_file_settings(&self) -> Vec<(&'static str, String)> {
        let at = |name: &str| self.appdata().join(name).to_string_lossy().replace('\\', "/");
        vec![
            ("file_state", at("sunshine_state.json")),
            ("credentials_file", at("sunshine_state.json")),
            ("vibeshine_file_state", at("vibeshine_state.json")),
            ("pkey", at(&format!("{}/cakey.pem", self.keys()))),
            ("cert", at(&format!("{}/cacert.pem", self.keys()))),
            ("file_apps", at("apps.json")),
            ("log_path", self.logs().join("sunshine.log").to_string_lossy().replace('\\', "/")),
        ]
    }

    /// The folder of the host's own key and certificate. The administrator
    /// copy keeps it under another name.
    fn keys(&self) -> &'static str {
        if crate::config::protected_root().is_some() { crate::admin_copy::KEYS } else { "credentials" }
    }

    /// Where the host's logs go: with its other files, but beside meteor.log
    /// for the administrator copy (admin_copy.rs).
    pub fn logs(&self) -> PathBuf {
        if crate::config::protected_root().is_some() {
            crate::config::data_dir().join("host-logs")
        } else {
            self.appdata()
        }
    }

    /// Steam Frame port, Windows: the first start of a Meteor that keeps the
    /// host's files per account takes over the ones an earlier Meteor kept
    /// beside the host (shared_appdata): the first account to start it gets
    /// the pairings, and they are taken out of the shared folder so that no
    /// other account picks them up. Logs and game covers stay.
    #[cfg(windows)]
    pub fn adopt_shared_appdata(&self) -> Vec<String> {
        const MINE: [&str; 11] = [
            "sunshine.conf", "sunshine_state.json", "sunshine_state.json.bak", "vibeshine_state.json",
            "vibeshine_state.json.bak", "apps.json", "credentials", "session_history", "meteor-managed-host.txt",
            "meteor-host.log", "cursor-scale",
        ];
        let mut notes = Vec::new();
        let (shared, mine) = (self.shared_appdata(), self.appdata());
        if !shared.join("meteor-managed-host.txt").is_file() || !shared.join("sunshine_state.json").is_file() {
            return notes;
        }
        if mine.join("sunshine_state.json").is_file() {
            // 0.9.0-sf32's administrator copy started a fresh host before the
            // old pairings were beside it. A host with no paired devices
            // gives way to one that has them; its files are kept aside.
            if paired_devices(&mine) > 0 || paired_devices(&shared) == 0 {
                return notes;
            }
            let aside = mine.with_file_name("host-config.unpaired");
            let _ = std::fs::remove_dir_all(&aside);
            if let Err(error) = std::fs::rename(&mine, &aside) {
                notes.push(format!("{}: {error}", mine.display()));
                return notes;
            }
            notes.push(format!("this host had no paired devices; kept it in {}", aside.display()));
        }
        if let Err(error) = std::fs::create_dir_all(&mine) {
            notes.push(format!("{}: {error}", mine.display()));
            return notes;
        }
        for name in MINE {
            let (from, to) = (shared.join(name), mine.join(name));
            let copied = if from.is_dir() {
                crate::config::copy_tree(&from, &to)
            } else if from.is_file() {
                std::fs::copy(&from, &to).map(|_| ())
            } else {
                continue;
            };
            match copied {
                Ok(()) => {
                    let removed = if from.is_dir() { std::fs::remove_dir_all(&from) } else { std::fs::remove_file(&from) };
                    if let Err(error) = removed {
                        notes.push(format!("kept {} but couldn't take it out of the shared folder: {error}", from.display()));
                    }
                },
                Err(error) => notes.push(format!("copying {} failed: {error}", from.display())),
            }
        }
        notes.push(format!("the host's settings and pairings moved from {} to {}", shared.display(), mine.display()));
        notes
    }

    /// Written by the host while it captures several monitors; read by Meteor's depth.
    pub fn capture_region_path(&self) -> PathBuf {
        self.appdata().join("capture-region")
    }

    pub fn conf_path(&self) -> PathBuf {
        self.appdata().join("sunshine.conf")
    }

    /// Writes sunshine.conf: the port every time, and on the first run a
    /// name and `address_family = both` (USB Link needs IPv6). Anything the
    /// user adds is kept.
    pub fn write_config(&self, name: &str) -> Result<(), String> {
        let path = self.conf_path();
        let fail = |e: std::io::Error| format!("{}: {e}", path.display());
        std::fs::create_dir_all(self.appdata()).map_err(fail)?;
        std::fs::create_dir_all(self.logs()).map_err(fail)?;
        #[cfg(windows)]
        if crate::config::protected_root().is_some() {
            crate::admin_copy::rename_folder(&self.appdata(), "credentials", crate::admin_copy::KEYS)?;
        }
        let existing = std::fs::read_to_string(&path).unwrap_or_default();
        let mut initial = vec![("sunshine_name", name.to_string()), ("address_family", "both".into())];
        #[cfg(windows)]
        initial.extend(windows_initial_config());
        #[allow(unused_mut)]
        let mut always = vec![("port", self.base.to_string())];
        #[cfg(windows)]
        always.extend(self.windows_file_settings());
        let text = render_config(&existing, &always, &initial);
        if text != existing {
            std::fs::write(&path, text).map_err(fail)?;
        }
        // Describes a capture that ended with the previous process.
        match std::fs::remove_file(self.capture_region_path()) {
            Ok(()) => {},
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {},
            Err(e) => return Err(fail(e)),
        }
        // Runtime-only control. Never inherit a previous process's multiplier.
        std::fs::write(self.appdata().join("cursor-scale"), "1\n").map_err(fail)?;
        match std::fs::remove_file(self.appdata().join("cursor-scale.supported")) {
            Ok(()) => {},
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {},
            Err(e) => return Err(fail(e)),
        }
        Ok(())
    }

    pub fn command(&self) -> Command {
        let mut command = Command::new(&self.binary);
        command.arg(self.conf_path()).env("CONFIGURATION_DIRECTORY", &self.dir);
        // The host streams the session's planned screens in one frame and makes its virtual
        // displays. Before host_env, which can turn it off.
        #[cfg(target_os = "macos")]
        command.env("METEOR_MACOS_MULTIMONITOR", "1");
        command.envs(self.env.iter().cloned());
        command.env("METEOR_CURSOR_SCALE_FILE", self.appdata().join("cursor-scale"));
        // The host writes the primary monitor's rectangle in its capture frame here, so depth can
        // cover that monitor alone when several are tiled into one frame.
        command.env("METEOR_CAPTURE_REGION_FILE", self.capture_region_path());
        command.env("METEOR_DEFAULT_PRIMARY_OUTPUT", "1");
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            command.creation_flags(windows_sys::Win32::System::Threading::CREATE_NO_WINDOW);
        }
        // A development build finds its web UI files next to itself.
        if let Some(dir) = self.binary.parent() {
            command.current_dir(dir);
        }
        command
    }

    /// Sets the web UI login (`--creds`), which Meteor uses for pairing.
    pub fn set_creds(&self, user: &str, password: &str) -> Result<(), String> {
        let output = self
            .command()
            .args(["--creds", user, password])
            .output()
            .map_err(|e| format!("{}: {e}", self.binary.display()))?;
        if output.status.success() && self.appdata().join("sunshine_state.json").is_file() {
            Ok(())
        } else {
            Err(format!("setting the host's login failed ({}): {}", output.status, String::from_utf8_lossy(&output.stderr).trim()))
        }
    }
}

/// Sets the virtual display count in sunshine.conf (0 = disabled, 1–4 = enabled).
/// Sets `virtual_display_mode = per_client` and `dd_virtual_display_permanent_count
/// = count` when count > 0. A permanent slot must exist for Vibepollo's
/// `resolve_virtual_device_id` (`allow_any_fallback=false`).
/// `virtual_display_layout = extended_isolated` keeps physical monitors active.
/// When count = 0, sets mode to `disabled` and clears the permanent count.

#[cfg(windows)]
/// Returns whether the file changed: only turning virtual displays on or off does.
pub fn set_virtual_display_mode(conf_path: &std::path::Path, appdata: &std::path::Path, count: u8) -> Result<bool, String> {
    let fail = |e: std::io::Error| format!("{}: {e}", conf_path.display());
    std::fs::create_dir_all(appdata).map_err(fail)?;
    let existing = std::fs::read_to_string(conf_path).unwrap_or_default();
    let mode = if count > 0 { "per_client" } else { "disabled" };
    let mut always: Vec<(&str, String)> = vec![
        ("virtual_display_mode", mode.into()),
        ("dd_virtual_display_permanent_count", count.min(1).to_string()),
    ];
    if count > 0 {
        always.push(("virtual_display_layout", "extended_isolated".into()));
    }
    let text = render_config(&existing, &always, &[]);
    if text == existing {
        return Ok(false);
    }
    std::fs::write(conf_path, text).map_err(fail)?;
    Ok(true)
}

/// `existing` with `always` keys set to their values, and `initial` keys
/// added when missing. A header explains who wrote it.
/// First-run Windows settings for the bundled host. An explicit user choice
/// remains untouched by render_config.
#[cfg_attr(not(windows), allow(dead_code))]
fn windows_initial_config() -> Vec<(&'static str, String)> {
    vec![
        ("system_tray", "false".into()),
        // Meteor captures the user's connected monitors by default. The
        // host's Windows 11 default instead creates a virtual display,
        // which needs driver access a normal desktop process may lack.
        ("virtual_display_mode", "disabled".into()),
        // Leave the user's monitors as they are. The defaults ("automatic")
        // switch the streamed display to the stream's resolution and frame
        // rate: a 1440p desktop dropped to 1080p, and a 240 Hz monitor to the
        // headset's 72 Hz, which it lacks, so Windows chose 60 Hz. Starting
        // and ending virtual screens re-applies that, and it was not always
        // undone. Captures don't need it: the encoder takes frames at the
        // stream's rate from a faster display.
        ("dd_resolution_option", "disabled".into()),
        ("dd_refresh_rate_option", "disabled".into()),
    ]
}

pub(crate) fn render_config(existing: &str, always: &[(&str, String)], initial: &[(&str, String)]) -> String {
    let key_of = |line: &str| line.split_once('=').map(|(k, _)| k.trim().to_string());
    let mut lines: Vec<String> = Vec::new();
    if existing.trim().is_empty() {
        lines.push("# Meteor-Vibepollo for Nightfall, run by Nightfall Frame Meteor.".into());
        lines.push(format!("# Meteor sets {} on every start (on Windows also the host's file paths); other settings are yours.", MANAGED.join(", ")));
    }
    let mut seen: Vec<String> = Vec::new();
    for line in existing.lines() {
        match key_of(line).filter(|_| !line.trim_start().starts_with('#')) {
            Some(key) => {
                if let Some((_, value)) = always.iter().find(|(k, _)| *k == key) {
                    lines.push(format!("{key} = {value}"));
                } else {
                    lines.push(line.to_string());
                }
                seen.push(key);
            }
            None => lines.push(line.to_string()),
        }
    }
    for (key, value) in always.iter().chain(initial) {
        if !seen.iter().any(|k| k == key) {
            lines.push(format!("{key} = {value}"));
        }
    }
    let mut text = lines.join("\n");
    text.push('\n');
    text
}

/// "my-pc (Nightfall)": the name the headset lists the host under.
pub fn host_name() -> String {
    #[cfg(windows)]
    let name = std::env::var("COMPUTERNAME").unwrap_or_else(|_| "PC".into());
    // The name in System Settings > General > About, as the headset should show it.
    #[cfg(target_os = "macos")]
    let name = std::process::Command::new("/usr/sbin/scutil")
        .args(["--get", "ComputerName"])
        .output()
        .ok()
        .filter(|output| output.status.success())
        .map(|output| String::from_utf8_lossy(&output.stdout).trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "Mac".into());
    #[cfg(target_os = "linux")]
    let name = std::fs::read_to_string("/etc/hostname")
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "PC".into());
    format!("{name} (Nightfall)")
}

/// Steam Frame port: how many devices a host folder's state has paired.
#[cfg_attr(not(windows), allow(dead_code))]
fn paired_devices(dir: &std::path::Path) -> usize {
    std::fs::read_to_string(dir.join("sunshine_state.json"))
        .ok()
        .and_then(|text| serde_json::from_str::<serde_json::Value>(&text).ok())
        .and_then(|state| state.pointer("/root/named_devices").and_then(|d| d.as_array()).map(|d| d.len()))
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[cfg(windows)]
    #[test]
    fn windows_host_files_are_per_account_with_forward_slashes() {
        let instance = Instance { binary: PathBuf::from(r"C:\Program Files\X\runtime\host\sunshine.exe"), base: 49989, dir: PathBuf::from("x"), env: Vec::new() };
        assert!(instance.appdata().ends_with("host-config"));
        assert!(!instance.appdata().starts_with(r"C:\Program Files"));
        assert_eq!(instance.shared_appdata(), PathBuf::from(r"C:\Program Files\X\runtime\host\config"));
        let settings = instance.windows_file_settings();
        for key in ["file_state", "credentials_file", "vibeshine_file_state", "pkey", "cert", "file_apps", "log_path"] {
            let (_, value) = settings.iter().find(|(k, _)| *k == key).expect(key);
            assert!(!value.contains('\\') && value.contains("host-config/"), "{key} = {value}");
        }
        // Set on every start: an old value is replaced.
        let text = render_config("file_state = C:/old/sunshine_state.json\n", &settings, &[]);
        assert!(!text.contains("C:/old/"), "{text}");
    }

    #[test]
    fn counts_paired_devices() {
        let dir = std::env::temp_dir().join(format!("nf-paired-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        assert_eq!(paired_devices(&dir), 0);
        std::fs::write(dir.join("sunshine_state.json"), r#"{"root":{"named_devices":[],"uniqueid":"x"}}"#).unwrap();
        assert_eq!(paired_devices(&dir), 0);
        std::fs::write(dir.join("sunshine_state.json"), r#"{"root":{"named_devices":[{"name":"Frame"}]}}"#).unwrap();
        assert_eq!(paired_devices(&dir), 1);
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn writes_a_new_config() {
        let text = render_config("", &[("port", "49989".into())], &[("sunshine_name", "pc (Nightfall)".into()), ("address_family", "both".into())]);
        assert!(text.starts_with("# Meteor-Vibepollo for Nightfall"));
        assert!(text.contains("\nport = 49989\n"));
        assert!(text.contains("\nsunshine_name = pc (Nightfall)\n"));
        assert!(text.ends_with("address_family = both\n"));
    }

    #[test]
    fn keeps_user_settings_and_updates_the_port() {
        let existing = "# mine\nport = 47989\nsunshine_name = Living room\ncapture = kwin\n";
        let text = render_config(existing, &[("port", "49989".into())], &[("sunshine_name", "pc (Nightfall)".into()), ("address_family", "both".into())]);
        assert_eq!(text, "# mine\nport = 49989\nsunshine_name = Living room\ncapture = kwin\naddress_family = both\n");
        // Nothing changes on the next start.
        assert_eq!(render_config(&text, &[("port", "49989".into())], &[("sunshine_name", "x".into())]), text);
    }

    #[test]
    fn windows_leaves_the_monitors_resolution_and_refresh_rate_alone() {
        let text = render_config("port = 47989\n", &[], &windows_initial_config());
        assert!(text.contains("dd_resolution_option = disabled\n"), "{text}");
        assert!(text.contains("dd_refresh_rate_option = disabled\n"), "{text}");
        // An existing install without the key gets it; a user's own choice stays.
        let existing = "port = 47989\ndd_resolution_option = disabled\n";
        assert!(render_config(existing, &[], &windows_initial_config()).contains("dd_refresh_rate_option = disabled\n"));
        let chosen = "port = 47989\ndd_refresh_rate_option = automatic\n";
        assert!(render_config(chosen, &[], &windows_initial_config()).contains("dd_refresh_rate_option = automatic\n"));
    }

    #[test]
    fn physical_capture_default_preserves_explicit_virtual_display_choice() {
        let defaults=[("virtual_display_mode", "disabled".into())];
        assert!(render_config("port = 47989\n", &[], &defaults)
            .contains("virtual_display_mode = disabled\n"));
        let explicit="virtual_display_mode = per_client\n";
        assert_eq!(render_config(explicit, &[], &defaults),explicit);
    }

    #[cfg(windows)]
    #[test]
    fn set_virtual_display_mode_writes_and_toggles() {
        let dir = std::env::temp_dir().join(format!("meteor_vdd_test_{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let conf = dir.join("sunshine.conf");
        // Enable (count=1): writes per_client + count=1 + extended_isolated.
        assert!(set_virtual_display_mode(&conf, &dir, 1).unwrap());
        let text = std::fs::read_to_string(&conf).unwrap();
        assert!(text.contains("virtual_display_mode = per_client\n"), "{text}");
        assert!(text.contains("dd_virtual_display_permanent_count = 1\n"), "{text}");
        assert!(text.contains("virtual_display_layout = extended_isolated\n"), "{text}");
        // Enable (count=2): the permanent count stays 1; extra displays are per session,
        // so the file is unchanged and the host needs no reload.
        assert!(!set_virtual_display_mode(&conf, &dir, 2).unwrap());
        let text_c2 = std::fs::read_to_string(&conf).unwrap();
        assert!(text_c2.contains("dd_virtual_display_permanent_count = 1\n"), "{text_c2}");
        // Disable (count=0): overwrites mode and count, leaves layout alone.
        assert!(set_virtual_display_mode(&conf, &dir, 0).unwrap());
        let text2 = std::fs::read_to_string(&conf).unwrap();
        assert!(text2.contains("virtual_display_mode = disabled\n"), "{text2}");
        assert!(text2.contains("dd_virtual_display_permanent_count = 0\n"), "{text2}");
        // Idempotent: no write when nothing changes.
        let mtime = std::fs::metadata(&conf).unwrap().modified().unwrap();
        assert!(!set_virtual_display_mode(&conf, &dir, 0).unwrap());
        assert_eq!(std::fs::metadata(&conf).unwrap().modified().unwrap(), mtime);
        std::fs::remove_dir_all(&dir).ok();
    }
}
