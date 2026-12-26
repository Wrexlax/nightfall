//! Whether someone is moving the PC's own mouse, for a streaming headset that
//! hides the PC's cursor (Steam Frame port).
//!
//! With Hide PC Cursor on, the cursor is left out of the stream's picture. A
//! person who sees the PC through the headset and takes its real mouse would
//! move something they can't see, so the headset shows the cursor while that
//! mouse moves.
//!
//! The headset's own pointer moves the same cursor: the streaming host passes
//! it on with Windows' `SendInput`. Windows' raw input tells the two apart: it
//! names the device a movement came from, and a movement made by a program has
//! none. Only that, how far and whether a button was used is looked at, and
//! nothing is kept but the time. A mouse or touchpad Windows names no device
//! for counts as a program: the cursor then stays hidden, as without this.
//!
//! Asked for like the cursor's shape (cursor_shape.rs): `/meteor/mouse?seen=0`
//! or `1`, only by an address that streams through Meteor, answered with
//! `{"moving": true}` once that differs from `seen`, or after `HOLD`. Windows
//! is listened to only while a headset asks.

use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;

pub use crate::cursor_shape::{HOLD, LOOK_EVERY};

/// Whether this build can tell (the discovery answer says so with
/// "mouse-moves", and a headset only asks a Meteor that does).
pub const SUPPORTED: bool = cfg!(windows);

/// How long after its last movement the mouse still counts as moving.
pub const QUIET_AFTER_MS: u64 = 3000;

/// How far the mouse has to go within `SHAKE_MS` to count, in its own steps:
/// a knock against the desk doesn't.
const FAR_ENOUGH: u32 = 6;
const SHAKE_MS: u64 = 400;

/// How long after the last question Windows is still listened to.
#[cfg_attr(not(windows), allow(dead_code))]
const LISTEN_MS: u64 = 15_000;

/// When the real mouse last moved, and when a headset last asked (0: never).
static MOVED: AtomicU64 = AtomicU64::new(0);
static ASKED: AtomicU64 = AtomicU64::new(0);

/// What the headset last heard, from a request path such as
/// `/meteor/mouse?seen=1`; `None` for any other path.
pub fn seen_in(path: &str) -> Option<bool> {
    match path.strip_prefix("/meteor/mouse?seen=")? {
        "0" => Some(false),
        "1" => Some(true),
        _ => None,
    }
}

/// Adds up small movements, so that only a real one counts.
#[derive(Default)]
struct Travel {
    since: u64,
    steps: u32,
}

impl Travel {
    fn counts(&mut self, now: u64, steps: u32, button: bool) -> bool {
        if now.saturating_sub(self.since) > SHAKE_MS {
            self.since = now;
            self.steps = 0;
        }
        self.steps = self.steps.saturating_add(steps);
        button || self.steps >= FAR_ENOUGH
    }
}

fn moving_at(moved: u64, now: u64) -> bool {
    moved != 0 && now.saturating_sub(moved) < QUIET_AFTER_MS
}

/// Whether the PC's own mouse moves now.
pub fn now() -> bool {
    moving_at(MOVED.load(Ordering::Relaxed), crate::proxy::now_ms())
}

/// Whether it moves, once that is no longer `seen`, or after `hold`.
pub async fn after_change(seen: bool, hold: Duration, look: impl Fn() -> bool) -> bool {
    let give_up = tokio::time::Instant::now() + hold;
    loop {
        let moving = look();
        if moving != seen || tokio::time::Instant::now() >= give_up {
            return moving;
        }
        ASKED.store(crate::proxy::now_ms(), Ordering::Relaxed);
        tokio::time::sleep(LOOK_EVERY).await;
    }
}

/// Listens to Windows for as long as a headset asks.
pub fn listen() {
    ASKED.store(crate::proxy::now_ms(), Ordering::Relaxed);
    #[cfg(windows)]
    windows::start();
}

#[cfg(windows)]
mod windows {
    use super::{ASKED, LISTEN_MS, MOVED, Travel};
    use std::sync::atomic::{AtomicBool, Ordering};
    use windows_sys::Win32::UI::WindowsAndMessaging::{
        CreateWindowExW, DestroyWindow, DispatchMessageW, GetMessageW, HWND_MESSAGE, MSG, SetTimer, WM_INPUT, WM_TIMER,
    };

