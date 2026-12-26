//! The shape of the PC's cursor, for a streaming headset that draws its own
//! (Steam Frame port).
//!
//! The stream carries the PC's picture, and the headset draws its own
//! pointer over it, but nothing in the stream says which cursor Windows is
//! showing: the resize arrows at a window's edge, the text cursor over a
//! text box, the hand over a link. Meteor runs in the user's own session,
//! so it can ask Windows (`GetCursorInfo`) and compare the answer with
//! Windows' standard cursors (`LoadCursorW`; with a cursor scheme picked in
//! Windows, those are the scheme's).
//!
//! Asked for over discovery's HTTP port, `/meteor/cursor?seen=<name>`, and
//! only by an address that has a stream running through Meteor. The answer
//! is held back until the cursor is no longer `seen`, or for up to
//! `HOLD`, so the headset hears of a change at once with one request
//! open at a time. The answer is `{"cursor": <name>}`, with one of `NAMES`;
//! "hidden" means none is shown, and "other" is a cursor none of these fit.
//!
//! Windows has no open or closed hand, zoom or copy cursor: browsers bring
//! their own, as resources in one of their files. Windows says which file and
//! number a cursor came from, also for another program's, and the resource is
//! read from there and known by its hash. The number alone won't do: it changes
//! from version to version. Chrome, Edge, Firefox, Discord and other programs
//! made with Chromium or Electron share most of the same pictures.

use std::time::Duration;

/// The names a headset may be told.
pub const NAMES: [&str; 28] = [
    "arrow",
    "text",
    "wait",
    "cross",
    "resize-nwse",
    "resize-nesw",
    "resize-we",
    "resize-ns",
    "move",
    "no",
    "link",
    "busy",
    "hidden",
    "grab",
    "grabbing",
    "zoom-in",
    "zoom-out",
    "copy",
    "alias",
    "help",
    "col-resize",
    "row-resize",
    "vertical-text",
    "cell",
    "scroll",
    "up",
    "pen",
    "other",
];

/// How long a request is held when nothing changes (under discovery's five
/// seconds for a whole request).
pub const HOLD: Duration = Duration::from_millis(4000);

/// How often the cursor is looked at while a request is held.
pub const LOOK_EVERY: Duration = Duration::from_millis(25);

/// Whether this build can tell (the discovery answer says so with
/// "cursor-shape", and a headset only asks a Meteor that does).
pub const SUPPORTED: bool = cfg!(windows);

/// The shape the headset last heard of, from a request path such as
/// `/meteor/cursor?seen=arrow`; `None` for any other path.
pub fn seen_in(path: &str) -> Option<&str> {
    path.strip_prefix("/meteor/cursor?seen=")
}

/// The name for one of Windows' standard cursors, by its IDC_ number;
/// `None` for any other.
pub fn name_of(idc: u16) -> Option<&'static str> {
    Some(match idc {
        32512 => "arrow",       // IDC_ARROW
        32513 => "text",        // IDC_IBEAM
        32514 => "wait",        // IDC_WAIT
        32515 => "cross",       // IDC_CROSS
        32642 => "resize-nwse", // IDC_SIZENWSE
        32643 => "resize-nesw", // IDC_SIZENESW
        32644 => "resize-we",   // IDC_SIZEWE
        32645 => "resize-ns",   // IDC_SIZENS
        32646 => "move",        // IDC_SIZEALL
        32648 => "no",          // IDC_NO
        32649 => "link",        // IDC_HAND
        32650 => "busy",        // IDC_APPSTARTING
        32516 => "up",          // IDC_UPARROW
        32651 => "help",        // IDC_HELP
        32631 => "pen",         // the pen of handwriting (no IDC_ name)
        32671 => "link",        // IDC_PIN, a hand with a map pin
        32672 => "link",        // IDC_PERSON, a hand with a person
        32652..=32662 => "scroll", // middle-click scrolling, one for each direction
        _ => return None,
    })
}

