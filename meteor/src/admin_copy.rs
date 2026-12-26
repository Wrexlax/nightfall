//! Steam Frame port, Windows: what Setup's administrator copy of Meteor
//! ("Run Meteor as administrator", config::protected_root) takes over from
//! the user's own AppData folders, and what it doesn't.
//!
//! The first copy leaves out: commands (the host's apps, its commands before and after a stream,
//! commands kept with a paired device), settings that name a program, a
//! library or a folder, downloaded libraries that aren't byte for byte the
//! ones Meteor downloads, built engines, and sign-ins to the host's web page.
//! The copy gets a login of its own. Plain settings, the key and the
//! pairings are kept.
//!
//! Setup's Admin-Copy.ps1 runs `--admin-copy`. For a copy made before this
//! existed, Setup asks (`list`), once.

#![cfg_attr(not(windows), allow(dead_code))]

use serde_json::Value;
use std::path::{Path, PathBuf};

/// In the copy's Roaming folder once it has been through `prepare`.
pub const CHECKED: &str = "administrator-copy-checked";

/// The administrator copy's name for the host's "credentials" folder.
pub const KEYS: &str = "host-keys";

/// `folder/from` becomes `folder/to`, unless that exists.
pub fn rename_folder(folder: &Path, from: &str, to: &str) -> Result<(), String> {
    let (from, to) = (folder.join(from), folder.join(to));
    if from.is_dir() && !to.exists() {
        std::fs::rename(&from, &to).map_err(|e| format!("{}: {e}", from.display()))?;
    }
    Ok(())
}

/// The host's own apps, as it writes them on its first start.
const DEFAULT_APPS: [&str; 2] = ["Desktop", "Steam Big Picture"];
const DEFAULT_COMMANDS: [&str; 2] = ["steam://open/bigpicture", "steam://close/bigpicture"];

/// Whether a host setting names a command, a program or a place to find one.
fn names_a_program(key: &str) -> bool {
    let key = key.to_ascii_lowercase();
    ["cmd", "command", "path", "exe", "script", "program", "launch", "envvar"].iter().any(|part| key.contains(part))
}

/// The file settings Meteor writes itself on every start (instance.rs).
const MANAGED_FILES: [&str; 8] =
    ["file_state", "credentials_file", "vibeshine_file_state", "pkey", "cert", "file_apps", "log_path", "port"];

/// sunshine.conf as the host reads it (config.cpp, parse_option): lines end
/// at \r or \n, # starts a comment, and a value that begins with [ goes on,
/// over lines, to its closing bracket.
fn conf_options(text: &str) -> Vec<(String, String)> {
    let bytes = text.as_bytes();
    let newline = |b: u8| b == b'\r' || b == b'\n';
    let mut found = Vec::new();
    let mut at = 0;
    while at < bytes.len() {
        while at < bytes.len() && bytes[at].is_ascii_whitespace() {
            at += 1;
        }
        let line_end = (at..bytes.len()).find(|&i| newline(bytes[i])).unwrap_or(bytes.len());
        let content_end = (at..line_end).find(|&i| bytes[i] == b'#').unwrap_or(line_end);
        let line = &bytes[at..content_end];
        let mut next = line_end;
        if let Some(equals) = line.iter().position(|&b| b == b'=') {
            let key = String::from_utf8_lossy(&line[..equals]).trim().to_string();
            let raw = &line[equals + 1..];
            let lead = raw.iter().take_while(|b| b.is_ascii_whitespace()).count();
            let start = at + equals + 1 + lead;
            let mut value = String::from_utf8_lossy(raw).trim().to_string();
            if raw.get(lead) == Some(&b'[') {
                let mut depth = 0i32;
                let close = (start..bytes.len()).find(|&i| {
                    depth += i32::from(bytes[i] == b'[') - i32::from(bytes[i] == b']');
                    depth == 0
                });
                next = close.map_or(bytes.len(), |i| i + 1);
                value = if close.is_some() { String::from_utf8_lossy(&bytes[start..next]).into_owned() } else { String::new() };
            }
            if !key.is_empty() {
                found.push((key, value));
            }
        }
        at = next.max(at + 1);
    }
    found
}

/// Whether a value holds something: `[]` and an empty text don't.
fn holds_something(value: &str) -> bool {
    !matches!(value.chars().filter(|c| !c.is_whitespace()).collect::<String>().as_str(), "" | "[]" | "{}" | "[{}]" | "\"\"")
}

/// The settings written afresh, one plain line each, without the ones that
/// name a program.
fn clean_conf(text: &str) -> String {
    let mut out = String::from("# Meteor-Vibepollo for Nightfall, run by Nightfall Frame Meteor.\n");
    let mut seen = std::collections::HashSet::new();
    for (key, value) in conf_options(text) {
        let plain = key.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_');
        let value = value.replace(['\r', '\n'], " ");
        let balanced = !value.starts_with('[') || value.ends_with(']');
        if plain && balanced && !value.contains('#') && !names_a_program(&key) && seen.insert(key.to_ascii_lowercase()) {
            out.push_str(&format!("{key} = {value}\n"));
        }
    }
    out
}

/// Every text below `value` that isn't empty.
fn texts(value: &Value) -> Vec<String> {
    match value {
        Value::String(text) if !text.trim().is_empty() => vec![text.clone()],
        Value::Array(list) => list.iter().flat_map(texts).collect(),
        Value::Object(map) => map.iter().filter(|(key, _)| *key != "elevated" && *key != "name").flat_map(|(_, v)| texts(v)).collect(),
        _ => Vec::new(),
    }
}

