//! Steam Frame port: "Start with my computer" for a Meteor that Setup set up
//! to run as administrator. Such a Meteor is started at sign-in by a
//! scheduled task, not by the Run key (desktop_windows.rs), and the Start
//! menu and desktop shortcuts run the same task. So switching it off turns
//! off only the task's triggers: the task itself stays, and the shortcuts
//! keep working. Setup reads the same thing before it writes the task again
//! (Meteor.iss, ReadStartChoice), so an update keeps the choice.
//!
//! Windows keeps each task as an XML file only administrators can read. It is
//! read from there and written back with Windows' own schtasks.exe.

use std::io;
use std::path::{Path, PathBuf};

/// The task's name, as Setup registers it (Meteor.iss, AdminTask).
pub const TASK: &str = "Nightfall Frame Meteor (administrator)";

/// Where `tag`'s contents are in `xml`; None if it isn't there (or is empty: `<tag />`).
fn inside(xml: &str, tag: &str) -> Option<(usize, usize)> {
    let open = format!("<{tag}>");
    let start = xml.find(&open)? + open.len();
    let end = start + xml[start..].find(&format!("</{tag}>"))?;
    Some((start, end))
}

/// The end of each trigger's contents, and its start, in the order they come:
/// `<LogonTrigger> ... </LogonTrigger>`, whatever the kind.
fn triggers(xml: &str) -> Vec<(usize, usize)> {
    let Some((mut at, end)) = inside(xml, "Triggers") else { return Vec::new() };
    let mut found = Vec::new();
    while let Some(open) = xml[at..end].find('<').map(|i| at + i) {
        let Some(close) = xml[open..end].find('>').map(|i| open + i) else { break };
        if xml[open..close].ends_with('/') {
            at = close + 1;
            continue;
        }
        let name: String = xml[open + 1..close].chars().take_while(|c| !c.is_whitespace()).collect();
        let Some(stop) = xml[close..end].find(&format!("</{name}>")).map(|i| close + i) else { break };
        found.push((close + 1, stop));
        at = stop + name.len() + 3;
    }
    found
}

const OFF: &str = "<Enabled>false</Enabled>";
const ON: &str = "<Enabled>true</Enabled>";

/// Whether the task starts by itself: the task is on, and so is a trigger.
pub fn starts(xml: &str) -> bool {
    let task_on = inside(xml, "Settings").is_none_or(|(a, b)| !xml[a..b].contains(OFF));
    task_on && triggers(xml).iter().any(|&(a, b)| !xml[a..b].contains(OFF))
}

/// The task with its triggers switched on or off. Switched on, a task that
/// was itself disabled is enabled too, and one whose trigger was deleted gets
/// a sign-in trigger for the account it runs as.
pub fn switched(xml: &str, on: bool) -> Option<String> {
    let mut out = xml.to_string();
    for (a, b) in triggers(xml).into_iter().rev() {
        let body = &xml[a..b];
        let new = if on {
            body.replace(OFF, ON)
        } else if body.contains(ON) {
            body.replace(ON, OFF)
        } else if body.contains(OFF) {
            continue;
        } else {
            // Left out means on. It has its place in Windows' order: after these.
            let place = ["</Repetition>", "</StartBoundary>", "</EndBoundary>", "</ExecutionTimeLimit>"]
                .iter()
                .filter_map(|tag| body.find(tag).map(|i| i + tag.len()))
                .max()
                .unwrap_or(0);
            format!("{}{OFF}{}", &body[..place], &body[place..])
        };
        out.replace_range(a..b, &new);
    }
    if on {
        if let Some((a, b)) = inside(&out, "Settings") {
            let settings = out[a..b].replace(OFF, ON);
            out.replace_range(a..b, &settings);
        }
        if triggers(&out).is_empty() {
            let user = inside(&out, "Principals").and_then(|(a, b)| inside(&out[a..b], "UserId").map(|(c, d)| out[a + c..a + d].to_string()))?;
            let one = format!("<Triggers><LogonTrigger>{ON}<UserId>{user}</UserId></LogonTrigger></Triggers>");
            if let Some((a, b)) = inside(&out, "Triggers") {
                out.replace_range(a - "<Triggers>".len()..b + "</Triggers>".len(), &one);
            } else {
                out = out.replacen("<Triggers />", &one, 1);
            }
        }
    }
    (starts(&out) == on).then_some(out)
}