    // Declared here so that Cargo.toml needs no further windows-sys feature.
    #[repr(C)]
    struct Device {
        page: u16,
        usage: u16,
        flags: u32,
        window: isize,
    }
    /// RAWINPUT for a mouse: the header, then the movement.
    #[repr(C)]
    #[derive(Default)]
    pub(super) struct Raw {
        kind: u32,
        size: u32,
        pub(super) device: isize,
        wparam: usize,
        flags: u16,
        buttons: u32,
        raw_buttons: u32,
        x: i32,
        y: i32,
        extra: u32,
    }
    #[link(name = "user32")]
    unsafe extern "system" {
        fn RegisterRawInputDevices(devices: *const Device, count: u32, size: u32) -> i32;
        fn GetRawInputData(input: isize, command: u32, data: *mut Raw, size: *mut u32, header: u32) -> u32;
    }
    const RID_INPUT: u32 = 0x1000_0003;
    const RIDEV_REMOVE: u32 = 0x1;
    const RIDEV_INPUTSINK: u32 = 0x100;
    const HEADER: u32 = 24;
    const MOUSE_MOVE_ABSOLUTE: u16 = 0x1;

    static LISTENING: AtomicBool = AtomicBool::new(false);

    pub(super) fn start() {
        if LISTENING.swap(true, Ordering::AcqRel) {
            return;
        }
        let started = std::thread::Builder::new().name("pc-mouse".into()).spawn(|| {
            run(|raw, travel, last| {
                if let Some(now) = real_move(raw, travel, last) {
                    MOVED.store(now, Ordering::Relaxed);
                }
            });
            LISTENING.store(false, Ordering::Release);
        });
        if started.is_err() {
            LISTENING.store(false, Ordering::Release);
        }
    }

    /// The time, when this is a movement or a button of a real mouse.
    fn real_move(raw: &Raw, travel: &mut Travel, last: &mut Option<(i32, i32)>) -> Option<u64> {
        if raw.device == 0 {
            return None;
        }
        let steps = if raw.flags & MOUSE_MOVE_ABSOLUTE != 0 {
            // Places on a screen of 65536 by 65536 (some touchpads and tablets).
            let (x, y) = last.replace((raw.x, raw.y)).unwrap_or((raw.x, raw.y));
            (raw.x.abs_diff(x).saturating_add(raw.y.abs_diff(y))) / 32
        } else {
            raw.x.unsigned_abs().saturating_add(raw.y.unsigned_abs())
        };
        let now = crate::proxy::now_ms();
        travel.counts(now, steps, raw.buttons & 0xffff != 0).then_some(now)
    }

