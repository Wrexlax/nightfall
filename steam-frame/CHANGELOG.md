# Nightfall for Steam Frame: change log

What changed in each release of this unofficial port of tB0nE's [Nightfall](https://github.com/tB0nE/nightfall), newest first. Both releases are built on Nightfall 0.9.0. [Features](FEATURES.md) has the details of each feature.

## 0.9.0-port.1

The first full release of this port, after early release 1.

### New

#### Backgrounds and picture

- **Artemis**, a background of this port's own: the floor of the real crater Schlüter on the Moon at night, lit by the Earth, with land built from orbiter height maps, a rover's crater scan and scans of Apollo rocks, under a sky drawn from the Hipparcos and Tycho-2 star catalogues and ESO's photograph of the Milky Way. "Artemis" shows it as dark as it would be; "Artemis Bright" is easier to see.
- **Background "SteamVR":** Use Nightfall inside of the Steam Frame's environments, including the still image backgrounds and moving Aurora scenes, whichever one you have set in your SteamVR settings. Also uses the Steam Frame's own controller models, including the battery indicators.
- **Backgrounds over your room:** Artemis and tB0nE's Ash, Snow and Data can show with Passthrough on, faded by PT Fade. Steam Frame backgrounds can fade using Room View (double tap Steam button).
- **3D made on the headset, your choice of chip and size** (AI 3D > Runs On and Quality), all with tB0nE's EdgePad models.
- **A curved screen as a real curved layer** where SteamVR offers one (SteamVR 2.19 or newer).
- **Screen Res** (Full or Auto), which Takeya Saito wrote for tB0nE's Nightfall: Auto matches the virtual screen's sharpness to the headset's 2160x2160 displays to save work on drawing detail that is too small to show on the displays.
- **AV1** can be picked under Codec where both the PC and the headset (SteamOS 0.5 or newer) offer it.
- **Legacy Options** for managing 3D scene drawing and other settings that are no longer relevant for most setups after SteamVR 2.19. Nightfall now hands layers directly to the compositor for most things.

#### Controllers, buttons and shortcuts

- **Chords:** hold a controller's grip and its other buttons do a second job. Customizable in the controller layouts on the Buttons tab. The bumpers are the right click now that Chords is on the grip button.
- **Custom Shortcuts:** up to ten programmable key combinations of your own, on the keyboard's Expand pad (Win > Custom) and on controller buttons.
- **More buttons:** these new choices join the ones you could already put on the controllers' customizable buttons:
  - **Windows:** snap or minimize a window, switch virtual desktops, zoom with the Magnifier, and open Run, Windows Settings, the clipboard history or the emoji panel.
  - **Editing:** back, forward and reopen a closed tab.
  - **Media:** stop, and the PC's own volume and mute.
  - **Nightfall:** Hide Screens, Passthrough, Microphone, Stats, Hide PC Cursor, Stream Connection, Reconnect Stream and the Connection page.
  - **Any single key** on the PC's keyboard, and your Custom Shortcuts.
- **Hide Screens**, one of the new button choices: hides every screen so you can see your room, and brings them back. Screens can also be brought back by holding the Steam button.
- **Ready-made button profiles:** Media, Browsing and Editing give the grip (Chord) a set of jobs for that kind of work; the "One Controller" profile gives each controller the other's buttons with its grip held (face buttons are D-pad and vice versa when holding the grip button).
- **Keyboard keys on the gamepad:** in the Custom gamepad layout, in addition to the normal gamepad buttons, game layouts can now also include any keyboard key, including F1 to F12 and the Windows key.
- **Gamepad+Gyro** (Control > Emulate): a gamepad with motion from the controller, for games that use it. Uses your primary hand's controller.
- **Game Mode Ray:** Hidden turns off the pointer ray while you play in game controller mode.
- **Gamepad Icon:** in game controller mode, a gamepad icon takes the grab bar's place to prevent misclicks. Always Shown keeps it visible; Auto-Hide shows it only when you point there. A long click on it unlocks the grab bar and the icons beside it, including the menu's.
- **Stick Click Shortcut:** choose whether clicking both sticks turns game controller mode on (hold both to turn it off).

