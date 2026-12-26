//! Steam Frame port: "Share the clipboard with headsets" (tray, on by default).
//!
//! A headset copies and pastes through the host's own paired clipboard API
//! (`/actions/clipboard`, only during a stream). That traffic is encrypted
//! between the headset and the host, so Meteor can't filter it; it switches
//! the host's per-headset clipboard permissions instead. While the option is
//! off, every paired headset's clipboard permissions are taken away, again
//! at each stream start (a headset paired since then gets all permissions).
//! Meteor never reads or logs clipboard text.
//!
//! The host ends a headset's stream whenever its permissions shrink, so
//! turning sharing off waits until no stream runs through Meteor and none
//! was set up in the last few seconds, then takes the permissions away.
//! Turning it on applies at once (adding permissions keeps the stream).

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;

/// The file whose presence turns clipboard sharing off.
const OFF_FILE: &str = "clipboard-sharing-off";
/// The host's clipboard permission bits (Vibepollo `PERM::clipboard_set`
/// and `PERM::clipboard_read`).
pub const CLIPBOARD_PERMS: u32 = (1 << 16) | (1 << 17);

static SHARING: std::sync::OnceLock<AtomicBool> = std::sync::OnceLock::new();
/// Meteor's stream counters, to tell whether a stream is running.
static STATS: std::sync::OnceLock<Arc<crate::proxy::Stats>> = std::sync::OnceLock::new();
/// A waiter thread is already holding an "off" until streams end.
static WAITING: AtomicBool = AtomicBool::new(false);
/// How long after an RTSP SETUP a starting stream still counts as running.
const SETUP_GRACE_MS: u64 = 20_000;
/// How often the waiter looks again.
const WAIT_POLL_MS: u64 = 2_000;

/// Gives the guard Meteor's stream counters (main, once at startup).
pub fn watch_streams(stats: Arc<crate::proxy::Stats>) {
    let _ = STATS.set(stats);
}

fn flag() -> &'static AtomicBool {
    SHARING.get_or_init(|| AtomicBool::new(!crate::config::config_dir().join(OFF_FILE).exists()))
}

pub fn sharing_enabled() -> bool {
    flag().load(Ordering::Relaxed)
}

pub fn set_sharing(on: bool) -> std::io::Result<()> {
    let path = crate::config::config_dir().join(OFF_FILE);
    if on {
        match std::fs::remove_file(&path) {
            Err(error) if error.kind() != std::io::ErrorKind::NotFound => return Err(error),
            _ => {},
        }
    } else {
        std::fs::create_dir_all(crate::config::config_dir())?;
        std::fs::write(&path, "Clipboard sharing with headsets is off (Meteor's tray).\n")?;
    }
    flag().store(on, Ordering::Relaxed);
    if on { apply_in_background(); } else { apply_when_no_stream(); }
    Ok(())
}

/// Whether a stream runs through Meteor, or one was set up moments ago.
fn stream_running() -> bool {
    let Some(stats) = STATS.get() else { return false };
    let now = crate::proxy::now_ms();
    stats.video_clients.lock().is_ok_and(|c| !c.is_empty())
        || stats.rtsp_setups.lock().is_ok_and(|s| s.values().any(|at| now.saturating_sub(*at) < SETUP_GRACE_MS))
}

/// Takes the clipboard permissions away now if no stream is running, else
/// once the streams have ended (the host would end a running stream).
fn apply_when_no_stream() {
    if !stream_running() {
        apply_in_background();
        return;
    }
    if WAITING.swap(true, Ordering::SeqCst) { return; }
    log::info!("Clipboard sharing with headsets off: applies when the current stream ends (changing it now would end the stream)");
    std::thread::spawn(|| {
        loop {
            std::thread::sleep(std::time::Duration::from_millis(WAIT_POLL_MS));
            if sharing_enabled() { break; }
            if !stream_running() {
                apply_in_background();
                break;
            }
        }
        WAITING.store(false, Ordering::SeqCst);
    });
}