fn text_of(bytes: &[u8]) -> io::Result<String> {
    if let Some(rest) = bytes.strip_prefix(&[0xff, 0xfe]) {
        let units: Vec<u16> = rest.chunks_exact(2).map(|p| u16::from_le_bytes([p[0], p[1]])).collect();
        return String::from_utf16(&units).map_err(io::Error::other);
    }
    String::from_utf8(bytes.to_vec()).map_err(io::Error::other)
}

fn bytes_of(text: &str) -> Vec<u8> {
    [0xff, 0xfe].into_iter().chain(text.encode_utf16().flat_map(u16::to_le_bytes)).collect()
}

/// Windows' own folder, asked of Windows.
fn system32() -> io::Result<PathBuf> {
    use std::os::windows::ffi::OsStringExt;
    #[link(name = "kernel32")]
    unsafe extern "system" {
        fn GetSystemDirectoryW(buffer: *mut u16, size: u32) -> u32;
    }
    let mut buffer = [0u16; 512];
    // SAFETY: the buffer is as long as its size says.
    let length = unsafe { GetSystemDirectoryW(buffer.as_mut_ptr(), buffer.len() as u32) } as usize;
    if length == 0 || length >= buffer.len() {
        return Err(io::Error::last_os_error());
    }
    Ok(PathBuf::from(std::ffi::OsString::from_wide(&buffer[..length])))
}

fn read(task: &str) -> io::Result<String> {
    text_of(&std::fs::read(system32()?.join("Tasks").join(task))?)
}

fn write(task: &str, xml: &str, folder: &Path) -> io::Result<()> {
    use std::os::windows::process::CommandExt;
    let file = folder.join("start-with-windows.xml");
    std::fs::write(&file, bytes_of(xml))?;
    let done = std::process::Command::new(system32()?.join("schtasks.exe"))
        .args(["/create", "/f", "/tn", task, "/xml"])
        .arg(&file)
        .stdin(std::process::Stdio::null())
        .creation_flags(windows_sys::Win32::System::Threading::CREATE_NO_WINDOW)
        .output();
    let _ = std::fs::remove_file(&file);
    let done = done?;
    if done.status.success() {
        return Ok(());
    }
    Err(io::Error::other(format!("schtasks: {}", String::from_utf8_lossy(&done.stderr).trim())))
}

fn switch(task: &str, on: bool, folder: &Path) -> io::Result<()> {
    let new = switched(&read(task)?, on).ok_or_else(|| io::Error::other("the task isn't as Setup made it"))?;
    write(task, &new, folder)?;
    if starts(&read(task)?) == on { Ok(()) } else { Err(io::Error::other("Windows kept the task as it was")) }
}

/// Whether Meteor starts at sign-in; None where that can't be read (no
/// administrator rights, or no such task).
pub fn enabled() -> Option<bool> {
    read(TASK).ok().map(|xml| starts(&xml))
}

