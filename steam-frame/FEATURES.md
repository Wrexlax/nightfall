# Features of the Steam Frame port

The [README](../README.md) has the installation. What changed in each release
is in the [change log](CHANGELOG.md).

## What is Nightfall?

Nightfall, by tB0nE, puts your PC's desktop and games on big screens that
float in your headset. You place them anywhere, curve them, resize them,
and see your real room around them with passthrough. It can also turn an
ordinary flat game or film into stereoscopic 3D as you watch.

If you know Moonlight XR, it is the same family of app: your PC does the
work, the headset shows it, and both can make that 3D on the headset
itself. What sets Nightfall apart is Meteor.

<details>
<summary><b>How AI 3D works, briefly</b></summary>

A neural network that has learned from a great many images looks at each
frame and estimates, for every part of the picture, how near or far it is.
That gives a depth map. Nightfall then shifts the picture slightly
differently for each eye according to that depth, and your brain reads the
result as 3D. The depth is a best guess, not a measurement, which is why
it is impressive most of the time and now and then odd around fine edges.
More on the general idea:
[2D to 3D conversion](https://en.wikipedia.org/wiki/2D_to_3D_conversion)
on Wikipedia.

</details>

### Meteor

Nightfall Meteor is tB0nE's optional helper for the PC. It isn't required
to use Nightfall, but in my opinion it is the beating heart of Nightfall
and what makes the project so good.

It sits between the headset and the streaming host, which lets the host,
Windows and the headset talk to each other in ways they otherwise can't.
Its most useful feature is making the 3D depth on the PC's graphics card
and sending it to the headset alongside the picture:

* **Depth that keeps up.** Meteor makes a depth map for each frame the PC
sends, up to the stream's rate, as far as the PC's graphics card and
Meteor's settings allow. That is far more depth maps per second than the
headset's own models make.
* **Bigger models on cards that can run them.** On supported graphics
cards Meteor can run Video Depth Anything, a larger model that follows
motion over time, accelerated with NVIDIA's TensorRT.
* **Less work for the headset**, which leaves it more room for the picture.

As with tB0nE's Nightfall on Quest, Meteor also makes the headset's
microphone a PC input, for voice chat,
recording or Windows' voice typing (on Windows this needs VB-CABLE, see
the [README](../README.md#two-free-extras-for-the-pc)), and it brings a streaming
host of its own, so you don't need to install another one.

### Already in Nightfall

All of this is tB0nE's work, and it works in this port:

* **AI 3D**, using tB0nE's EdgePad models, which are versions of ZipDepth.
tB0nE retrained the wide ones (512 and 672) for wide screens; 256 and 384
keep ZipDepth's original training.
* **Meteor** making the 3D on your PC, and the headset's microphone as a
PC input.
* **Screens you grab, curve, resize and place anywhere**, with a bezel and
an ambient glow.
* **Several screens**: your PC's monitors plus virtual ones (with Meteor's
built-in host).
* **Passthrough with an adjustable fade** that darkens your room as much as
you want.
* **Backgrounds** behind the screen: Black, Ash, Snow and Data.
* **A full-size keyboard** with a trackpad: Esc, all twelve F keys, and a
row of one-press shortcuts such as Alt+Tab and Ctrl+Alt+Del.
* **Side-by-side 3D content**, gamepad layouts, and streams from 720p to
4K, from Sunshine, Apollo, Vibepollo and other compatible hosts.
* **Menus in English and 20 more languages.**

The interface, the full keyboard and, to my eyes, the most convincing 3D I
had seen from a desktop streaming app are why I began this port.

The original does more on Quest. Not in this port: its built-in browser,
hand tracking, USB Link, PC VR games through Meteor, and the PyroWave codec.

tB0nE's Nightfall has also moved on since 0.9.0. Its releases up to 0.9.3 bring,
among other things, physical screens, virtual screens and browsers sharing
one set of tabs that can be dragged between screens, custom resolutions for
virtual monitors, cropping for letterboxed video, color-key passthrough, and
copy and paste between browser and desktop tabs. 3D rooms and virtual
surround sound came with them too. This port doesn't have those yet. It does
have copy and paste with the PC, adapted from theirs to work on the Steam
Frame.
tB0nE's [releases](https://github.com/tB0nE/nightfall/releases)
have the full list.

## What this port adds to Nightfall 0.9.0

These are the main additions, measured against Nightfall 0.9.0, which the port
is built on. The [change log](CHANGELOG.md) has the rest. tB0nE's own Steam Frame build has some of it too, such as hardware
decoding, motion from the controllers and streaming over two connections at
once. The [README](../README.md#what-this-port-adds) has the short version.

* **A native SteamOS app for the Frame**, with hardware video decoding,
SteamVR's own controller models, and a display rate that follows the
stream: 72, 90, 120 or 144 Hz.
* **3D made on the Frame itself**, without Meteor, as tB0nE's Nightfall does
on Quest. It uses tB0nE's
EdgePad models running on the headset's graphics chip or its processor,
in four sizes.
* **Stream Connection.** Picture, sound, controls, microphone and depth can
travel over Wi-Fi and the Frame's wireless adapter together, with a
choice of Multi-Link, Adapter first or Wi-Fi only, in the headset or in
Meteor's menu.
* **Voice typing and voice commands.** Hold a button and speak, and what
you say is typed on your PC. Say a menu button's name ("depth view",
"head lock", "curve 40") and Nightfall does it. Say a PC shortcut
("show desktop", "switch window", "copy", "screenshot") and Nightfall
presses those keys on the PC for you. It runs on the headset; nothing
you say is sent anywhere or saved.
* **More on the keyboard.** Tabs that swap the original's trackpad for
arrows, a number pad, media keys or Windows shortcuts; Shift, Ctrl and
Alt that work like a phone's (one press for the next key, two to lock);
and a Mic key that starts voice typing, either Windows' own or this
port's on the headset.
* **Grab the menu or the keyboard anywhere.** Any spot on them that isn't
a button moves them.
* **Head Lock, with Level and Tilt.** The screen can follow where you look,
up and down included, staying level or tilting with your head. (Nightfall
0.9.3 has a pin of its own, which brings the screens along as you walk and
turn.) On Quest, recentering and lying down
are taken care of by the headset's own system. On the Frame this port
does that part itself: Recenter puts the screen where you are looking,
including above you when you lie back.
* **A Grab Bar setting** for what stays shown when you aren't pointing at it
(Advanced Settings > Screen > **Grab Bar**).
* **Moving things with the stick.** While you drag a screen, the menu or the
keyboard, the stick sends it farther or closer, and with the grip held it
moves it up, down and sideways or rolls it with your wrist.
* **Gamepad Icon.** In game controller mode, a gamepad icon takes the grab
bar's place to prevent misclicks. Always Shown keeps it visible; Auto-Hide
shows it only when you point there. A long click on it unlocks the grab bar
and the icons beside it, including the menu's.
* **A cursor that knows when you're holding the controller.** With Cursor
Follow on Capacitive Touch, taking your fingers off the controller switches
its pointer ray off and turns the VR cursor faint, so it can't click by
accident. With Cursor Type on Circle or Pointer, the PC's cursor keeps
following where the controller points until it has lain still for about 4
seconds. With PC Cursor, it stays where it was.
* **Your own button layouts.** Building on the original's two gamepad
layouts and its keyboard-and-mouse layout for games: choose what each
controller button does on the desktop or in games, make your own
layouts, and save them as profiles to switch between in the menu or by
saying the profile's name. Place the menu and keyboard where you like
them and make that the default.
* **Color camera handling.** Nightfall can tell when a color camera add-on
is showing the room, such as Arcturus Vision. When color passthrough comes
on, Nightfall drops to 90 fps by itself, to keep head turns smooth with the camera running.
When it goes off, or the headset switches over to its own
cameras, Nightfall returns to a higher FPS if you have set one. It warns
you five seconds ahead, because the stream reloads briefly.
* **Backgrounds that blend with your room.** The fade itself is tB0nE's, and
fades your room to black. Here it fades to the background you choose
instead, so Ash, Snow, Data or Artemis can show over your room.
* **Artemis**, a background of this port's own: a crater floor on the Moon.
* **A Headset page** with temperatures, power and battery time, and a heat
icon in the menu.
* **Eye-tracked foveation** for large curved screens. It uses the Steam
Frame's own eye tracking and SteamVR's foveated rendering, so what you
look at stays sharp while the edges of your view cost less to draw.
Where you look is never logged. It helps only a screen Nightfall draws
in its 3D scene (Flat Screen: 3D Scene, or a curved screen on a SteamVR
older than 2.19), so it is in Legacy Options. From 2.19 a
curved screen is a curved layer, which is cheaper to draw and doesn't
need it.
* **A pairing request that's hard to miss.** This port's Meteor opens a
window in front of everything with the PIN, as well as the notification.
* **Dashboard Icon:** a Nightfall icon on SteamVR's dashboard bar that opens
Nightfall, if you want it, with Keep and Remove links the first time you use
it. You can also turn it on or off in Advanced Settings, or with the
`dashboard-icon.sh` script in Nightfall's folder.
* **A small helper program for SteamVR:** it runs beside Nightfall for the
"SteamVR" background and to notice when Room View is open, and closes when
Nightfall does. If you turn on Dashboard Icon, it also keeps the icon on the
dashboard bar while Nightfall is closed.
* **A Logging switch** in Advanced Settings (off on a new install), and a
shareable copy of the log with addresses and names masked, on the
headset and in this port's Meteor.
* **Starting settings chosen with the battery in mind.**
* **Colors and finishes** for the cursor, beam, controllers and glow, chosen
with a color picker or a hex code. **Beam Opacity, Beam Style and Beam Length**
are beside them.
* **Cursor shapes.** With this port's Meteor, the VR cursor takes the shape of
the PC's cursor, drawn from KDE's Breeze cursors.
* **The PC's own mouse brings its cursor back.** With Hide PC Cursor on and this
port's Meteor, the PC's cursor shows in the headset while someone moves the
PC's mouse, and hides again a few seconds after they stop. It works best with
Cursor Follow on Capacitive Touch: let go of the controller first, because
while fingers rest on it the cursor snaps back to where it points.
* **Chord:** a second job for each button while the grip is held.
* **Custom Shortcuts:** up to ten key combinations of your own, on the keyboard's
Expand pad (Win > Custom) and on controller buttons.
* **Gamepad+Gyro:** a gamepad with motion from the controller, for games that
use it.
* **Wi-Fi help:** power saving off while Nightfall runs, help moving to a
stronger mesh node, and a Connection page with the signal and lost frames.
* **SteamVR's own background** behind Nightfall, its moving Aurora included.
* **Hide Windows in Room View:** a double press of the Steam button can show
only your room. A new install starts with it on.
* **Voice commands and this port's own menu text in 20 languages** besides
English, as drafts that native speakers have not checked yet. Nightfall
listens in the language its menu is set to, for dictation and for commands.

What was measured is in [Measurements](NUMBERS.md).

## Make it yours

* **Buttons.** The Buttons tab lets you choose what each controller button
does (a key, a mouse button, Windows functions, media keys, voice typing, depth view, recenter and so
on), and what it does with the grip held (**Chord**), save sets of them
as **profiles** and switch between them, set the
keys used in games, and choose the gamepad layout. Profiles > Default
brings back Nightfall's own. A profile can also be loaded by voice, by
its name.
* **Where things sit.** Drag the menu and the keyboard to where you like
them, then Advanced Settings > Menu & Keyboard Position > **Save As
Default**: they start there from then on. **Original Default** goes back
to Nightfall's spots. **Menu & Keyboard Follow** makes them move along
when you move the screen.
* **Where the screen starts.** Advanced Settings > Screen Position:
**Screen Distance** is how far away it starts, and **At Launch** chooses
whether it appears in front of you or where you left it. It opens at the
size you last gave it, with **Screen Size** or by dragging a corner.
* **Colors and looks.** In Advanced Settings > Colors you can color the cursor,
beam, controllers and glow with a color picker or a hex code.
**Controller Finish**, **Cursor Size**, **Beam Opacity**, **Beam Style** and
**Beam Length** are just above, under Controllers & Cursor.
* **Backgrounds.** Choose what's behind the screen on the Picture tab.
* **Everything back to how it came:** Advanced Settings > General >
**Reset Settings** (your paired PCs, button mappings and profiles,
language and speech models are kept).

## With a color camera add-on

* **Camera FPS Limit** keeps head turns smooth while the color camera is
running. In Advanced Settings > Performance, click the **Performance
Safeguards** button to reveal the menu beneath it. The option only appears
when an add-on is fitted.
Auto is 90 fps only while the color camera is showing the room, in
Nightfall's Passthrough or SteamVR's own room view. On is 90 fps whenever
the add-on is fitted and Passthrough is on. Off leaves FPS alone.
* **Lowering the camera's own resolution** also helps. In the Arcturus Vision
Camera app: Passthrough settings > **Passthrough resolution** > 2.5K
(from 5K).

## The buttons as they come

Everything but the triggers can be changed on the Buttons tab.

|Right controller|What it does|
|-|-|
|Trigger|Left click|
|Grip|Chord: hold the grip and press another button to use that button's second job|
|Bumper|Right click|
|A|Double click|
|B|Task View (every open window)|
|X|Show Keyboard|
|Y|Voice Typing (hold it and speak)|
|Menu|Nightfall Menu|
|Stick, up and down|Scroll|
|Stick click|Ctrl while you hold it (with the stick: zoom)|

|Left controller|What it does|
|-|-|
|Trigger|Left click|
|Grip|Chord, as on the right|
|Bumper|Right click|
|D-pad|Arrow keys|
|View|Nightfall Menu|
|Stick click|Ctrl while you hold it|

## The grab bar and moving things

The grab bar under the screen shows six icons when you point at it. From
left to right: microphone on and off, Game Controller mode, keyboard,
side-by-side 3D, **AI 3D** (the cube: turns the 3D made from a flat
picture on and off) and the menu.

The trigger and grip do more on the grab bar. Rolling and the
stick while dragging are this port's additions:

* **Trigger on the grab bar, and drag:** moves the screen. It tilts with
your wrist as you go.
* **Add the grip while dragging,** and twist your wrist: rolls the screen
(one corner up, the other down).
* **Push the stick while dragging:** up sends it farther away, down brings
it closer. **With the grip held too**, the stick moves it up, down, left
and right instead.
* **Trigger on a corner, and drag:** resizes it.

The menu and the keyboard move the same way.

Without the grip held, the triggers always left-click, so you can't lock
yourself out of clicking. A grip is Chord or a right click, as you choose. Everything else
can be changed in the Buttons tab, and Profiles > Default brings this
layout back. In Game Controller mode the controllers
are a gamepad for the PC instead.