/// The standard cursors looked for, by IDC_ number.
#[cfg_attr(not(windows), allow(dead_code))]
const LOOKED_FOR: [u16; 28] = [
    32512, 32513, 32514, 32515, 32642, 32643, 32644, 32645, 32646, 32648, 32649, 32650, 32516, 32651, 32631, 32671,
    32672, 32652, 32653, 32654, 32655, 32656, 32657, 32658, 32659, 32660, 32661, 32662,
];

/// The name for a cursor resource, by the first eight bytes of the SHA-256 of
/// its first picture (hot spot and image, as the file holds them). Read from
/// Chrome and Edge 159, Discord, Steam's browser, Firefox 162 and Windows 11.
pub fn name_of_picture(hash: u64) -> Option<&'static str> {
    Some(match hash {
        0xa4319fd1d9a81d7a | 0x11f0207deb1f0fe8 | 0x5886ec9758550669 => "grab", // Chromium, Firefox, comctl32
        0x860a680c92db087b | 0x354aaffde7079a4f => "grabbing",                  // Chromium, Firefox
        0x2a53b434f3ab8d37 => "zoom-in",
        0x5b4c85e7d881d8c7 => "zoom-out",
        0x2d2aea139c8f4167 => "copy",
        0x8c5a126b0e59e292 => "alias",
        0x06db3222f267c74b => "cell",
        0x3eba69eaec7cef56 => "vertical-text",
        0x91baaad720c63aaf | 0x4d0e4f14e72ef9bc | 0xb2406b3c1b6db57c => "col-resize", // browsers, comctl32's two
        0x236462dd2d629d67 | 0xb2094eecd02a455d => "row-resize",
        0xbffbf16da66c72bc => "cross",             // Edge's fine cross
        0xc01b10d2e3109905 => "link",              // comctl32's hand
        // Middle-click scrolling: Chromium's eleven, then comctl32's.
        0x3bd84b82f6e6a2cb | 0xd87015c12fb89d2c | 0xc7988ba08e9df9a1 | 0x744c1f78a1a9d3ec | 0xcbb310244272c36e
        | 0x302d274cf49db7eb | 0xbc19a3937fe7fb79 | 0x9534fac9229e10c5 | 0xfaf155f58e17b8e1 | 0xf4bcc6750981e15e
        | 0x787dc2d9d3f4034a | 0x2bf742d2beb4c56d | 0x601635482a9b1864 | 0x2b5b1c074c6d1ff8 | 0x652988945185cf5d
        | 0x0b0e16c38a3d5a85 | 0x368f9cb089d206a8 | 0x6440c3a38dcfb81d | 0x9882a8462ce9de3c | 0x322e92d75b3fec9e
        | 0x8db6df648274a0fc | 0xf9c81ce9b4176b30 => "scroll",
        _ => return None,
    })
}

/// The name for a cursor from Windows' own drag and drop (ole32.dll), by its
/// number there: "not here", then move, copy and link in a new and an old look.
pub fn name_of_drag(file: &str, number: u16) -> Option<&'static str> {
    let name = file.rsplit(['\\', '/']).next().unwrap_or(file);
    if !name.eq_ignore_ascii_case("ole32.dll") {
        return None;
    }
    Some(match number {
        1 => "no",
        2 | 5 => "grabbing",
        3 | 6 => "copy",
        4 | 7 => "alias",
        _ => return None,
    })
}

/// The start of the SHA-256 of a cursor's picture, for name_of_picture().
pub fn picture_hash(picture: &[u8]) -> u64 {
    use sha2::{Digest, Sha256};
    let digest = Sha256::digest(picture);
    digest.iter().take(8).fold(0, |hash, byte| hash << 8 | u64::from(*byte))
}