fn app_commands(app: &Value) -> Vec<String> {
    let Some(app) = app.as_object() else { return Vec::new() };
    let harmless = ["name", "uuid", "image-path", "allow-client-commands", "index", "id"];
    app.iter()
        .filter(|(key, _)| {
            let key = key.replace('-', "_");
            !harmless.contains(&key.replace('_', "-").as_str()) && (names_a_program(&key) || ["detached", "env", "working_dir"].contains(&key.as_str()))
        })
        .flat_map(|(_, value)| texts(value))
        .collect()
}

fn devices(state: &Value) -> impl Iterator<Item = &Value> {
    state.pointer("/root/named_devices").and_then(Value::as_array).into_iter().flatten()
}

fn read_json(path: &Path) -> Option<Value> {
    serde_json::from_str(&std::fs::read_to_string(path).ok()?).ok()
}

/// Meteor's own settings that name a program, a library or a folder.
const METEOR_PATHS: [&str; 5] = ["host_binary", "onnxruntime_lib", "ncnn_lib", "tensorrt_dir", "models_dir"];
/// What Setup itself puts in host_env.
const METEOR_ENV: &str = "METEOR_WINDOWS_MULTIMONITOR";

fn short(text: &str) -> String {
    let text: String = text.chars().map(|c| if c.is_control() { ' ' } else { c }).collect();
    if text.chars().count() > 90 { format!("{}...", text.chars().take(90).collect::<String>()) } else { text }
}

/// What a copy holds that runs a program, one line each, for Setup's
/// question. The host's own two apps and empty settings don't count.
pub fn list(userdata: &Path) -> Vec<String> {
    let mut found = Vec::new();
    let host = userdata.join("Local/host-config");
    if let Some(apps) = read_json(&host.join("apps.json")) {
        for app in apps["apps"].as_array().into_iter().flatten() {
            let name = app["name"].as_str().unwrap_or("?");
            let commands: Vec<String> = app_commands(app)
                .into_iter()
                .filter(|c| !(DEFAULT_APPS.contains(&name) && DEFAULT_COMMANDS.contains(&c.as_str())))
                .collect();
            if !commands.is_empty() {
                found.push(format!("App \"{}\": {}", short(name), short(&commands.join("; "))));
            }
        }
        for text in texts(&apps["env"]) {
            found.push(format!("For every app: {}", short(&text)));
        }
    }
    if let Ok(conf) = std::fs::read_to_string(host.join("sunshine.conf")) {
        for (key, value) in conf_options(&conf) {
            if names_a_program(&key) && !MANAGED_FILES.contains(&key.as_str()) && holds_something(&value) {
                found.push(format!("Host setting {}: {}", short(&key), short(&value)));
            }
        }
    }
    if let Some(state) = read_json(&host.join("sunshine_state.json")) {
        for device in devices(&state) {
            let commands: Vec<String> = ["do", "undo"].iter().flat_map(|key| texts(&device[*key])).collect();
            if !commands.is_empty() {
                found.push(format!("Paired device \"{}\": {}", short(device["name"].as_str().unwrap_or("?")), short(&commands.join("; "))));
            }
        }
    }
    if let Some(toml) = std::fs::read_to_string(userdata.join("Roaming/meteor.toml")).ok().and_then(|t| t.parse::<toml_edit::DocumentMut>().ok()) {
        for key in METEOR_PATHS {
            if let Some(value) = toml.get(key).and_then(|v| v.as_str()) {
                found.push(format!("Meteor setting {key}: {}", short(value)));
            }
        }
        for (key, value) in toml.get("host_env").and_then(|t| t.as_table_like()).into_iter().flat_map(|t| t.iter()) {
            if key != METEOR_ENV {
                found.push(format!("Meteor setting host_env {}: {}", short(key), short(value.as_str().unwrap_or(""))));
            }
        }
    }
    found
}

/// Writes through a file beside it, so a stop halfway leaves the old one.
fn write(path: &Path, text: &str) -> Result<(), String> {
    let fail = |e: std::io::Error| format!("{}: {e}", path.display());
    let temporary = path.with_extension("new");
    std::fs::write(&temporary, text).map_err(fail)?;
    std::fs::rename(&temporary, path).map_err(fail)
}

fn remove(path: &Path) -> Result<(), String> {
    let gone = if path.is_dir() { std::fs::remove_dir_all(path) } else { std::fs::remove_file(path) };
    match gone {
        Err(e) if e.kind() != std::io::ErrorKind::NotFound => Err(format!("{}: {e}", path.display())),
        _ => Ok(()),
    }
}

/// Takes the commands and program paths out. A file that can't be read is
/// taken out whole: the host couldn't read it either.
fn remove_commands(userdata: &Path) -> Result<(), String> {
    let host = userdata.join("Local/host-config");
    // The host writes its own list of apps when there is none.
    remove(&host.join("apps.json"))?;
    let conf = host.join("sunshine.conf");
    if conf.is_file() {
        let text = String::from_utf8_lossy(&std::fs::read(&conf).map_err(|e| format!("{}: {e}", conf.display()))?).into_owned();
        write(&conf, &clean_conf(&text))?;
    }
    let state_file = host.join("sunshine_state.json");
    if state_file.is_file() {
        match read_json(&state_file) {
            Some(mut state) => {
                for device in state.pointer_mut("/root/named_devices").and_then(Value::as_array_mut).into_iter().flatten().filter_map(Value::as_object_mut) {
                    device.retain(|key, _| !matches!(key.as_str(), "do" | "undo") && !names_a_program(key) || key == "allow_client_commands");
                    if let Some(settings) = device.get_mut("config_overrides").and_then(Value::as_object_mut) {
                        settings.retain(|key, _| !names_a_program(key));
                    }
                }
                write(&state_file, &serde_json::to_string_pretty(&state).map_err(|e| e.to_string())?)?;
            }
            None => remove(&state_file)?,
        }
    }
    let toml_file = userdata.join("Roaming/meteor.toml");
    if toml_file.is_file() {
        match std::fs::read_to_string(&toml_file).ok().and_then(|t| t.parse::<toml_edit::DocumentMut>().ok()) {
            Some(mut toml) => {
                for key in METEOR_PATHS {
                    toml.remove(key);
                }
                if let Some(env) = toml.get_mut("host_env").and_then(|t| t.as_table_like_mut()) {
                    let others: Vec<String> = env.iter().map(|(key, _)| key.to_string()).filter(|key| key != METEOR_ENV).collect();
                    for key in others {
                        env.remove(&key);
                    }
                }
                write(&toml_file, &toml.to_string())?;
            }
            None => remove(&toml_file)?,
        }
    }
    Ok(())
}