    /// Hands every mouse input to `each` until no headset has asked for a while.
    pub(super) fn run(mut each: impl FnMut(&Raw, &mut Travel, &mut Option<(i32, i32)>)) {
        let class: Vec<u16> = "STATIC\0".encode_utf16().collect();
        let size = std::mem::size_of::<Device>() as u32;
        let none = std::ptr::null_mut();
        // SAFETY: a window for messages only, made, used and closed on this
        // thread; the structs have the sizes Windows is told.
        unsafe {
            let window = CreateWindowExW(0, class.as_ptr(), std::ptr::null(), 0, 0, 0, 0, 0, HWND_MESSAGE, none, none, std::ptr::null());
            let mouse = Device { page: 1, usage: 2, flags: RIDEV_INPUTSINK, window: window as isize };
            if window.is_null() || RegisterRawInputDevices(&mouse, 1, size) == 0 {
                log::warn!("[CURSOR] can't listen for the PC's own mouse; Hide PC Cursor stays as it is while it moves");
                if !window.is_null() {
                    DestroyWindow(window);
                }
                // Not tried again at every question.
                std::thread::sleep(std::time::Duration::from_secs(60));
                return;
            }
            log::debug!("[CURSOR] listening for the PC's own mouse");
            SetTimer(window, 1, 1000, None);
            let (mut travel, mut last) = (Travel::default(), None);
            let mut message: MSG = std::mem::zeroed();
            while GetMessageW(&mut message, none, 0, 0) > 0 {
                if message.message == WM_INPUT {
                    let mut raw = Raw::default();
                    let mut length = std::mem::size_of::<Raw>() as u32;
                    let got = GetRawInputData(message.lParam, RID_INPUT, &mut raw, &mut length, HEADER);
                    if got != u32::MAX && got >= HEADER && raw.kind == 0 {
                        each(&raw, &mut travel, &mut last);
                    }
                } else if message.message == WM_TIMER
                    && crate::proxy::now_ms().saturating_sub(ASKED.load(Ordering::Relaxed)) > LISTEN_MS
                {
                    break;
                }
                DispatchMessageW(&message);
            }
            let stop = Device { page: 1, usage: 2, flags: RIDEV_REMOVE, window: 0 };
            RegisterRawInputDevices(&stop, 1, size);
            DestroyWindow(window);
            log::debug!("[CURSOR] no longer listening for the PC's own mouse");
        }
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        fn raw(device: isize, flags: u16, x: i32, y: i32, buttons: u32) -> Raw {
            Raw { device, flags, x, y, buttons, ..Raw::default() }
        }

        #[test]
        fn only_a_movement_with_a_device_counts() {
            assert_eq!(std::mem::size_of::<Raw>(), 48);
            let (mut travel, mut last) = (Travel::default(), None);
            assert!(real_move(&raw(0, 0, 500, 0, 0), &mut travel, &mut last).is_none(), "the headset's");
            assert!(real_move(&raw(0, 0, 0, 0, 1), &mut travel, &mut last).is_none(), "its click");
            assert!(real_move(&raw(7, 0, 1, 0, 0), &mut travel, &mut last).is_none(), "a shake");
            assert!(real_move(&raw(7, 0, -9, 4, 0), &mut travel, &mut last).is_some());
            let (mut travel, mut last) = (Travel::default(), None);
            assert!(real_move(&raw(7, 0, 0, 0, 1), &mut travel, &mut last).is_some(), "a click");
            let (mut travel, mut last) = (Travel::default(), None);
            assert!(real_move(&raw(7, 1, 30000, 30000, 0), &mut travel, &mut last).is_none(), "where it already was");
            assert!(real_move(&raw(7, 1, 33000, 30000, 0), &mut travel, &mut last).is_some());
        }

        /// The real thing: a movement made with SendInput, as the streaming
        /// host makes the headset's, arrives without a device. Moves the
        /// cursor one pixel and back.
        #[test]
        fn a_program_s_movement_arrives_without_a_device() {
            #[link(name = "user32")]
            unsafe extern "system" {
                fn SendInput(count: u32, inputs: *const Aligned, size: i32) -> u32;
            }
            // INPUT is a u32, then a union aligned to 8.
            #[repr(C)]
            struct Aligned {
                kind: u64,
                dx: i32,
                dy: i32,
                data: u32,
                flags: u32,
                time: u32,
                extra: usize,
            }
            let step = |dx: i32| Aligned { kind: 0, dx, dy: 0, data: 0, flags: 1, time: 0, extra: 0 };
            ASKED.store(crate::proxy::now_ms().saturating_sub(LISTEN_MS - 2500), Ordering::Relaxed);
            let sender = std::thread::spawn(move || {
                std::thread::sleep(std::time::Duration::from_millis(700));
                let inputs = [step(1), step(-1)];
                // SAFETY: two mouse inputs, with the size of one.
                unsafe { SendInput(2, inputs.as_ptr(), std::mem::size_of::<Aligned>() as i32) }
            });
            let (mut without, mut with) = (0, 0);
            run(|raw, _, _| if raw.device == 0 { without += 1 } else { with += 1 });
            let sent = sender.join().unwrap();
            println!("sent {sent}, without a device {without}, with one {with}");
            // A PC with nobody signed in has no input to send.
            assert!(sent == 0 || without >= 2);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_question_is_read_from_its_own_path_only() {
        assert_eq!(seen_in("/meteor/mouse?seen=0"), Some(false));
        assert_eq!(seen_in("/meteor/mouse?seen=1"), Some(true));
        assert_eq!(seen_in("/meteor/mouse?seen="), None);
        assert_eq!(seen_in("/meteor/mouse"), None);
        assert_eq!(seen_in("/meteor/cursor?seen=1"), None);
    }

    #[test]
    fn a_shake_is_no_movement_and_a_movement_ends_after_a_while() {
        let mut travel = Travel::default();
        for i in 0..50 {
            assert!(!travel.counts(10_000 + i * 200, 1, false), "one step every 200 ms");
        }
        assert!(travel.counts(30_000, 6, false));
        assert!(travel.counts(40_000, 0, true), "a click");
        assert!(!moving_at(0, 100));
        assert!(moving_at(10_000, 10_000 + QUIET_AFTER_MS - 1));
        assert!(!moving_at(10_000, 10_000 + QUIET_AFTER_MS));
    }

    #[tokio::test]
    async fn a_change_is_answered_at_once_and_no_change_after_the_hold() {
        let started = tokio::time::Instant::now();
        assert!(after_change(false, HOLD, || true).await);
        assert!(started.elapsed() < LOOK_EVERY);
        assert!(!after_change(false, Duration::from_millis(60), || false).await);
        assert!(started.elapsed() >= Duration::from_millis(60));
    }
}