/// The number of the first picture in a cursor resource's list of them.
pub fn first_picture(group: &[u8]) -> Option<u16> {
    // Three words (0, 2 for a cursor, how many), then 14 bytes for each, the
    // last two its number.
    let kind = u16::from_le_bytes([*group.get(2)?, *group.get(3)?]);
    (kind == 2).then_some(u16::from_le_bytes([*group.get(18)?, *group.get(19)?]))
}

/// The name for a cursor that isn't one of Windows' standard ones. Worked out
/// once for each cursor; it is asked for every `LOOK_EVERY`.
#[cfg(windows)]
fn name_of_own(cursor: isize) -> &'static str {
    use std::collections::HashMap;
    use std::sync::Mutex;
    static LAST: Mutex<Option<(isize, &'static str)>> = Mutex::new(None);
    static KNOWN: Mutex<Option<HashMap<(String, u16), &'static str>>> = Mutex::new(None);
    if let Ok(last) = LAST.lock()
        && let Some((seen, name)) = *last
        && seen == cursor
    {
        return name;
    }
    let name = match where_from(cursor) {
        Some((file, number)) => match KNOWN.lock() {
            Ok(mut known) => *known.get_or_insert_default().entry((file.clone(), number)).or_insert_with(|| {
                let name = name_of_drag(&file, number)
                    .or_else(|| read_picture(&file, number).and_then(|picture| name_of_picture(picture_hash(&picture))))
                    .unwrap_or("other");
                log::debug!("[CURSOR] cursor {number} of {}: {name}", file.rsplit('\\').next().unwrap_or(""));
                name
            }),
            Err(_) => "other",
        },
        None => "other",
    };
    // A program's own copy of a standard cursor, the arrow among them, has no
    // file and number, but the same picture.
    let name = if name == "other" { name_of_copy(cursor).unwrap_or(name) } else { name };
    if let Ok(mut last) = LAST.lock() {
        *last = Some((cursor, name));
    }
    name
}

/// The name of the standard cursor with exactly this cursor's picture.
#[cfg(windows)]
fn name_of_copy(cursor: isize) -> Option<&'static str> {
    use windows_sys::Win32::UI::WindowsAndMessaging::LoadCursorW;
    let pixels = pixels_of(cursor)?;
    LOOKED_FOR.into_iter().find_map(|idc| {
        // SAFETY: a standard cursor by number, Windows' shared one.
        let standard = unsafe { LoadCursorW(std::ptr::null_mut(), idc as usize as *const u16) };
        (pixels_of(standard as isize)? == pixels).then(|| name_of(idc)).flatten()
    })
}

/// A cursor's point and the pixels of its mask and its colour picture, each
/// with its size.
#[cfg(windows)]
fn pixels_of(cursor: isize) -> Option<Vec<u8>> {
    use windows_sys::Win32::Graphics::Gdi::{BITMAP, DeleteObject, GetBitmapBits, GetObjectW};
    use windows_sys::Win32::UI::WindowsAndMessaging::{GetIconInfo, ICONINFO};
    // SAFETY: a struct of plain numbers.
    let mut info: ICONINFO = unsafe { std::mem::zeroed() };
    // SAFETY: fails for a cursor that is gone by now.
    if unsafe { GetIconInfo(cursor as _, &mut info) } == 0 {
        return None;
    }
    let mut all = Vec::new();
    all.extend(info.xHotspot.to_le_bytes());
    all.extend(info.yHotspot.to_le_bytes());
    let mut read = false;
    for bitmap in [info.hbmMask, info.hbmColor] {
        if bitmap.is_null() {
            continue;
        }
        // SAFETY: the bitmap is a copy that is ours, let go again below; its
        // pixels go into a buffer of the size Windows is told.
        unsafe {
            let mut about: BITMAP = std::mem::zeroed();
            let size = std::mem::size_of::<BITMAP>() as i32;
            if GetObjectW(bitmap as _, size, (&raw mut about).cast()) == size {
                let bytes = about.bmWidthBytes.max(0) as usize * about.bmHeight.max(0) as usize;
                let mut pixels = vec![0u8; bytes];
                if bytes > 0 && GetBitmapBits(bitmap, bytes as i32, pixels.as_mut_ptr().cast()) == bytes as i32 {
                    all.extend(about.bmWidth.to_le_bytes());
                    all.extend(about.bmHeight.to_le_bytes());
                    all.extend(pixels);
                    read = true;
                }
            }
            DeleteObject(bitmap as _);
        }
    }
    read.then_some(all)
}

