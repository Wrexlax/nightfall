//! Which kind of headset last said hello (Steam Frame port).
//!
//! PC VR needs a part of the headset app that exists for Android headsets
//! only: a Steam Frame running this port has no use for the tray's PCVR menu,
//! and the menu being there suggests otherwise. The port's headset app names
//! itself in its hello (`X-Nightfall-Device: steam-frame` on `GET /meteor`);
//! any other hello, the original Nightfall's included, carries no such
//! header. The tray hides the PCVR menu while the last hello came from a
//! Steam Frame and shows it again as soon as another headset says hello.
//! Remembered across restarts in a one-line file beside meteor.toml.
//!
//! Nothing but the menu depends on this: PC VR itself is untouched, and a
//! headset the menu is hidden for can still do everything it could.

use std::sync::atomic::{AtomicU8, Ordering};

pub const UNKNOWN: u8 = 0;
pub const STEAM_FRAME: u8 = 1;
pub const OTHER: u8 = 2;

const HEADER: &str = "x-nightfall-device";
const FRAME_VALUE: &str = "steam-frame";
const NOT_READ: u8 = 255;

static LAST: AtomicU8 = AtomicU8::new(NOT_READ);

/// The kind a hello's headers name: a Steam Frame when the header says so,
/// otherwise another headset (the original app sends no such header).
pub fn from_headers(headers: &str) -> u8 {
    for line in headers.lines().skip(1) {
        if let Some((name, value)) = line.split_once(':') {
            if name.trim().eq_ignore_ascii_case(HEADER) {
                return if value.trim().eq_ignore_ascii_case(FRAME_VALUE) { STEAM_FRAME } else { OTHER };
            }
        }
    }
    OTHER
}

fn from_text(text: &str) -> u8 {
    match text.trim() {
        "steam-frame" => STEAM_FRAME,
        "other" => OTHER,
        _ => UNKNOWN,
    }
}

fn as_text(kind: u8) -> &'static str {
    match kind {
        STEAM_FRAME => "steam-frame",
        OTHER => "other",
        _ => "unknown",
    }
}

fn path() -> std::path::PathBuf {
    crate::config::config_dir().join("last-headset.txt")
}

/// The kind of headset that last said hello, as far back as the last run.
pub fn last() -> u8 {
    let kind = LAST.load(Ordering::Relaxed);
    if kind != NOT_READ {
        return kind;
    }
    let read = std::fs::read_to_string(path()).map(|text| from_text(&text)).unwrap_or(UNKNOWN);
    // Another thread may have noted a hello meanwhile; that one stands.
    match LAST.compare_exchange(NOT_READ, read, Ordering::Relaxed, Ordering::Relaxed) {
        Ok(_) => read,
        Err(now) => now,
    }
}

/// A headset said hello.
pub fn note(kind: u8) {
    if last() == kind {
        return;
    }
    LAST.store(kind, Ordering::Relaxed);
    log::info!("Headset kind: {} (the tray's PCVR menu is {})", as_text(kind), if kind == STEAM_FRAME { "hidden" } else { "shown" });
    if let Err(error) = std::fs::write(path(), as_text(kind)) {
        log::debug!("Could not remember the headset kind: {error}");
    }
}

/// Whether the tray should leave its PCVR menu out.
pub fn pc_vr_menu_hidden() -> bool {
    last() == STEAM_FRAME
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_hello_names_its_headset() {
        let frame = "GET /meteor HTTP/1.1\r\nHost: x\r\nX-Nightfall-Device: steam-frame\r\n\r\n";
        assert_eq!(from_headers(frame), STEAM_FRAME);
        let lower = "GET /meteor HTTP/1.1\r\nx-nightfall-device:  Steam-Frame \r\n\r\n";
        assert_eq!(from_headers(lower), STEAM_FRAME);
        // The original app, and anything else, sends no such header.
        assert_eq!(from_headers("GET /meteor HTTP/1.1\r\nHost: x\r\n\r\n"), OTHER);
        assert_eq!(from_headers("GET /meteor HTTP/1.1\r\nX-Nightfall-Device: something-else\r\n\r\n"), OTHER);
        // A request line that merely contains the words is not a header.
        assert_eq!(from_headers("GET /meteor?x-nightfall-device:steam-frame HTTP/1.1\r\n\r\n"), OTHER);
    }

    #[test]
    fn the_remembered_kind_round_trips() {
        for kind in [STEAM_FRAME, OTHER] {
            assert_eq!(from_text(as_text(kind)), kind);
        }
        assert_eq!(from_text(""), UNKNOWN);
        assert_eq!(from_text("quest"), UNKNOWN);
    }
}