/// A new login for the host, and no web sign-ins from before. The host's own
/// backup files would bring the old ones back.
fn new_login(userdata: &Path) -> Result<(), String> {
    let host = userdata.join("Local/host-config");
    for name in ["sunshine_state.json", "vibeshine_state.json"] {
        remove(&host.join(format!("{name}.bak")))?;
        let path = host.join(name);
        if !path.is_file() {
            continue;
        }
        match read_json(&path) {
            Some(mut state) => {
                if let Some(root) = state.get_mut("root").and_then(Value::as_object_mut) {
                    root.remove("api_tokens");
                    root.remove("session_tokens");
                }
                write(&path, &serde_json::to_string_pretty(&state).map_err(|e| e.to_string())?)?;
            }
            None => remove(&path)?,
        }
    }
    // Meteor makes a new one on its next start when there is none (host/mod.rs, prepare).
    let file = userdata.join("Roaming/host.toml");
    if let Ok(text) = std::fs::read_to_string(&file) {
        match text.parse::<toml_edit::DocumentMut>() {
            Ok(mut toml) => {
                toml["password"] = toml_edit::value("");
                write(&file, &toml.to_string())?;
            }
            Err(_) => remove(&file)?,
        }
    }
    Ok(())
}

/// Downloaded libraries stay only when they are exactly the ones Meteor
/// downloads (it fetches missing ones again). Engines are built again.
fn check_libraries(userdata: &Path, genuine: impl Fn(&Path) -> bool) -> Result<usize, String> {
    fn files(dir: &Path, found: &mut Vec<PathBuf>) {
        for entry in std::fs::read_dir(dir).into_iter().flatten().flatten() {
            if entry.file_type().is_ok_and(|t| t.is_dir()) { files(&entry.path(), found) } else { found.push(entry.path()) }
        }
    }
    let mut found = Vec::new();
    files(&userdata.join("Local/runtime"), &mut found);
    let mut removed = 0;
    for file in found {
        // The names of downloaded models, for the tray's Remove.
        if file.file_name().is_some_and(|n| n == crate::download::DOWNLOADED_MODELS) || genuine(&file) {
            continue;
        }
        remove(&file)?;
        removed += 1;
    }
    remove(&userdata.join("Local/tensorrt"))?;
    Ok(removed)
}

/// PCVR: Setup lists the games in the user's AppData, and names that folder
/// in meteor.toml. The copy keeps a list of its own instead: every install
/// takes the user's list over, when each program in it is this install's own
/// (`app`), Steam, or in a Steam library.
fn import_pcvr(userdata: &Path, from: &Path, app: &Path) -> Result<usize, String> {
    let to = userdata.join("Local/xr/windows");
    let chosen: std::collections::HashMap<String, Value> = read_json(&to.join("windows-games.json"))
        .and_then(|v| v.as_array().cloned())
        .into_iter()
        .flatten()
        .filter_map(|g| Some((g["app_id"].as_str()?.to_string(), g["backend"].clone())))
        .collect();
    let Some(shared) = checked_profile(&from.join("xr-windows.json"), app) else {
        // PCVR isn't set up here, or not in a way this copy can take over.
        remove(&to.join("xr-windows.json"))?;
        remove(&to.join("windows-games.json"))?;
        return Ok(0);
    };
    let put = |folder: &Path, profile: &Value| -> Result<(), String> {
        std::fs::create_dir_all(folder).map_err(|e| format!("{}: {e}", folder.display()))?;
        write(&folder.join("xr-windows.json"), &serde_json::to_string_pretty(profile).map_err(|e| e.to_string())?)
    };
    remove(&to.join("profiles"))?;
    remove(&to.join("steamvr-runtime"))?;
    put(&to, &shared)?;
    if let Some(profile) = checked_profile(&from.join("steamvr-runtime/xr-windows.json"), app) {
        put(&to.join("steamvr-runtime"), &profile)?;
    }
    let mut games = Vec::new();
    for game in read_json(&from.join("windows-games.json")).and_then(|v| v.as_array().cloned()).unwrap_or_default() {
        let Some(id) = game["app_id"].as_str().filter(|id| !id.is_empty() && id.len() <= 10 && id.bytes().all(|b| b.is_ascii_digit())).map(str::to_string) else { continue };
        let mut game = game;
        let mut any = game["requires_steamvr"] == Value::Bool(true);
        for (backend, folder) in [("monado", format!("profiles/{id}")), ("steamvr", format!("profiles/{id}/steamvr"))] {
            let listed = game[backend].is_string();
            game[backend] = Value::Null;
            if let Some(profile) = listed.then(|| checked_profile(&from.join(&folder).join("xr-windows.json"), app)).flatten() {
                put(&to.join(&folder), &profile)?;
                game[backend] = Value::String(native(&to.join(&folder)));
                any = true;
            }
        }
        if let Some(backend) = chosen.get(&id).filter(|b| b.as_str().is_some_and(|b| game[b].is_string())) {
            game["backend"] = backend.clone();
        }
        if any {
            games.push(game);
        }
    }
    let count = games.len();
    write(&to.join("windows-games.json"), &serde_json::to_string_pretty(&Value::Array(games)).map_err(|e| e.to_string())?)?;
    Ok(count)
}