/// The file and resource number a cursor came from, if it came from one.
#[cfg(windows)]
fn where_from(cursor: isize) -> Option<(String, u16)> {
    use windows_sys::Win32::Graphics::Gdi::DeleteObject;
    use windows_sys::Win32::Storage::FileSystem::GetDriveTypeW;
    use windows_sys::Win32::UI::WindowsAndMessaging::{GetIconInfoExW, ICONINFOEXW};
    // SAFETY: a struct of plain numbers and arrays, whose size is set.
    let mut info: ICONINFOEXW = unsafe { std::mem::zeroed() };
    info.cbSize = std::mem::size_of::<ICONINFOEXW>() as u32;
    // SAFETY: fails for a cursor that is gone by now; the two bitmaps it
    // hands out are copies, and are let go again.
    unsafe {
        if GetIconInfoExW(cursor as _, &mut info) == 0 {
            return None;
        }
        if !info.hbmMask.is_null() {
            DeleteObject(info.hbmMask as _);
        }
        if !info.hbmColor.is_null() {
            DeleteObject(info.hbmColor as _);
        }
    }
    let end = info.szModName.iter().position(|c| *c == 0)?;
    let file = String::from_utf16(&info.szModName[..end]).ok()?;
    // Only a file on one of this PC's own drives: one on the network could
    // take long to open.
    const DRIVE_FIXED: u32 = 3;
    let on_a_drive = file.as_bytes().get(1..3) == Some(b":\\") && {
        let drive: Vec<u16> = file.encode_utf16().take(3).chain([0]).collect();
        // SAFETY: a path that ends in 0.
        unsafe { GetDriveTypeW(drive.as_ptr()) == DRIVE_FIXED }
    };
    (on_a_drive && info.wResID != 0).then_some((file, info.wResID))
}

/// A cursor's first picture from the file it came from, which is opened to
/// be read, not run.
#[cfg(windows)]
fn read_picture(file: &str, number: u16) -> Option<Vec<u8>> {
    use windows_sys::Win32::Foundation::FreeLibrary;
    use windows_sys::Win32::System::LibraryLoader::{
        FindResourceW, LOAD_LIBRARY_AS_DATAFILE, LOAD_LIBRARY_AS_IMAGE_RESOURCE, LoadLibraryExW, LoadResource,
        LockResource, SizeofResource,
    };
    const RT_CURSOR: usize = 1;
    const RT_GROUP_CURSOR: usize = 12;
    let path: Vec<u16> = file.encode_utf16().chain([0]).collect();
    // SAFETY: a path that ends in 0; the resources are copied before the file
    // is closed, with the size Windows gives.
    unsafe {
        let module = LoadLibraryExW(
            path.as_ptr(),
            std::ptr::null_mut(),
            LOAD_LIBRARY_AS_DATAFILE | LOAD_LIBRARY_AS_IMAGE_RESOURCE,
        );
        if module.is_null() {
            return None;
        }
        let read = |kind: usize, number: u16| -> Option<Vec<u8>> {
            let found = FindResourceW(module, number as usize as *const u16, kind as *const u16);
            if found.is_null() {
                return None;
            }
            let loaded = LoadResource(module, found);
            if loaded.is_null() {
                return None;
            }
            let start = LockResource(loaded) as *const u8;
            let size = SizeofResource(module, found) as usize;
            (!start.is_null()).then(|| std::slice::from_raw_parts(start, size).to_vec())
        };
        let picture = read(RT_GROUP_CURSOR, number)
            .and_then(|group| first_picture(&group))
            .and_then(|first| read(RT_CURSOR, first));
        FreeLibrary(module);
        picture
    }
}