#### Cursor, beam and looks

- **The VR cursor takes the PC cursor's shape** with this port's Meteor: arrow, hand, text, resize, open and closed hand, zoom, and others. It also shows resize and move arrows over a screen's corners and grab bar. The shapes are KDE's Breeze cursors, changed for Nightfall.
- **Personalization:** a color picker for the cursor, beam, controllers and glow, with a full color map, sliders and a hex code input. **Controller Finish:** Matte, Glossy or Soft. **Controllers in Front** of the screens, or behind.
- **Beam Opacity, Beam Style and Beam Length.** Adaptive length reaches what you point at.
- **Cursor Size:** make the VR cursor smaller or larger, from 50% to 250%.
- **Touch VR Cursor** (Advanced Settings > Controllers & Cursor): choose what the VR cursor does when no finger is on the controller: hide, dim, or stay active. It works with Cursor Follow set to Capacitive Touch.
- **The PC's cursor follows with your fingers off, too.** With Cursor Follow on Capacitive Touch and Cursor Type on Circle or Pointer, the PC's cursor keeps following where the controller points when no finger is on it, and the faint Pointer still takes the PC cursor's shape. It can't click until you touch the controller again, and it stops once the controller has lain still for about 4 seconds. With PC Cursor, letting go still stops it.
- **Hide PC Cursor** leaves the PC's own cursor out of the picture. If the two ever get out of sync, hold the button for a second to correct it.
- **Pick up the PC's mouse and its cursor comes back.** With Hide PC Cursor on and this port's Meteor, moving the PC's own mouse shows the PC's cursor in the headset, and it hides again a few seconds after you stop. It works best with Cursor Follow on Capacitive Touch: let go of the controller, and while the mouse moves it has the cursor to itself. While your fingers rest on the controller, the cursor snaps back to where it points.

#### Screens and menu

- **Hide Windows in Room View:** a double press of the Steam button shows only your room, hiding all screens and menus. (On for new installs, toggle in Advanced Settings.)
- **Grab Bar:** choose what stays visible under a screen when you aren't pointing at it: Auto-Hide (nothing), Bar Shown (the bar), or Bar and Icons (both).
- **Dashboard Icon:** a Nightfall icon on SteamVR's dashboard bar that opens Nightfall, if you want it, with Keep and Remove links the first time you use it. You can also turn it on or off in Advanced Settings, or with the `dashboard-icon.sh` script in Nightfall's folder.
- **A small helper program for SteamVR:** it runs beside Nightfall for the "SteamVR" background and to notice when Room View is open, and closes when Nightfall does. If you turn on Dashboard Icon, it also keeps the icon on the dashboard bar while Nightfall is closed.
- **Back to Desktop** on the connection screen.
- **Exit asks for a confirmation click in Nightfall's menu.**
- **Advanced Settings in clearer groups:** Screen, Screen Position, Menu & Keyboard Position, Controllers & Cursor, Colors, Game Mode, Performance, Voice & Microphone, Connection, General and About. Under Performance, Legacy Options holds Flat Screen, Render Resolution, Background Resolution, Curved Filter and Foveation, which matter only where Nightfall draws a screen or the background in its own 3D scene (for example SteamVR older than 2.19). It reads Disabled unless set to Shown Below; while it is hidden, those settings act as their defaults and your choices are kept.
- Menu text for the new options in all 20 of this port's languages.
- **Source Code** link under Advanced Settings > About.

#### Connection and Wi-Fi