/// Only for the protected copy (config::protected_root).
pub fn set(on: bool) -> Result<(), String> {
    let folder = crate::config::protected_root().ok_or("this isn't the administrator copy")?;
    switch(TASK, on, &folder).map_err(|err| err.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    // As Windows writes the task Setup makes.
    const MADE: &str = "<?xml version=\"1.0\" encoding=\"UTF-16\"?>\r\n<Task version=\"1.3\" xmlns=\"http://schemas.microsoft.com/windows/2004/02/mit/task\">\r\n  <RegistrationInfo>\r\n    <URI>\\Nightfall Frame Meteor (administrator)</URI>\r\n  </RegistrationInfo>\r\n  <Principals>\r\n    <Principal id=\"Author\">\r\n      <UserId>S-1-5-21-1-2-3-1001</UserId>\r\n      <LogonType>InteractiveToken</LogonType>\r\n      <RunLevel>HighestAvailable</RunLevel>\r\n    </Principal>\r\n  </Principals>\r\n  <Settings>\r\n    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>\r\n    <Enabled>true</Enabled>\r\n  </Settings>\r\n  <Triggers>\r\n    <LogonTrigger>\r\n      <UserId>PC\\José</UserId>\r\n    </LogonTrigger>\r\n  </Triggers>\r\n  <Actions Context=\"Author\">\r\n    <Exec>\r\n      <Command>C:\\Program Files\\Nightfall Frame Meteor\\administrator\\nightfall-meteor.exe</Command>\r\n    </Exec>\r\n  </Actions>\r\n</Task>";

    #[test]
    fn off_and_on_again_changes_only_the_trigger() {
        assert!(starts(MADE));
        let off = switched(MADE, false).unwrap();
        assert!(!starts(&off));
        assert_eq!(off, MADE.replace("<LogonTrigger>", "<LogonTrigger><Enabled>false</Enabled>"));
        assert!(off.contains("<Settings>\r\n    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>\r\n    <Enabled>true</Enabled>"), "the shortcuts still work");
        assert_eq!(switched(&off, false).unwrap(), off);
        let on = switched(&off, true).unwrap();
        assert!(starts(&on));
        assert_eq!(on.replace(ON, ""), MADE.replace(ON, ""));
    }

    #[test]
    fn a_trigger_with_a_start_date_keeps_windows_order() {
        let xml = MADE.replace("<LogonTrigger>", "<LogonTrigger><StartBoundary>2026-12-25T00:00:00</StartBoundary>");
        assert!(switched(&xml, false).unwrap().contains("</StartBoundary><Enabled>false</Enabled>"));
    }

    #[test]
    fn what_was_changed_by_hand_is_understood() {
        // The trigger switched off in Task Scheduler.
        assert!(!starts(&MADE.replace("<LogonTrigger>", "<LogonTrigger>\r\n      <Enabled>false</Enabled>")));
        // The whole task disabled: off, and on again brings it back.
        let disabled = MADE.replace(ON, OFF);
        assert!(!starts(&disabled));
        assert!(starts(&switched(&disabled, true).unwrap()));
        // The trigger deleted: off, and on again makes one for the same account.
        let (a, b) = inside(MADE, "Triggers").unwrap();
        for none in ["<Triggers />".to_string(), "<Triggers>\r\n  </Triggers>".to_string()] {
            let xml = MADE.replace(&format!("<Triggers>{}</Triggers>", &MADE[a..b]), &none);
            assert!(!starts(&xml));
            assert_eq!(switched(&xml, false).unwrap(), xml);
            let on = switched(&xml, true).unwrap();
            assert!(on.contains("<LogonTrigger><Enabled>true</Enabled><UserId>S-1-5-21-1-2-3-1001</UserId></LogonTrigger>"));
        }
    }

    #[test]
    fn names_survive_the_file() {
        assert_eq!(text_of(&bytes_of(MADE)).unwrap(), MADE);
        assert!(system32().unwrap().join("schtasks.exe").is_file());
    }

    /// Against a real task: METEOR_TEST_TASK names one made for this test.
    #[test]
    #[ignore = "needs a scheduled task made for it"]
    fn a_real_task_switches() {
        let task = std::env::var("METEOR_TEST_TASK").unwrap();
        assert_ne!(task, TASK);
        let folder = std::env::temp_dir();
        for on in [false, true, false] {
            switch(&task, on, &folder).unwrap();
            println!("{task}: starts = {}", starts(&read(&task).unwrap()));
        }
    }
}