/// The cursor Windows shows now.
#[cfg(windows)]
pub fn now() -> &'static str {
    #[repr(C)]
    struct Point {
        x: i32,
        y: i32,
    }
    #[repr(C)]
    struct CursorInfo {
        size: u32,
        flags: u32,
        cursor: isize,
        at: Point,
    }
    // Declared here so that Cargo.toml needs no further windows-sys feature.
    #[link(name = "user32")]
    unsafe extern "system" {
        fn GetCursorInfo(info: *mut CursorInfo) -> i32;
        fn LoadCursorW(instance: isize, name: *const u16) -> isize;
    }
    const CURSOR_SHOWING: u32 = 0x1;
    let mut info = CursorInfo {
        size: std::mem::size_of::<CursorInfo>() as u32,
        flags: 0,
        cursor: 0,
        at: Point { x: 0, y: 0 },
    };
    // SAFETY: GetCursorInfo fills the struct it is given, whose size is set.
    if unsafe { GetCursorInfo(&mut info) } == 0 {
        return "arrow";
    }
    if info.flags & CURSOR_SHOWING == 0 {
        return "hidden";
    }
    for idc in LOOKED_FOR {
        // SAFETY: a standard cursor by number (MAKEINTRESOURCE); the handle
        // is Windows' shared one and is not freed.
        let standard = unsafe { LoadCursorW(0, idc as usize as *const u16) };
        if standard != 0 && standard == info.cursor {
            return name_of(idc).unwrap_or("arrow");
        }
    }
    if info.cursor == 0 { "arrow" } else { name_of_own(info.cursor) }
}

#[cfg(not(windows))]
pub fn now() -> &'static str {
    "arrow"
}

/// Whether Windows shows the cursor on the PC's own screens, in words for
/// Meteor's log. The headset's Hide PC Cursor only leaves the cursor out of
/// the stream's picture (the host's capture), so a cursor missing on the
/// monitor has another cause; this records which, when it changes.
#[cfg(windows)]
pub fn screen_state() -> &'static str {
    #[repr(C)]
    struct Point {
        x: i32,
        y: i32,
    }
    #[repr(C)]
    struct CursorInfo {
        size: u32,
        flags: u32,
        cursor: isize,
        at: Point,
    }
    #[link(name = "user32")]
    unsafe extern "system" {
        fn GetCursorInfo(info: *mut CursorInfo) -> i32;
        fn GetSystemMetrics(index: i32) -> i32;
    }
    const CURSOR_SHOWING: u32 = 0x1;
    const CURSOR_SUPPRESSED: u32 = 0x2;
    const SM_MOUSEPRESENT: i32 = 19;
    let mut info = CursorInfo {
        size: std::mem::size_of::<CursorInfo>() as u32,
        flags: 0,
        cursor: 0,
        at: Point { x: 0, y: 0 },
    };
    // SAFETY: GetCursorInfo fills the struct it is given, whose size is set.
    if unsafe { GetCursorInfo(&mut info) } == 0 {
        return "unknown (Windows didn't say)";
    }
    // SAFETY: a plain query.
    let mouse = unsafe { GetSystemMetrics(SM_MOUSEPRESENT) } != 0;
    screen_state_from(info.flags & CURSOR_SHOWING != 0, info.flags & CURSOR_SUPPRESSED != 0, info.cursor != 0, mouse)
}

#[cfg(not(windows))]
pub fn screen_state() -> &'static str {
    "shown"
}

/// The words for screen_state() (apart so they can be tested anywhere).
pub fn screen_state_from(showing: bool, suppressed: bool, has_image: bool, mouse_present: bool) -> &'static str {
    match (showing, suppressed, has_image, mouse_present) {
        (_, true, _, _) => "hidden by Windows after touch or pen input (a real mouse move should bring it back)",
        (_, _, _, false) => "hidden: Windows sees no mouse connected",
        (true, _, true, _) => "shown",
        (true, _, false, _) => "shown, but with no picture (a program set an empty cursor)",
        (false, _, _, _) => "hidden by a program (its show/hide count is below zero)",
    }
}