fn native(path: &Path) -> String {
    let text = path.to_string_lossy().into_owned();
    if cfg!(windows) { text.replace('/', "\\") } else { text }
}

/// A path's parts in small letters, without Windows' long-path mark. None
/// for one that isn't a plain full path (another PC's, or with .. in it).
fn parts(path: &str) -> Option<Vec<String>> {
    let path = path.replace('\\', "/");
    let path = path.strip_prefix("//?/").unwrap_or(&path);
    if path.starts_with("//") || path.starts_with("UNC/") {
        return None;
    }
    let full = path.starts_with('/') || path.as_bytes().get(1) == Some(&b':');
    let list: Vec<String> = path.split('/').filter(|p| !p.is_empty() && *p != ".").map(str::to_lowercase).collect();
    (full && !list.iter().any(|p| p == "..")).then_some(list)
}

fn checked_profile(file: &Path, app: &Path) -> Option<Value> {
    let profile = read_json(file)?;
    let app = parts(&app.to_string_lossy())?;
    let own = |v: &Value| v.as_str().and_then(parts).is_some_and(|p| p.starts_with(&app));
    let steam = |v: &Value| {
        v.as_str().and_then(parts).is_some_and(|p| {
            p.last().is_some_and(|name| name == "steam.exe") || p.windows(2).any(|two| two[0] == "steamapps" && two[1] == "common")
        })
    };
    for key in ["service", "manifest", "encoder", "tracking"] {
        if !own(&profile[key]) {
            return None;
        }
    }
    for key in ["application", "openvr_runtime", "openvr_loader", "steamvr_driver", "working_directory"] {
        let value = &profile[key];
        if !value.is_null() && !own(value) && !(steam(value) && key != "steamvr_driver") {
            return None;
        }
    }
    let dirs = profile["library_dirs"].as_array().cloned().unwrap_or_default();
    (dirs.iter().all(own) && profile["steam_launch"] != Value::Bool(true)).then_some(profile)
}

/// meteor.toml names the copy's own PCVR folder, never one in AppData.
fn own_pcvr_folder(userdata: &Path) -> Result<(), String> {
    let file = userdata.join("Roaming/meteor.toml");
    let Ok(text) = std::fs::read_to_string(&file) else { return Ok(()) };
    let mut toml: toml_edit::DocumentMut = text.parse().map_err(|e| format!("{}: {e}", file.display()))?;
    let own = userdata.join("Local/xr/windows");
    let Some(xr) = toml.get_mut("xr").and_then(|t| t.as_table_like_mut()) else { return Ok(()) };
    if own.join("xr-windows.json").is_file() {
        xr.insert("runtime_root", toml_edit::value(native(&own)));
    } else if xr.get("runtime_root").is_some() {
        xr.remove("runtime_root");
        xr.insert("enabled", toml_edit::value(false));
    }
    write(&file, &toml.to_string())
}

pub struct Prepare<'a> {
    pub userdata: &'a Path,
    /// This install's folder (Program Files): PCVR's own programs are there.
    pub app: &'a Path,
    /// The user's AppData\Local folder of Meteor.
    pub local: &'a Path,
    /// Just copied from AppData for the first time.
    pub first: bool,
    /// The user chose to take out what `list` showed.
    pub remove_commands: bool,
}

pub fn prepare(what: &Prepare, genuine: impl Fn(&Path) -> bool) -> Result<Vec<String>, String> {
    let userdata = what.userdata;
    let mut notes = Vec::new();
    let checked = userdata.join("Roaming").join(CHECKED);
    std::fs::create_dir_all(userdata.join("Roaming")).map_err(|e| e.to_string())?;
    std::fs::create_dir_all(userdata.join("Local")).map_err(|e| e.to_string())?;
    if what.first {
        remove_commands(userdata)?;
        notes.push("commands and program paths left out".to_string());
    } else if what.remove_commands {
        // Kept beside: an answer given too quickly can be put right by hand.
        let aside = (1..).map(|n| userdata.join(format!("Roaming/taken-out-{n}"))).find(|p| !p.exists()).expect("a free name");
        std::fs::create_dir_all(&aside).map_err(|e| e.to_string())?;
        for name in ["Local/host-config/apps.json", "Local/host-config/sunshine.conf", "Roaming/meteor.toml"] {
            let file = userdata.join(name);
            if file.is_file() {
                std::fs::copy(&file, aside.join(file.file_name().unwrap_or_default())).map_err(|e| format!("{}: {e}", file.display()))?;
            }
        }
        remove_commands(userdata)?;
        notes.push("commands and program paths taken out, the old files are in taken-out".to_string());
    }
    if what.first || !checked.is_file() {
        let removed = check_libraries(userdata, genuine)?;
        notes.push(format!("{removed} files among the downloaded libraries were not Meteor's own downloads"));
        new_login(userdata)?;
        notes.push("the host gets a new login".to_string());
    }
    let games = import_pcvr(userdata, &what.local.join("xr/windows"), what.app)?;
    own_pcvr_folder(userdata)?;
    notes.push(format!("{games} PCVR games"));
    write(&checked, "Setup has been through this copy: commands, libraries and the host's login.\n")?;
    Ok(notes)
}