- **A Connection page**, opened from the signal icon in the menu: which PC and which link carry the stream, how strong and fast Wi-Fi and the adapter are, the network delay, and how many frames were lost or late in the last minute. The words for the signal, from strong to weak, follow what VR streaming needs.
- **Wi-Fi Power Saving** (Advanced Settings > Performance). With power saving on, the headset's Wi-Fi could stop working for a minute or more after a stream ended, so connecting again failed. Nightfall can switch power saving off while Nightfall runs and back on when it closes. It uses sudo for that one command, and the installer asks first. If you prefer, you can also turn this off system-wide on your own in Steam's settings: under Wi-Fi, switch off "Enable Wi-Fi Power Management".
- **Find Stronger Node** and **Switch Nodes** on the Connection page, for homes with mesh Wi-Fi. "Default" mode leaves wide scans and nodes to SteamOS. "No Wide Scans" mode prevents SteamOS from doing wide scans during a stream, if you find those interrupt your stream. Also added a few signal ranges, "When Fair," "When Weak," or "When Very Weak": when the signal drops that far, Nightfall does a narrow scan, and if that hasn't returned a stronger signal, Nightfall releases the hold and asks SteamOS for a wide scan and to move to the stronger node.
- **If Wi-Fi drops,** Nightfall asks SteamOS to connect again to the network the stream was using, up to three times.
- **Wake PC** works on the Frame: the PC's network card address is saved when Nightfall connects to a paired PC. You will need to enable your PC to accept magic packets (Wake-on-LAN) separately.

#### Heat, battery and performance

- **A Headset page** with temperatures, power, battery time and the chips' speeds, opened from an icon in the menu that shows how hot the headset is, as a gauge or as the temperature of whichever chip is nearest its limit (Heat Icon). An optional heat warning if your headset is throttling itself, and an optional live battery icon on the menu.
- **Performance Safeguards:** Camera FPS Limit, which caps FPS at 90 when a color camera add-on is showing your room in passthrough or Room View. Background Safeguard, which shows Nightfall's landscape backgrounds (Artemis) as black at 120 and 144 Hz so the frame rate holds.

#### Voice

- **More voice commands.** Nightfall listens in the language its menu is set to, for dictation and for commands, and every command now has phrases in English and this port's 20 other languages. Say "what can I say" for the whole list. New ones:
  - **Screens:** Screen Size, Screen Distance, "full screen," the Screens tab's buttons and layouts, and "hide screens" / "show screens."
  - **Cursor:** Cursor Size, and "hide PC cursor" / "show PC cursor."
  - **Menu:** open any tab or page ("open picture"), or change the menu's language ("language Spanish").
  - **Controllers:** load a button profile by its name.
  - **Wi-Fi:** "find stronger node."
  - **Your PC:** arrow keys and other keys, window snapping, media keys and the PC's own volume.

#### Clipboard and PC

- **Copy and paste with the PC** (Clipboard Sharing), adapted from tB0nE's Nightfall 0.9.1. In this port it also works with apps open on the SteamVR desktop, such as a web browser: copy on the PC and paste there, or the other way around.

### Changed

#### Backgrounds and picture

- **A steadier picture when a frame runs late:** Nightfall hands SteamVR the depth of its 3D scene with each frame, as Valve's guidance for the Frame recommends.
- **The least important layers go first:** SteamVR can only hold so many layers at once. When it runs out, the controllers and the grab bar are drawn in Nightfall's own 3D scene instead, so the screens, menu, keyboard and messages keep theirs.

#### Controllers, buttons and shortcuts

- **A controller SteamVR loses sight of** (under a blanket, say) keeps its beam and buttons active while capacitive touch sensors detect you are holding it.

#### Screens and menu