/// How often the screen's cursor state is looked at for the log.
pub const SCREEN_LOOK_EVERY: Duration = Duration::from_secs(2);

/// How long without a streamed picture before no headset counts as
/// streaming (a stream sends many pictures a second; a short gap is not the
/// end of one).
pub const IDLE_AFTER: Duration = Duration::from_secs(10);

/// Whether a screen state is one a small mouse move undoes: Windows hides
/// its cursor after touch or pen input until the mouse moves again.
pub fn mouse_move_brings_back(state: &str) -> bool {
    state.starts_with("hidden by Windows after touch or pen input")
}

/// Moves the mouse one pixel right and back, as one input: Windows then
/// shows its cursor again, where it was.
#[cfg(windows)]
fn nudge_mouse() -> bool {
    #[repr(C)]
    struct MouseInput {
        dx: i32,
        dy: i32,
        data: u32,
        flags: u32,
        time: u32,
        extra: usize,
    }
    #[repr(C)]
    struct Input {
        kind: u32,
        mouse: MouseInput,
    }
    #[link(name = "user32")]
    unsafe extern "system" {
        fn SendInput(count: u32, inputs: *const Input, size: i32) -> u32;
    }
    const INPUT_MOUSE: u32 = 0;
    const MOUSEEVENTF_MOVE: u32 = 0x0001;
    let step = |dx: i32| Input { kind: INPUT_MOUSE, mouse: MouseInput { dx, dy: 0, data: 0, flags: MOUSEEVENTF_MOVE, time: 0, extra: 0 } };
    let inputs = [step(1), step(-1)];
    // SAFETY: two mouse inputs, with the size of one passed as SendInput asks.
    unsafe { SendInput(inputs.len() as u32, inputs.as_ptr(), std::mem::size_of::<Input>() as i32) == inputs.len() as u32 }
}

#[cfg(not(windows))]
fn nudge_mouse() -> bool {
    false
}

/// Writes the screen cursor's state to Meteor's log at start and whenever it
/// changes (also between streams, when no headset is connected). Steam Frame
/// port: when Windows has hidden its cursor after touch or pen input and no
/// headset has streamed for `IDLE_AFTER` (`idle` says), the cursor is
/// brought back once (always; there is no tray choice for it).
pub async fn log_screen_state(idle: impl Fn() -> bool + Send + 'static) {
    let mut last = "";
    let mut nudged = false;
    loop {
        let state = tokio::task::spawn_blocking(screen_state).await.unwrap_or("unknown");
        if state != last {
            log::info!("[CURSOR] the PC's cursor on its own screens: {state}");
            last = state;
            nudged = false;
        }
        if !nudged && mouse_move_brings_back(state) && idle() {
            nudged = true;
            let moved = tokio::task::spawn_blocking(nudge_mouse).await.unwrap_or(false);
            log::info!("[CURSOR] no headset streaming: {}", if moved {
                "moved the mouse one pixel and back so Windows shows its cursor again"
            } else {
                "couldn't move the mouse to bring the cursor back"
            });
        }
        tokio::time::sleep(SCREEN_LOOK_EVERY).await;
    }
}