/// Before Setup copies the folders back to AppData ("Run Meteor as
/// administrator" turned off, or Meteor taken out): what was left out when
/// the copy was made is taken from the user's own files again, or it would be
/// lost there. Changes only the copy, which Setup copies next.
pub fn back(userdata: &Path, local: &Path, roaming: &Path) -> Result<(), String> {
    let (mine, theirs) = (userdata.join("Local/host-config"), local.join("host-config"));
    rename_folder(&mine, KEYS, "credentials")?;
    let own_apps = read_json(&mine.join("apps.json")).is_some_and(|apps| {
        apps["apps"].as_array().is_some_and(|list| list.iter().any(|app| !DEFAULT_APPS.contains(&app["name"].as_str().unwrap_or("?"))))
    });
    if !own_apps && theirs.join("apps.json").is_file() {
        remove(&mine.join("apps.json"))?;
    }
    if let (Ok(conf), Ok(old)) = (std::fs::read_to_string(mine.join("sunshine.conf")), std::fs::read_to_string(theirs.join("sunshine.conf"))) {
        let here = conf_options(&conf);
        let mut conf = conf.trim_end().to_string();
        for (key, value) in conf_options(&old) {
            if names_a_program(&key) && !MANAGED_FILES.contains(&key.as_str()) && holds_something(&value) && !here.iter().any(|(k, _)| *k == key) {
                conf.push_str(&format!("\n{key} = {}", value.replace(['\r', '\n'], " ")));
            }
        }
        write(&mine.join("sunshine.conf"), &format!("{conf}\n"))?;
    }
    if let (Some(mut state), Some(old)) = (read_json(&mine.join("sunshine_state.json")), read_json(&theirs.join("sunshine_state.json"))) {
        for device in state.pointer_mut("/root/named_devices").and_then(Value::as_array_mut).into_iter().flatten() {
            let Some(before) = devices(&old).find(|d| d["uuid"].is_string() && d["uuid"] == device["uuid"]) else { continue };
            for key in ["do", "undo"] {
                if device.get(key).is_none() && let Some(commands) = before.get(key) {
                    device[key] = commands.clone();
                }
            }
        }
        write(&mine.join("sunshine_state.json"), &serde_json::to_string_pretty(&state).map_err(|e| e.to_string())?)?;
    }
    let read_toml = |path: PathBuf| std::fs::read_to_string(path).ok().and_then(|t| t.parse::<toml_edit::DocumentMut>().ok());
    if let Some(mut toml) = read_toml(userdata.join("Roaming/meteor.toml")) {
        let old = read_toml(roaming.join("meteor.toml")).unwrap_or_default();
        for key in METEOR_PATHS {
            if toml.get(key).is_none() && let Some(value) = old.get(key).and_then(|v| v.as_value()) {
                toml.insert(key, toml_edit::Item::Value(value.clone()));
            }
        }
        for (key, value) in old.get("host_env").and_then(|t| t.as_table_like()).into_iter().flat_map(|t| t.iter()) {
            if toml.get("host_env").and_then(|t| t.get(key)).is_none() && let Some(value) = value.as_value() {
                toml["host_env"][key] = toml_edit::Item::Value(value.clone());
            }
        }
        if let Some(xr) = toml.get_mut("xr").and_then(|t| t.as_table_like_mut()) {
            match old.get("xr").and_then(|t| t.get("runtime_root")).and_then(|v| v.as_value()) {
                Some(folder) => xr.insert("runtime_root", toml_edit::Item::Value(folder.clone())),
                None => xr.remove("runtime_root"),
            };
        }
        write(&userdata.join("Roaming/meteor.toml"), &toml.to_string())?;
    }
    remove(&userdata.join("Roaming").join(CHECKED))
}

/// Windows: the rights of this file of the administrator copy. Setup sets
/// the folders' (Admin-Copy.ps1).
#[cfg(windows)]
pub fn close_to_others(file: &Path) {
    icacls(file, &["/inheritance:r", "/grant:r", "*S-1-5-32-544:F", "*S-1-5-18:F", "/Q"]);
}

/// Windows: this folder and everything in it have the rights of the folder it
/// is in, and none of their own.
#[cfg(windows)]
pub fn take_folder_rights(folder: &Path) {
    icacls(folder, &["/reset", "/T", "/C", "/Q"]);
}

#[cfg(windows)]
fn icacls(path: &Path, options: &[&str]) {
    use std::os::windows::process::CommandExt;
    let icacls = std::env::var_os("SystemRoot").map(PathBuf::from).unwrap_or_else(|| "C:\\Windows".into()).join("System32\\icacls.exe");
    let done = std::process::Command::new(icacls)
        .arg(path)
        .args(options)
        .creation_flags(windows_sys::Win32::System::Threading::CREATE_NO_WINDOW)
        .stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .status();
    if !done.as_ref().is_ok_and(|status| status.success()) {
        log::warn!("Can't close {} to other accounts: {done:?}", path.display());
    }
}