/// The permissions to give a headset, from the ones it would otherwise get.
pub fn allowed(perm: u32) -> u32 {
    if sharing_enabled() { perm } else { perm & !CLIPBOARD_PERMS }
}

/// A client from the host's `/api/clients/list` with its clipboard
/// permissions set as the option says, or None when it already is.
#[cfg_attr(not(windows), allow(dead_code))]
fn updated_client(client: &serde_json::Value, on: bool) -> Option<serde_json::Value> {
    let perm = client.get("perm")?.as_u64()? as u32;
    let wanted = if on { perm | CLIPBOARD_PERMS } else { perm & !CLIPBOARD_PERMS };
    if wanted == perm { return None; }
    let mut client = client.clone();
    let fields = client.as_object_mut()?;
    fields.remove("last_seen");
    fields.insert("perm".into(), wanted.into());
    Some(client)
}

/// At a stream's start: while the option is off, takes the clipboard
/// permissions away again once that stream has ended (doing it now would
/// end the stream that is starting). Headsets already without them are
/// left alone, so this only matters for one paired outside Meteor.
pub fn on_stream_setup() {
    if !sharing_enabled() { apply_when_no_stream(); }
}

fn apply_in_background() {
    #[cfg(windows)]
    std::thread::spawn(|| {
        let on = sharing_enabled();
        match apply(on) {
            Ok(0) => {},
            Ok(n) => log::info!("Clipboard sharing with headsets {}: updated {n} paired headset(s)", if on { "on" } else { "off" }),
            Err(error) => log::warn!("Clipboard sharing setting not applied: {error}"),
        }
    });
}

#[cfg(windows)]
fn apply(on: bool) -> Result<usize, String> {
    let state = crate::host::load_state();
    if !matches!(state.choice, crate::host::Choice::Bundled) || state.user.is_empty() { return Ok(0); }
    let Some(base) = state.base else { return Ok(0) };
    let (agent, auth) = (crate::discovery::vibepollo_agent(), crate::discovery::vibepollo_basic_auth(&state.user, &state.password));
    let host_port = base + 1;
    let mut reply = agent
        .get(format!("https://127.0.0.1:{host_port}/api/clients/list"))
        .header("Authorization", &auth)
        .call()
        .map_err(|e| format!("listing paired headsets: {e}"))?;
    let list: serde_json::Value = serde_json::from_str(
        &reply.body_mut().with_config().limit(1 << 20).read_to_string().map_err(|e| e.to_string())?,
    ).map_err(|e| e.to_string())?;
    let mut updated = 0;
    for client in list["named_certs"].as_array().map(Vec::as_slice).unwrap_or(&[]) {
        let Some(body) = updated_client(client, on) else { continue };
        agent
            .post(format!("https://127.0.0.1:{host_port}/api/clients/update"))
            .header("Authorization", &auth)
            .header("Content-Type", "application/json")
            .send(body.to_string().as_bytes())
            .map_err(|e| format!("updating a paired headset: {e}"))?;
        updated += 1;
    }
    Ok(updated)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_the_clipboard_permissions_change_and_everything_else_is_kept() {
        let client = serde_json::json!({"uuid": "u", "name": "Frame", "perm": 0x0703_1F00u32,
            "display_mode": "1920x1080x60", "do": [{"cmd": "x"}], "last_seen": 5});
        let off = updated_client(&client, false).expect("changes");
        assert_eq!(off["perm"], 0x0700_1F00u32);
        assert_eq!(off["name"], "Frame");
        assert_eq!(off["display_mode"], "1920x1080x60");
        assert_eq!(off["do"][0]["cmd"], "x");
        assert!(off.get("last_seen").is_none());
        assert!(updated_client(&off, false).is_none());
        let on = updated_client(&off, true).expect("changes back");
        assert_eq!(on["perm"].as_u64().unwrap() as u32 & CLIPBOARD_PERMS, CLIPBOARD_PERMS);
    }
}