/// The cursor once it is no longer `seen`, or after `hold` if it stays
/// that, looked at with `look` every `LOOK_EVERY`.
pub async fn after_change(seen: &str, hold: Duration, look: impl Fn() -> &'static str) -> &'static str {
    let give_up = tokio::time::Instant::now() + hold;
    loop {
        let shape = look();
        if shape != seen || tokio::time::Instant::now() >= give_up {
            return shape;
        }
        tokio::time::sleep(LOOK_EVERY).await;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_seen_shape_is_read_from_the_cursor_path_only() {
        assert_eq!(seen_in("/meteor/cursor?seen=arrow"), Some("arrow"));
        assert_eq!(seen_in("/meteor/cursor?seen="), Some(""));
        assert_eq!(seen_in("/meteor/cursor"), None);
        assert_eq!(seen_in("/meteor/link"), None);
        assert_eq!(seen_in("/meteor/media?key=mute"), None);
    }

    #[test]
    fn the_screen_state_names_each_cause() {
        assert_eq!(screen_state_from(true, false, true, true), "shown");
        assert!(screen_state_from(false, true, true, true).contains("touch or pen"));
        assert!(screen_state_from(false, false, true, false).contains("no mouse"));
        assert!(screen_state_from(false, false, true, true).contains("a program"));
        assert!(screen_state_from(true, false, false, true).contains("empty cursor"));
    }

    #[test]
    fn only_the_touch_or_pen_hiding_is_undone_by_a_mouse_move() {
        assert!(mouse_move_brings_back(screen_state_from(false, true, true, true)));
        assert!(!mouse_move_brings_back(screen_state_from(true, false, true, true)));
        assert!(!mouse_move_brings_back(screen_state_from(false, false, true, false)));
        assert!(!mouse_move_brings_back(screen_state_from(false, false, true, true)));
    }

    #[test]
    fn every_standard_cursor_looked_for_has_a_name_the_headset_knows() {
        for idc in LOOKED_FOR {
            let name = name_of(idc).expect("a looked-for cursor has a name");
            assert!(NAMES.contains(&name), "{name} is not in NAMES");
        }
        assert_eq!(name_of(32644), Some("resize-we"));
        assert_eq!(name_of(32649), Some("link"));
        assert_eq!(name_of(32651), Some("help"));
        assert_eq!(name_of(32663), None); // the arrow with a disc
        assert_eq!(name_of(0), None);
    }

    #[test]
    fn a_program_s_own_cursor_is_known_by_its_picture() {
        assert_eq!(name_of_picture(0x860a680c92db087b), Some("grabbing"));
        assert_eq!(name_of_picture(0x354aaffde7079a4f), Some("grabbing"));
        assert_eq!(name_of_picture(1), None);
        assert_eq!(name_of_drag("C:\\Windows\\System32\\OLE32.dll", 2), Some("grabbing"));
        assert_eq!(name_of_drag("C:\\Windows\\System32\\ole32.dll", 9), None);
        assert_eq!(name_of_drag("C:\\Windows\\System32\\user32.dll", 2), None);
        assert_eq!(picture_hash(b"abc"), 0xba7816bf8f01cfea);
        let mut group = vec![0, 0, 2, 0, 1, 0];
        group.extend([0; 12]);
        assert_eq!(first_picture(&group), None);
        group.extend([7, 1]);
        assert_eq!(first_picture(&group), Some(263));
        group[2] = 1; // an icon
        assert_eq!(first_picture(&group), None);
    }

    /// The real thing, with a cursor of Windows' own files: its file and
    /// number, its picture and its name.
    #[cfg(windows)]
    #[test]
    fn a_cursor_from_a_file_is_read_back() {
        use windows_sys::Win32::System::LibraryLoader::LoadLibraryW;
        use windows_sys::Win32::UI::WindowsAndMessaging::LoadCursorW;
        let load = |file: &str, number: u16| {
            let path: Vec<u16> = file.encode_utf16().chain([0]).collect();
            // SAFETY: Windows' own files, and a cursor by its number.
            unsafe { LoadCursorW(LoadLibraryW(path.as_ptr()), number as usize as *const u16) as isize }
        };
        let drag = load("ole32.dll", 2);
        assert_ne!(drag, 0);
        let (file, number) = where_from(drag).expect("Windows says where it came from");
        assert!(file.to_ascii_lowercase().ends_with("ole32.dll") && number == 2, "{file} {number}");
        assert!(read_picture(&file, number).is_some_and(|picture| picture.len() > 1000));
        assert_eq!(name_of_own(drag), "grabbing");
        assert_eq!(name_of_own(load("ole32.dll", 3)), "copy");
        assert_eq!(name_of_own(drag), "grabbing");
        assert_eq!(name_of_own(1), "other");
        // A file that can't be read, isn't there or isn't a program: no name, no trouble.
        assert!(read_picture("C:\\not here\\nothing.dll", 1).is_none());
        assert!(read_picture("C:\\Windows\\win.ini", 1).is_none());
        assert!(read_picture(&file, 9999).is_none());
        // Asked every 25 ms: the same cursor is answered from memory.
        let started = std::time::Instant::now();
        for _ in 0..1000 {
            name_of_own(1);
        }
        println!("1000 lookups of one cursor: {} microseconds", started.elapsed().as_micros());
        assert!(started.elapsed() < Duration::from_millis(100));
    }

    /// "other" is for a cursor Meteor can't tell and never for the arrow, be
    /// it Windows' own or a program's copy of it.
    #[cfg(windows)]
    #[test]
    fn a_copy_of_the_arrow_is_the_arrow_and_a_drawn_cursor_is_other() {
        use windows_sys::Win32::UI::WindowsAndMessaging::{CopyIcon, CreateCursor, DestroyCursor, LoadCursorW};
        let none = std::ptr::null_mut();
        for idc in LOOKED_FOR {
            // SAFETY: standard cursors, copies of them that are let go again,
            // and a cursor of 32 x 32 pixels from two masks of that size.
            unsafe {
                let standard = LoadCursorW(none, idc as usize as *const u16);
                assert!(!standard.is_null(), "{idc}");
                let copy = CopyIcon(standard);
                assert_ne!(copy, standard);
                assert!(name_of_own(copy as isize) != "other", "a copy of {idc}");
                if idc == 32512 {
                    assert_eq!(name_of_own(copy as isize), "arrow");
                }
                DestroyCursor(copy);
            }
        }
        let (and, xor) = ([0x5au8; 128], [0x33u8; 128]);
        // SAFETY: as above.
        unsafe {
            let brush = CreateCursor(none, 16, 16, 32, 32, and.as_ptr().cast(), xor.as_ptr().cast());
            assert!(!brush.is_null());
            let started = std::time::Instant::now();
            assert_eq!(name_of_own(brush as isize), "other");
            println!("a drawn cursor, first look: {} microseconds", started.elapsed().as_micros());
            DestroyCursor(brush);
        }
    }

    /// `cargo test -- --ignored browser`, with NF_CURSOR_FILES set to
    /// browsers' files and numbers ("path|number|name;..."): what each is.
    #[cfg(windows)]
    #[test]
    #[ignore = "needs a browser's file"]
    fn a_browser_s_cursors_are_known() {
        for one in std::env::var("NF_CURSOR_FILES").expect("NF_CURSOR_FILES").split(';') {
            let parts: Vec<&str> = one.split('|').collect();
            let started = std::time::Instant::now();
            let picture = read_picture(parts[0], parts[1].parse().unwrap()).expect("the picture is in the file");
            assert_eq!(name_of_picture(picture_hash(&picture)), Some(parts[2]), "{one}");
            println!("{one} OK, read in {} microseconds", started.elapsed().as_micros());
        }
    }

    #[tokio::test]
    async fn a_change_is_answered_at_once_and_no_change_after_the_hold() {
        let started = tokio::time::Instant::now();
        assert_eq!(after_change("arrow", HOLD, || "resize-we").await, "resize-we");
        assert!(started.elapsed() < LOOK_EVERY);
        let hold = Duration::from_millis(150);
        let started = tokio::time::Instant::now();
        assert_eq!(after_change("arrow", hold, || "arrow").await, "arrow");
        assert!(started.elapsed() >= hold);
        assert!(started.elapsed() < hold + Duration::from_millis(500));
    }
}
