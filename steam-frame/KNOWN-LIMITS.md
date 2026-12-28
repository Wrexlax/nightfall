# Known limits

Of release 0.9.0-port.1. The [README](../README.md) has the installation and
troubleshooting.

* **PC VR games are not played through Nightfall on the Frame.** The
PC VR feature of the original needs a part of the headset app that has
not been made for the Frame. For VR games, use the Frame's own Steam
streaming.
* **Task Manager and other administrator windows ignore the pointer.**
Windows lets nothing an ordinary program sends reach a window that runs
with administrator rights, so while one is in front, pointing and
clicking from the headset do nothing. With Nightfall Meteor's own host,
Meteor's Setup has an option for this ("Run Meteor as administrator", off
unless ticked), and the pointer then works in Task Manager. Games and programs
you launch from Nightfall's app list then have those rights too, so only tick it
if you want that.
* **Two streaming hosts at once.** If Sunshine, Apollo or Vibepollo starts at
about the same time as Meteor's own host, both can end up on the same ports, and
the headset may reach the other one. Meteor doesn't notice this. Exit the other
one from its icon near the clock; Meteor and Nightfall can stay open. If it
starts with Windows, it can be back after a restart: in Windows' Services, set
its service (Sunshine Service, for example) to Manual.
* **Hide PC Cursor can get out of step** with Sunshine, Apollo or an older
Meteor. There Nightfall presses the host's own shortcut, which only switches
the cursor over, so if a press goes missing the two can end up the wrong way
round. Hold the Hide PC Cursor button for about a second, or press Advanced
Settings > Connection > Fix PC Cursor Hide. This port's Meteor is told
directly whether to show or hide the cursor.
* **Some touchpads may not bring the PC's cursor back.** With Hide PC Cursor on,
this port's Meteor shows the PC's cursor while someone moves the PC's own mouse.
Windows doesn't always say that a laptop's touchpad moved it, and then the
cursor stays hidden. Turn Hide PC Cursor off to use it.
* **A network you share with strangers.** The picture isn't encrypted on your
local network, so don't stream anything private on a network you share with
strangers.
* **Public Wi-Fi.** Windows often labels home networks as public, so this
port's Meteor accepts connections on those too. That way your headset can
find your PC. Pairing still needs a yes on the PC. On Wi-Fi you share with
strangers, it's best to exit Meteor when you aren't using it.
* **The picture can stop on Wi-Fi.** A weak Wi-Fi signal or a busy
network (other devices, or neighbors on the same channel) can stop the
picture for a moment. Where Wi-Fi hands over between mesh units, a stop
can last one to three seconds, and now and then much longer. A scan for a
stronger node can stop it for a few seconds too. Stream Connection helps
while the adapter is in reach.
* **Little or no testing yet:** AMD graphics cards, AV1, tB0nE's Meteor with this
app, and this port's Meteor with tB0nE's apps.
* **Languages** other than English are drafts, and voice commands in
them have barely been heard by a speech model. Corrections are welcome.
* **Two different Meteors.** This port comes with its own build of
Nightfall Meteor, called Nightfall Frame Meteor (version
0.9.0-port.1), and that is the one everything in these pages describes.
tB0nE's Nightfall has its own way of using both links in its newer releases,
built separately from this port's Stream Connection and working differently.
A few things described here need this port's Meteor:
controls, microphone and depth over both links, Adapter first, the media
keys, the pairing window, the Stream Connection choice in Meteor's menu and the
VR cursor taking the PC cursor's shape.
* **Beside the original's Meteor on one PC.** If you uninstall tB0nE's
Nightfall Meteor, virtual monitors stop working in Nightfall Frame Meteor too,
because both use the same Windows driver. To bring them back, right-click
Meteor's tray icon, choose Game streaming host > Install virtual display driver,
then restart Meteor.
* **After using a virtual monitor,** Windows may keep one connected until Meteor
restarts. If your PC's screen goes black, press Win+P and choose another
option, then restart Meteor.
* **Beside the original's Steam Frame build.** This port keeps its settings
in a folder of its own, so both can be installed on one headset without
one starting with the other's settings.
* **Backgrounds and heat.** A background is drawn every frame. At the
highest resolutions and at 120 and 144 Hz that adds up; Black costs
nothing. Background Safeguard shows landscape backgrounds such as Artemis
as black at 120 and 144 Hz unless you turn it off (in Advanced Settings >
Performance, click Performance Safeguards to reveal the menu beneath it).
* **Copy and paste with the SteamVR desktop** works only while that
desktop is open when the copy is made. The desktop's clipboard tool (KDE's
Klipper) keeps its own history of what was copied. It's best not to copy passwords this way.
* **The picture can blink to black** when SteamVR's "Pause VR when headset is
idle" is on and the headset's sensor briefly thinks it was taken off. The
installer offers to turn that setting off.
* **Screens, the menu and the keyboard have no back side.** One that is turned
away from you can't be seen. Recenter, or hold the menu or keyboard button.
* **A held modifier changes Windows shortcuts.** If Shift, Ctrl or Alt is on
when you press a shortcut, the PC gets both, and something else may open.
* **SteamVR's own background can't be blended with Nightfall's Passthrough.**
To see it with your room, use SteamVR's room view (double press the Steam
button). Hide Windows in Room View has no effect with this background.
* **Some cursor shapes need this port's Meteor**, and a cursor Meteor
doesn't recognize shows as the arrow.
* **144 Hz running at 72.** Now and then, SteamVR holds a launch at 144 Hz to
half rate, so every frame shows twice. The installer turns SteamVR's frame
throttling off for Nightfall unless you have set it yourself, but it has still
happened with throttling off. Restarting Nightfall has brought 144 back. If it
keeps happening, check that Motion Smoothing and throttling are off for
Nightfall in SteamVR's Settings > Video > Per-Application
Video Settings.
* **Also not in this port:** the original's built-in browser, hand tracking,
USB Link and the PyroWave codec.

# Ideas for later

* **Profiles that follow the game:** the button profile switching by
itself with the game you start on the PC.
* A menu and keyboard that keep their place the way SteamOS's own do when
the screen is pushed far away. This port has an option for the menu and
keyboard to follow the screen.
* **Edge Alignment, Contour Cleanup and Depth Sync for 3D made on the headset.**
In tB0nE's Nightfall they are for Quest; they haven't been tried on the Frame.
* **Your own 360° pictures as backgrounds.**
* **More backgrounds**, with Snow, Ash, and Data background effects layered over
any of them.
* **Themes:** colors for the menu, keyboard and text, saved as themes you can
switch between.
* **Controller buttons that fit what you're pointing at:** B goes back in a
menu, and over the keyboard the buttons type keys such as Backspace and Space.
* **Copying files and pictures** between the PC and the headset. Today it is
text only.
* **Turning a screen** so that one side comes nearer.
* **Turning notices and confirmation pop-ups off.**
* **A cursor or beam that changes color** while a click is held.
* **Catching up with tB0nE's newer releases.**