/// `--admin-copy list USERDATA FILE`: what `list` finds, into FILE (UTF-8,
/// for Setup). `--admin-copy prepare USERDATA APP LOCAL [--first] [--remove-commands]`.
/// `--admin-copy back USERDATA LOCAL ROAMING`.
pub fn command(args: &[String]) -> Result<Vec<String>, String> {
    let path = |i: usize| args.get(i).map(PathBuf::from).filter(|p| p.is_absolute()).ok_or_else(|| "a full path is missing".to_string());
    let has = |flag: &str| args.iter().any(|a| a == flag);
    match args.first().map(String::as_str) {
        Some("list") => {
            let userdata = path(1)?;
            let found = if userdata.join("Roaming").join(CHECKED).is_file() { Vec::new() } else { list(&userdata) };
            std::fs::write(path(2)?, format!("\u{feff}{}", found.join("\r\n"))).map_err(|e| e.to_string())?;
            Ok(vec![format!("{} found", found.len())])
        }
        Some("prepare") => prepare(
            &Prepare { userdata: &path(1)?, app: &path(2)?, local: &path(3)?, first: has("--first"), remove_commands: has("--remove-commands") },
            crate::download::is_own_library,
        ),
        Some("back") => back(&path(1)?, &path(2)?, &path(3)?).map(|()| vec!["ready to copy back".into()]),
        _ => Err("use list, prepare or back".into()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    struct Folder(PathBuf);
    impl Folder {
        fn new(name: &str) -> Self {
            let dir = std::env::temp_dir().join(format!("meteor-admin-copy-{name}-{}", std::process::id()));
            let _ = std::fs::remove_dir_all(&dir);
            std::fs::create_dir_all(&dir).unwrap();
            Self(dir)
        }
        fn put(&self, name: &str, text: impl AsRef<[u8]>) {
            let path = self.0.join(name);
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(path, text).unwrap();
        }
        fn text(&self, name: &str) -> String {
            std::fs::read_to_string(self.0.join(name)).unwrap_or_default()
        }
        fn json(&self, name: &str) -> Value {
            serde_json::from_str(&self.text(name)).unwrap()
        }
        fn has(&self, name: &str) -> bool {
            self.0.join(name).exists()
        }
        fn prepare(&self, first: bool, remove_commands: bool) -> Result<Vec<String>, String> {
            prepare(
                &Prepare { userdata: &self.0.join("copy"), app: &self.0.join("app"), local: &self.0.join("local"), first, remove_commands },
                |file| std::fs::read(file).is_ok_and(|b| b == b"nvidia"),
            )
        }
        /// A copy with everything in it that runs something.
        fn fill(&self) {
            self.put("copy/Local/host-config/apps.json", json!({"env":{},"apps":[
                {"name":"Desktop","image-path":"desktop.png"},
                {"name":"Steam Big Picture","prep-cmd":[{"do":"","undo":"steam://close/bigpicture","elevated":false}],"detached":["steam://open/bigpicture"]},
                {"name":"Game","cmd":"C:\\Users\\x\\bad.exe"}]}).to_string());
            self.put("copy/Local/host-config/sunshine.conf",
                "port = 47989\nsunshine_name = my-pc\nglobal_prep_cmd = [\n {\"do\":\"bad.exe\",\"undo\":\"\",\"elevated\":true}\n]\nmax_bitrate = 5\n# note\rserver_cmd = [{\"cmd\":\"hidden.exe\"}]\rfec_percentage = 7\ndd_mode_remapping = {\"a\":[]}\nLossless_Scaling_Path = C:\\bad\n");
            self.put("copy/Local/host-config/sunshine_state.json", json!({"username":"nightfall","salt":"s","password":"h","root":{"uniqueid":"U",
                "session_tokens":[{"a":1}],"named_devices":[{"name":"Frame","cert":"CERT","uuid":"1","perm":"9","allow_client_commands":"true",
                "do":[{"cmd":"bad.exe","elevated":true}],"undo":[{"cmd":"bad2.exe"}],"config_overrides":{"max_bitrate":"3","global_prep_cmd":"[]"}}]}}).to_string());
            self.put("copy/Local/host-config/sunshine_state.json.bak", "old");
            self.put("copy/Local/host-config/vibeshine_state.json", json!({"root":{"api_tokens":[{"hash":"planted"}],"last_notified_version":"1"}}).to_string());
            self.put("copy/Local/host-config/credentials/cakey.pem", "HOSTKEY");
            self.put("copy/Local/meteor.key", "METEORKEY");
            self.put("copy/Local/runtime/tensorrt-10.16.1/nvinfer_10.dll", "nvidia");
            self.put("copy/Local/runtime/tensorrt-10.16.1/other.dll", "bad");
            self.put("copy/Local/tensorrt/engine/plan", "x");
            self.put("copy/Local/models/own.ncnn.param", "model");
            self.put("copy/Roaming/host.toml", "choice = \"bundled\"\nbase = 47989\nuser = \"nightfall\"\npassword = \"readable\"\n");
            self.put("copy/Roaming/state.toml", "model = \"m\"\n");
            self.put("copy/Roaming/xr-trusted-headsets.json", "[]");
            self.put("copy/Roaming/meteor.toml", format!("# mine\nsunshine_port = 47989\nhost_binary = 'C:\\bad.exe'\nncnn_lib = 'C:\\bad.dll'\n[host_env]\nMETEOR_WINDOWS_MULTIMONITOR = \"1\"\nPATH = 'C:\\bad'\n[xr]\nenabled = true\nruntime_root = '{}'\n", self.0.join("local/xr/windows").display()));
            self.fill_pcvr();
        }
        fn fill_pcvr(&self) {
            let app = |p: &str| self.0.join("app").join(p).to_string_lossy().into_owned();
            let good = json!({"service":app("runtime/xr/bin/s.exe"),"manifest":app("m.json"),"encoder":app("e.dll"),"tracking":app("t.dll"),
                "library_dirs":[app("runtime/xr/bin")],"steamvr_driver":app("runtime/xr/steamvr"),"steam_app_id":"438100",
                "application":"C:\\Program Files (x86)\\Steam\\steam.exe","openvr_runtime":"C:\\Program Files (x86)\\Steam\\steamapps\\common\\SteamVR"});
            let mut planted = good.clone();
            planted["service"] = json!("C:\\Users\\x\\bad.exe");
            self.put("local/xr/windows/xr-windows.json", good.to_string());
            self.put("local/xr/windows/steamvr-runtime/xr-windows.json", good.to_string());
            self.put("local/xr/windows/profiles/438100/steamvr/xr-windows.json", good.to_string());
            self.put("local/xr/windows/profiles/7/steamvr/xr-windows.json", planted.to_string());
            let profile = |id: &str| self.0.join(format!("local/xr/windows/profiles/{id}/steamvr")).to_string_lossy().into_owned();
            self.put("local/xr/windows/windows-games.json", json!([
                {"app_id":"438100","name":"VRChat","backend":"steamvr","monado":null,"steamvr":profile("438100"),"requires_steamvr":false},
                {"app_id":"7","name":"Planted","backend":"steamvr","monado":null,"steamvr":profile("7"),"requires_steamvr":false},
                {"app_id":"../..","name":"Bad id","backend":"steamvr","monado":null,"steamvr":profile("7"),"requires_steamvr":false}]).to_string());
        }
    }
    impl Drop for Folder {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn a_first_copy_keeps_pairings_and_settings_and_no_commands() {
        let f = Folder::new("first");
        f.fill();
        // A mark that is already in AppData doesn't count.
        f.put(&format!("copy/Roaming/{CHECKED}"), "planted");
        f.prepare(true, false).unwrap();
        assert!(!f.has("copy/Local/host-config/apps.json"));
        let conf = f.text("copy/Local/host-config/sunshine.conf");
        for kept in ["port = 47989\n", "sunshine_name = my-pc\n", "max_bitrate = 5\n", "fec_percentage = 7\n", "dd_mode_remapping = {\"a\":[]}\n"] {
            assert!(conf.contains(kept), "{kept} missing in {conf}");
        }
        assert!(!conf.contains("cmd") && !conf.contains("bad") && !conf.contains("hidden"), "{conf}");
        let state = f.json("copy/Local/host-config/sunshine_state.json");
        let device = &state["root"]["named_devices"][0];
        assert_eq!((device["cert"].as_str(), device["uuid"].as_str(), device["perm"].as_str()), (Some("CERT"), Some("1"), Some("9")));
        assert_eq!(state["root"]["uniqueid"], "U");
        assert!(device.get("do").is_none() && device.get("undo").is_none());
        assert_eq!(device["config_overrides"], json!({"max_bitrate":"3"}));
        assert_eq!(f.text("copy/Local/host-config/credentials/cakey.pem"), "HOSTKEY");
        assert_eq!(f.text("copy/Local/meteor.key"), "METEORKEY");
        assert_eq!(f.text("copy/Roaming/state.toml"), "model = \"m\"\n");
        assert!(f.has("copy/Local/models/own.ncnn.param") && f.has("copy/Roaming/xr-trusted-headsets.json"));
        // Login and web sign-ins.
        let host: crate::host::State = toml::from_str(&f.text("copy/Roaming/host.toml")).unwrap();
        assert!(host.password.is_empty() && host.base == Some(47989) && host.choice == crate::host::Choice::Bundled);
        assert!(state["root"].get("session_tokens").is_none());
        let web = f.json("copy/Local/host-config/vibeshine_state.json");
        assert!(web["root"].get("api_tokens").is_none() && web["root"]["last_notified_version"] == "1");
        assert!(!f.has("copy/Local/host-config/sunshine_state.json.bak"));
        // Libraries.
        assert!(f.has("copy/Local/runtime/tensorrt-10.16.1/nvinfer_10.dll"));
        assert!(!f.has("copy/Local/runtime/tensorrt-10.16.1/other.dll") && !f.has("copy/Local/tensorrt"));
        // Meteor's settings, still readable by Meteor.
        let toml_text = f.text("copy/Roaming/meteor.toml");
        let config: crate::config::Config = toml::from_str(&toml_text).unwrap();
        assert!(config.host_binary.is_none() && config.ncnn_lib.is_none() && config.sunshine_port == Some(47989));
        assert_eq!(config.host_env.keys().collect::<Vec<_>>(), [METEOR_ENV]);
        assert!(toml_text.starts_with("# mine"));
        assert!(list(&f.0.join("copy")).is_empty());
    }

    #[test]
    fn pcvr_uses_the_copys_own_list_and_only_known_programs() {
        let f = Folder::new("pcvr");
        f.fill();
        f.prepare(true, false).unwrap();
        let own = f.0.join("copy/Local/xr/windows");
        let config: crate::config::Config = toml::from_str(&f.text("copy/Roaming/meteor.toml")).unwrap();
        assert!(config.xr.enabled);
        assert_eq!(config.xr.runtime_root().to_string_lossy().replace('\\', "/"), own.to_string_lossy().replace('\\', "/"));
        let games = f.json("copy/Local/xr/windows/windows-games.json");
        assert_eq!(games.as_array().unwrap().len(), 1);
        assert_eq!(games[0]["app_id"], "438100");
        assert!(games[0]["steamvr"].as_str().unwrap().replace('\\', "/").starts_with(&own.to_string_lossy().replace('\\', "/")));
        assert!(!f.has("copy/Local/xr/windows/profiles/7"));
        // A backend chosen in the copy's tray stays through an update, when it still exists.
        let mut chosen = games.clone();
        chosen[0]["backend"] = json!("monado");
        f.put("copy/Local/xr/windows/windows-games.json", chosen.to_string());
        f.prepare(false, false).unwrap();
        assert_eq!(f.json("copy/Local/xr/windows/windows-games.json")[0]["backend"], "steamvr");
        // Another main profile: PCVR goes off.
        f.put("local/xr/windows/xr-windows.json", json!({"service":"C:\\bad.exe"}).to_string());
        f.prepare(false, false).unwrap();
        let config: crate::config::Config = toml::from_str(&f.text("copy/Roaming/meteor.toml")).unwrap();
        assert!(!config.xr.enabled && config.xr.runtime_root.is_none());
    }

    #[test]
    fn an_older_copy_is_listed_asked_about_and_then_left_alone() {
        let f = Folder::new("older");
        f.fill();
        let copy = f.0.join("copy");
        let found = list(&copy);
        for part in ["App \"Game\"", "global_prep_cmd", "server_cmd", "Lossless_Scaling_Path", "Paired device \"Frame\"", "host_binary", "ncnn_lib", "host_env PATH"] {
            assert!(found.iter().any(|line| line.contains(part)), "{part} not in {found:?}");
        }
        assert_eq!(found.len(), 8, "{found:?}");
        // Kept: everything is as it was, but the login, the web sign-ins and strange libraries.
        let apps = f.text("copy/Local/host-config/apps.json");
        f.prepare(false, false).unwrap();
        assert_eq!(f.text("copy/Local/host-config/apps.json"), apps);
        assert_eq!(list(&copy).len(), 8);
        assert!(f.text("copy/Roaming/host.toml").contains("password = \"\""));
        assert!(!f.has("copy/Local/runtime/tensorrt-10.16.1/other.dll"));
        // Not asked again, and the next install leaves login and engines alone.
        let out = f.0.join("found.txt");
        command(&["list".into(), copy.to_string_lossy().into_owned(), out.to_string_lossy().into_owned()]).unwrap();
        assert_eq!(f.text("found.txt"), "\u{feff}");
        f.put("copy/Roaming/host.toml", "password = \"new\"\n");
        f.put("copy/Local/tensorrt/engine/plan", "x");
        f.prepare(false, false).unwrap();
        assert!(f.text("copy/Roaming/host.toml").contains("\"new\"") && f.has("copy/Local/tensorrt/engine/plan"));
    }

    #[test]
    fn taking_the_commands_out_keeps_the_old_files_aside() {
        let f = Folder::new("remove");
        f.fill();
        f.prepare(false, true).unwrap();
        assert!(list(&f.0.join("copy")).is_empty());
        assert!(f.text("copy/Roaming/taken-out-1/apps.json").contains("bad.exe"));
        assert!(f.text("copy/Local/host-config/sunshine_state.json").contains("CERT"));
    }

    #[test]
    fn an_empty_first_copy_and_the_hosts_own_apps_are_fine() {
        let f = Folder::new("empty");
        f.prepare(true, false).unwrap();
        assert!(f.has(&format!("copy/Roaming/{CHECKED}")) && !f.has("copy/Roaming/host.toml"));
        f.put("copy/Local/host-config/sunshine.conf", "global_prep_cmd = []\nserver_cmd = [ ]\nlog_path = C:/x/sunshine.log\nfile_apps = a\n");
        f.put("copy/Local/host-config/apps.json", json!({"apps":[{"name":"Steam Big Picture","detached":["steam://open/bigpicture"]}]}).to_string());
        assert!(list(&f.0.join("copy")).is_empty(), "{:?}", list(&f.0.join("copy")));
        f.put("copy/Local/host-config/apps.json", json!({"apps":[{"name":"Steam Big Picture","detached":["steam://open/bigpicture & bad.exe"]}]}).to_string());
        assert_eq!(list(&f.0.join("copy")).len(), 1);
    }

    #[test]
    fn going_back_brings_the_left_out_commands_back() {
        let f = Folder::new("back");
        f.fill();
        for folder in ["Local/host-config", "Roaming"] {
            for file in std::fs::read_dir(f.0.join("copy").join(folder)).unwrap().flatten().filter(|e| e.path().is_file()) {
                f.put(&format!("{}/{}", folder.replace("Local", "local").replace("Roaming", "roaming"), file.file_name().to_string_lossy()), std::fs::read(file.path()).unwrap());
            }
        }
        f.prepare(true, false).unwrap();
        // The host wrote its own apps, and a setting changed, in the copy.
        f.put("copy/Local/host-config/apps.json", json!({"apps":[{"name":"Desktop"}]}).to_string());
        let conf = f.text("copy/Local/host-config/sunshine.conf").replace("max_bitrate = 5", "max_bitrate = 9");
        f.put("copy/Local/host-config/sunshine.conf", conf);
        rename_folder(&f.0.join("copy/Local/host-config"), "credentials", KEYS).unwrap();
        f.put(&format!("copy/Local/host-config/{KEYS}/cacert.pem"), "cert");
        back(&f.0.join("copy"), &f.0.join("local"), &f.0.join("roaming")).unwrap();
        assert!(f.has("copy/Local/host-config/credentials/cacert.pem"));
        assert!(!f.has("copy/Local/host-config/apps.json"));
        let found = list(&f.0.join("copy"));
        for part in ["global_prep_cmd", "Lossless_Scaling_Path", "Paired device", "host_binary", "ncnn_lib", "host_env PATH"] {
            assert!(found.iter().any(|line| line.contains(part)), "{part} not in {found:?}");
        }
        assert!(f.text("copy/Local/host-config/sunshine.conf").contains("max_bitrate = 9"));
        let config: crate::config::Config = toml::from_str(&f.text("copy/Roaming/meteor.toml")).unwrap();
        assert_eq!(config.xr.runtime_root(), f.0.join("local/xr/windows"));
        assert!(config.xr.enabled && !f.has(&format!("copy/Roaming/{CHECKED}")));
    }

    #[test]
    fn unreadable_files_are_not_carried_over() {
        let f = Folder::new("broken");
        f.put("copy/Local/host-config/sunshine_state.json", "{ \"root\": ");
        f.put("copy/Roaming/meteor.toml", "host_binary = = x");
        f.put("copy/Roaming/host.toml", "password = = x");
        f.prepare(true, false).unwrap();
        assert!(!f.has("copy/Local/host-config/sunshine_state.json") && !f.has("copy/Roaming/meteor.toml") && !f.has("copy/Roaming/host.toml"));
    }

    #[test]
    fn paths_with_tricks_are_refused() {
        let own = parts("C:\\Program Files\\App").unwrap();
        assert!(parts("\\\\?\\c:\\program files\\APP\\x.exe").unwrap().starts_with(&own));
        assert!(!parts("C:\\Program Files\\App2\\x.exe").unwrap().starts_with(&own));
        for bad in ["C:\\Program Files\\App\\..\\..\\Users\\x.exe", "\\\\server\\share\\x.exe", "\\\\?\\UNC\\server\\x.exe", "x.exe"] {
            assert!(parts(bad).is_none(), "{bad}");
        }
    }
}
