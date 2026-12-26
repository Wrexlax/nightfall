//! Steam Frame port: Hide PC Cursor, picked in the tray menu or on the
//! headset (Nightfall's Control > Hide PC Cursor), kept in step both ways.
//!
//! The same way as the Stream Connection choice (proxy.rs, LINK_WANTED): a
//! pick in the tray menu raises a number. A streaming headset reads the
//! choice and that number from /meteor/link every couple of seconds and
//! follows a pick it hasn't seen; it asks for that page as
//! `/meteor/link?cursor=<0|1>&crev=<number it has seen>`, and once that
//! number is the current one, its own choice is taken as the choice. So the
//! last change wins, whichever side made it. Hiding is done by the headset
//! (it asks the host to leave the cursor out of the picture); Meteor only
//! carries the choice.

use std::sync::atomic::{AtomicBool, AtomicU8, Ordering};

/// Whether the PC's cursor is hidden in the headset's picture.
pub static HIDDEN: AtomicBool = AtomicBool::new(false);
/// The number of the last pick in the tray menu; 0 = none since Meteor started.
pub static REV: AtomicU8 = AtomicU8::new(0);

/// A pick in the tray menu.
pub fn pick(hidden: bool) {
    HIDDEN.store(hidden, Ordering::Relaxed);
    // Never 0: that number means "no pick since Meteor started".
    let next = REV.load(Ordering::Relaxed).wrapping_add(1).max(1);
    REV.store(next, Ordering::Relaxed);
}

/// What a streaming headset says: its choice, and the pick number it has
/// seen. Taken only once it has seen the latest pick.
pub fn told(hidden: bool, rev: u8) {
    if rev == REV.load(Ordering::Relaxed) {
        HIDDEN.store(hidden, Ordering::Relaxed);
    }
}

/// The "cursor" entry of /meteor/link.
pub fn page() -> serde_json::Value {
    serde_json::json!({"hidden": HIDDEN.load(Ordering::Relaxed), "rev": REV.load(Ordering::Relaxed)})
}

/// `cursor=1&crev=4` -> (true, 4); None unless both are there and make sense.
pub fn from_query(query: &str) -> Option<(bool, u8)> {
    let mut hidden = None;
    let mut rev = None;
    for pair in query.split('&') {
        match pair.split_once('=') {
            Some(("cursor", "0")) => hidden = Some(false),
            Some(("cursor", "1")) => hidden = Some(true),
            Some(("crev", value)) => rev = value.parse::<u8>().ok(),
            _ => {}
        }
    }
    Some((hidden?, rev?))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_last_change_wins_whichever_side_made_it() {
        assert_eq!(from_query("cursor=1&crev=4"), Some((true, 4)));
        assert_eq!(from_query("crev=0&cursor=0"), Some((false, 0)));
        assert_eq!(from_query("cursor=2&crev=4"), None);
        assert_eq!(from_query("cursor=1"), None);
        assert_eq!(from_query("crev=999&cursor=1"), None);
        REV.store(0, Ordering::Relaxed);
        HIDDEN.store(false, Ordering::Relaxed);
        // No tray pick yet: the headset's choice counts.
        told(true, 0);
        assert!(HIDDEN.load(Ordering::Relaxed));
        // A tray pick: a headset that hasn't seen it doesn't undo it.
        pick(false);
        assert_eq!(REV.load(Ordering::Relaxed), 1);
        told(true, 0);
        assert!(!HIDDEN.load(Ordering::Relaxed));
        // Once it has seen it, its next change counts again.
        told(true, 1);
        assert!(HIDDEN.load(Ordering::Relaxed));
        // The number never comes back to 0.
        REV.store(255, Ordering::Relaxed);
        pick(true);
        assert_eq!(REV.load(Ordering::Relaxed), 1);
        REV.store(0, Ordering::Relaxed);
        HIDDEN.store(false, Ordering::Relaxed);
    }
}