- **The menu and keyboard** stay ready while hidden and redraw only while in use.
- **The menu stays open** when the stream loses connection or reconnects.
- **The keyboard hides while SteamVR's dashboard is open**, and comes back after.
- **Start Distance is now called Screen Distance.**
- **The Stream tab keeps its normal color while the stream is muted.** The Muted button beside Exit shows it.
- **Clearer tooltips:** many of the menu's descriptions are rewritten in plainer words, and the ones that were wrong or cut off are corrected.
- **Nightfall starts outside Steam's launch tree**, the way tB0nE's own Steam Frame launcher does, so the headset's volume buttons behave with the SteamOS desktop open.

#### Connection and Wi-Fi

- **Stream Link is now called Stream Connection**, in Nightfall and in Meteor's menu.
- **Multi-Link stops sending over the adapter** while the adapter is out of reach, and starts again when it is back.
- **Shorter freezes when a frame is lost:** when the stream has to wait for a fresh picture from the PC, Nightfall asks for it at once (it could wait up to about 1.7 seconds).
- **Smoother sound after late packets:** the sound catches up by playing about 2% faster for a moment instead of dropping a piece.
- **From tB0nE's Nightfall 0.9.2:** the headset can keep Wi-Fi scans off the stream's radio while streaming (when Switch Nodes isn't on Default), reconnects when the video stalls mid-stream, and shows the right display rate after it is changed in SteamVR. Takeya Saito wrote all three.

#### Heat, battery and performance

- **A new install starts at 72 fps**, the coolest and lightest on the battery. FPS on the Frame runs from 72 to 144.
- **Other new starting settings** (your own settings stay as they are after an update): about 1920x1080, Cursor Steady and Beam Length on Adaptive, Screen Res on Auto, Hide Windows in Room View on, and the heat and battery icons as numbers. With this port's Meteor: Cursor Type on Pointer, Cursor Follow on Capacitive Touch and Hide PC Cursor on. With another host: the PC's own cursor.
- **Smoother at 144 Hz:** drawing runs on its own thread on the Frame.
- **Heat:** Hz Cap's Auto eases off while the headset is cooling the model's chip, and Background Resolution's Auto steps down a notch at a time while the graphics chip is being cooled. Decreased the lower floor for models so the chips have more time to rest between draws.

#### Installer

- **The installer's last page is a list** where each question can be opened again. It also offers to turn off SteamVR's "Pause VR when headset is idle" if that is on: with it on, the picture goes black whenever the headset's sensor thinks you've taken it off, even for a split second while you're wearing it.
- **The installer no longer asks for a resolution:** a first install sets 1728 in SteamVR and Throttling off for Nightfall; a setting already there is kept. Most images are handed directly to SteamVR's compositor and are not affected by app resolution.
- **The installer offers "Small only"** (466 MB) for voice typing, in addition to the previous options (both, base only, or none).

### Corrected

- **A dictated sentence beginning with a voice command could press a menu button.** Starting dictation with a button's name, such as "background noise is loud," could step the background button through its choices before the words were typed. Now a button is pressed only when you say one of its real choices.
- **A crash while closing Nightfall**, after a stream had failed to start, no longer happens in our tests.
- Nightfall closes cleanly, and closes when SteamVR asks it to. Exit Game in Steam lets it close itself, and it closes by itself if SteamVR stops underneath it.
- The two-over-one screen layout put both upper screens in the same spot.
- The background over your room (PT Fade) went missing after a monitor was added or taken away.
- **The glow around the screen no longer darkens your room.** With Passthrough on and Ambient set to Slow or Live, there was a dark frame around the screen where the glow was dim.
- The dimmed VR cursor hid behind a curved screen toward its sides, and didn't show on the menu or keyboard.
- **Transparent layers looked too dark where they fade.** The fading tip of the beam looked black over the menu and keyboard. The beam, menu, keyboard and cursors now go to SteamVR with their fades curve-corrected (worked out in linear light), so they blend smoothly.
- **Scrolled rows ran over the top of the menu.** On long pages such as Advanced Settings and Buttons, rows now slide under the page's top edge and are cut off there.
- The Licenses list was too wide for the page.
- After the menu's language was changed, the first press of Voice Commands didn't open its list.
- **The PC could refuse to start the stream** when its app list held a leftover entry for Desktop, from a time when another device was streaming. Nightfall kept choosing that entry; now it leaves it out.
- In Portuguese, Russian and Ukrainian, a few long button names made the menu wider than its window.
- **The uninstaller only touches this port's own settings.** Early release 1's also looked in the original Nightfall's settings folder for settings left by this port's first builds, and could remove the original's settings by mistake.
- **Install virtual display driver**, in Meteor's menu, did nothing.
- **Meteor's pairing question** could open behind the window you were typing in. It now stays on top until you answer. Meteor's Setup now comes to the front when it opens.

### Security and privacy

- **With Logging off, Nightfall keeps no log of a run**, the engine's own log included. Only small status files stay, such as when the last run began and ended.
- **The log copy made for sharing hides more names:** those of your Wi-Fi networks, and of Bluetooth and audio devices, are replaced with short tags.
- The optional audio snapshot (Logging on) no longer records the title of what is playing, and uninstalling also removes the installer's saved desktop settings.
- Copied text is never logged; the clipboard log lines give sizes only.

### Nightfall Frame Meteor (this port's build, 0.9.0-port.1)

#### Installing

- **A name of its own:** this port's Meteor is now Nightfall Frame Meteor in Windows, installs in Program Files, and leaves the original's Nightfall Meteor alone. It comes as a zip file.
- **Run Meteor as administrator**, an option in Setup (off unless ticked), so the pointer and other Nightfall inputs work in Task Manager and other administrator windows.
- Setup asks to close SteamVR first before installing Meteor.
- Setup's choices are in plainer words. PC VR games says "Quest only" and starts unticked, and the larger 3D depth model starts ticked only if your NVIDIA card can run it. Installing over this version or a later one keeps what you had ticked.
- Pairings are kept for each Windows account.
- Uninstalling Meteor asks whether to remove its settings, logs and downloaded models, and removes its folder in Program Files.

#### Tray menu

- **Start with my computer** can be switched on and off in the tray menu when Meteor runs as administrator too, and installing again keeps your choice.
- Tray switches for clipboard sharing with headsets, and for hiding the PC's cursor in the headset (the same setting as Nightfall's Hide PC Cursor; changing on Meteor changes it in Nightfall and vice versa).
- "Stream Connection" in the tray menu.
- The tray menu stays open after you tick something in it, and some of its texts are in plainer words, such as "Meteor's host" in place of "Sunshine", and "Open the host's user name and password".
- Hides Meteor's PC VR menu if the connected headset is a Steam Frame. This unofficial port is focused on desktop streaming, not VR gaming.

#### Cursor and monitor

- The VR cursor's shape: Meteor tells the headset which cursor Windows is showing: resize, waiting, grabbing, etc.
- The PC's cursor is shown again when no headset is streaming.
- **From tB0nE's Vibepollo:** Nightfall tells the PC's streaming program plainly to show or hide the PC's cursor, so Hide PC Cursor doesn't get out of sync.
- **From tB0nE's Meteor 0.9.1:** your PC monitor keeps its own refresh rate while you stream. Before, a 240 Hz monitor could be switched to 60 Hz to match the headset.

## Early release 1

Nightfall as a native SteamOS app on the Steam Frame, with hardware video decoding, SteamVR's controller models and a display rate that follows the stream. It brought 3D made on the headset, Stream Link over Wi-Fi and the Frame's wireless adapter together, voice typing and voice commands, keyboard tabs, Head Lock with Level and Tilt, button layouts and profiles, color camera handling, eye-tracked foveation, a pairing window in this port's Meteor, a Logging switch with cleaned logs, and menus in English and 20 more languages. It also brought changes in Meteor for sound after silence, the microphone, pairing, media keys and TensorRT on more NVIDIA cards.
