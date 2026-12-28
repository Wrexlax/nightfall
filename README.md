# Unofficial Steam Frame port of tB0nE's Nightfall

Nightfall streams your PC to your Steam Frame, so you can play your games and
use your desktop on big virtual screens. It can also turn whatever is on them
into 3D as you go: 2D games, videos, web pages or your everyday desktop.

The 3D works best with Nightfall Meteor, the companion app for your PC. Meteor
can run larger 3D models and keeps up with fast motion far better than the
headset can alone, while using
[less battery](steam-frame/NUMBERS.md#battery) and making less heat than most
of the headset's own models. It also connects the headset more closely with
your PC, with media controls, a shared clipboard, the headset's microphone for
voice chat, and a cursor that matches the one on your PC.

No Meteor? The headset can make the 3D by itself. This port runs as a native
SteamOS app.

This is an **unofficial port** of tB0nE's
[Nightfall](https://github.com/tB0nE/nightfall), made by a Steam Frame owner.
Nightfall and Meteor are tB0nE's work, and that project is where they are
developed; this port adapts them to the Frame and adds a few things.

It is built on Nightfall 0.9.0 and has been tested on one Steam Frame with
one Windows PC (an RTX 5090). On another setup something may behave
differently; if it does, please [report it](#report-a-problem).

[What this port adds](#what-this-port-adds) · [Quick start](#quick-start) ·
[Wi-Fi](#wi-fi-and-your-network) ·
[Something isn't working](#something-isnt-working) ·
[Features](steam-frame/FEATURES.md) · [Known limits](steam-frame/KNOWN-LIMITS.md) ·
[Measurements](steam-frame/NUMBERS.md) · [Change log](steam-frame/CHANGELOG.md) ·
[Credits and license](#credits-and-source)

## What this port adds

tB0nE makes a Steam Frame build of Nightfall too. It runs on a newer Nightfall
and has things this port doesn't, such as 3D rooms, virtual surround sound and
cropping black bars, and it's well worth trying. This port is for people who
would like these extras on the Frame:

- **Connection page:** select from three different ways to use the network:
  Multi-Link, Adapter first, or Wi-Fi only. Track signal, speed, lost frames and
  other stats.
- **Headset page:** temperatures, power use, battery time and other stats.
- **Your own buttons:** choose what each one does, save layouts as profiles, and
  hold the grip for a second set (Chords).
- **A bigger keyboard:** arrows, number pad, media keys, expanded Windows
  shortcuts, and up to ten custom keyboard shortcuts of your own, such as
  Ctrl+Shift+S, saved as single keys.
- **Your own look:** use a color map, sliders or a hex code to pick any color
  you like for the cursor, beam, controllers and screen glow. Adjust your VR
  cursor size, beam length, fade, and controller finishes.
- **Backgrounds that blend with your room,** Artemis on the Moon among them.
- **Voice typing and voice commands,** run on the headset.
- **3D made on the Frame itself,** for when Meteor isn't running on the PC.
  tB0nE's Nightfall does this on Quest.
- **More from Meteor:** media controls, and a cursor that takes the PC cursor's
  shape (resize, drag, loading, text editing and other cursor variants update
  your VR cursor).
- **Place screens your way:** adjust their position with the joysticks, and roll
  them with the controller. Head Lock can keep them in front of you, wherever
  you look.

Everything else is in [Features](steam-frame/FEATURES.md).

## Quick start

You need a Steam Frame and a PC on the same home network. Meteor needs Windows
10 or 11 (64-bit) and an NVIDIA or AMD graphics card with a current driver.
AMD hasn't been tried with this port yet.
Both downloads are on the
[releases page](https://github.com/Wrexlax/nightfall/releases).

1. **On the PC** (optional, recommended): download
   `Nightfall-Frame-Meteor-…-Setup.zip`, unzip it and run the Setup inside. It
   isn't signed, so Windows may show "Windows protected your PC": choose **More
   info**, then **Run anyway**, and **Yes** when Windows asks to let it make
   changes. If SteamVR is running on the PC, Setup asks you to close it. The
   choices that come ticked are fine. The larger 3D depth model comes ticked if
   your NVIDIA card can run it (RTX, or GTX 16). You can untick it: it is about
   500 MB more, and the PC makes 3D without it. Leave **Set up PC VR
   games** unticked; it is for Quest only. Optionally tick **Run Meteor as
   administrator** if you want to be able to control sensitive windows, like
   Task Manager, from inside your headset. Leave
   **Launch Nightfall Frame Meteor** ticked on the last page. Meteor's icon
   appears near the clock. **Start with my computer** in its menu decides
   whether it starts by itself.
2. **On the Frame:** switch to the SteamOS desktop, download
   `NightfallFrame-….tar.gz` and unpack it in Downloads. Open the folder,
   double-click `install.sh` and choose **Launch**.
3. **Answer the installer's questions.** It asks about Nightfall's icon in
   SteamVR's dashboard taskbar, the language you will speak and which speech
   models to download (Small only, 466 MB, comes chosen; or both, Base only or
   none), Wi-Fi
   power saving, and, if it is on, SteamVR's "Pause VR when headset is idle".
   Turning that last one off is recommended
   ([why](#if-the-picture-blinks-to-black)). On the last page leave **Done**
   chosen and press **OK**.
4. Start **Nightfall (Unofficial Port)** from your library
   (under Non-Steam). Choose **Select Server**, then **Scan Network**, then
   your PC in the list.
5. **Pair:** Nightfall shows a four-digit PIN, and a window on the PC shows
   the same PIN. Choose **Yes** on the PC within a minute. The stream then
   starts by itself. (Without Meteor, see [below](#without-meteor).)

To update, exit Nightfall and do steps 1 to 3 with the newer files. Settings
and pairings are kept. Coming from early release 1, Meteor starts fresh:
uninstall the old one first, then pair again.

### If the picture blinks to black

SteamVR has a setting called **Pause VR when headset is idle**. With it on,
the picture goes black whenever the headset's sensor thinks you've taken it
off, even for a split second while you're wearing it. The installer offers to
turn it off if it is on. The setting is for all of SteamVR, not only
Nightfall, and the headset may use more battery while it is set down. You can
change it later in SteamVR's settings, under Startup / Shutdown, or by running
`install.sh` again.

### Without Meteor

Nightfall also works with Sunshine, Apollo or Vibepollo on the PC. Open the
host's web page, find PIN (Sunshine, Apollo) or Clients (Vibepollo), and type
the PIN Nightfall shows.

Meteor brings a streaming host of its own, so there you need none of these. It
is also what lets the stream use the Frame's wireless adapter and Wi-Fi
together.

### Two free extras for the PC

Neither comes with Meteor, and Nightfall works without them.

- **Headset microphone on the PC:** install
  [VB-CABLE](https://vb-audio.com/Cable/), restart Meteor, and choose
  **CABLE Output** as the microphone in the program that should hear you.
- **Game Controller mode:** install
  [ViGEmBus](https://github.com/nefarius/ViGEmBus/releases/latest) 1.17 or
  newer, then restart the PC. If gamepads already work with Sunshine or
  Apollo, you have it.

## First steps

- **Move and resize:** drag the bar under the screen to move it, or a corner
  to resize it. While dragging, push the stick up or down to send the screen
  farther away or bring it closer.
- **Lost the menu or keyboard?** Hold its button (Menu, or X for the
  keyboard). After about a second it goes back to its usual spot; at about
  three seconds it comes right in front of you.
- **Click:** the trigger is the left click and the bumper the right click.
- **Second job for a button:** hold the grip and press another button. This
  is called Chord, and you choose the jobs on the Buttons tab.
- **Voice:** hold **Y** and speak to type on the PC. If you say one of
  Nightfall's commands, such as "recenter", the command runs instead. It is
  worked out on the headset; nothing you say is sent anywhere or saved. The
  installer downloads the speech model if you want one.
- **3D:** AI 3D is on by default. On its tab, **Runs On** chooses whether the
  PC or the headset makes the 3D, and **Quality** how detailed it is.
- **Colors:** the picker for the cursor, beam, controllers and glow is under
  Advanced Settings (the gear) > Colors.

### Which settings to start with

A new install starts at 72 FPS and about 1920x1080, or the PC's own size if
that is smaller. With this port's Meteor it also starts with **Cursor Type:
Pointer**, **Cursor Follow: Capacitive Touch** and **Hide PC Cursor** on; with
another host it starts with the PC's own cursor. Once you change one of those
three, your choice stays.

| You want | FPS | Stream size | 3D made by |
| --- | --- | --- | --- |
| The least work for the headset | 72 (as it comes) | 1080p | PC, with Meteor |
| Smoother motion | 90 | 1080p | PC, with Meteor |
| Fast games | 144 | 1080p | PC, or off |

These held their frame rate in this port's own tests, on one headset and one
PC. The figures are in [Measurements](steam-frame/NUMBERS.md). Streams up to
4K may work but need more testing. With AI 3D on, 4K is sent as 1440p unless
3D Mode is Standard. At 120 and 144 Hz, landscape backgrounds such as Artemis
show as black so the frame rate holds (Background Safeguard).

## Wi-Fi and your network

The signal icon beside the gear opens the Connection page, with the signal,
the frames lost and late, and most of the settings below.

- **Stream Connection.** With the Frame's wireless adapter plugged into the
  PC, and this port's Meteor, the stream can use both links.
  - **Multi-Link** (as it comes) sends everything over the adapter and Wi-Fi
    at once, so one covers for the other.
  - **Adapter first** leaves your Wi-Fi free and brings it in only when the
    adapter falters.
  - **Wi-Fi only** doesn't use the adapter.
- **Wi-Fi Power Saving** (Advanced Settings > Performance). I found that
  leaving Wi-Fi power saving on would sometimes stop the headset's Wi-Fi for a
  minute or more after a stream ended, so reconnecting could fail. SteamVR's
  own streams showed this too, not just this port's. Nightfall can switch power
  saving off while it runs and back on when it closes. The installer asks
  first. This is the one thing Nightfall uses `sudo` for: the command
  `iw dev wlan0 set power_save off`, and `on` again afterwards. If your SteamOS
  has a sudo password, SteamOS asks for it once and adds a permission for those
  two commands only. Other apps on your user account could then use those two
  commands as well. The uninstaller offers to remove the permission.
- **Mesh Wi-Fi.** As it comes (**Switch Nodes: Default**), Nightfall leaves
  Wi-Fi scans and changing nodes to SteamOS. The other choices keep the headset
  from scanning during a stream, because a wide scan can stop the picture for a
  few seconds:
  - **When Fair, When Weak** and **When Very Weak** look for a stronger node
    when the signal drops to -55, -60 or -67 dBm. A narrow scan comes first, on
    the channel in use, and a wide one only if that finds nothing better. This
    is experimental.
  - **No Wide Scans** doesn't look for one. SteamOS can still switch nodes, but
    it may take longer.

  **Find Stronger Node** does a wide scan right away.
- **If Wi-Fi drops,** Nightfall asks SteamOS to connect again to the network
  the stream was using, up to three times.
- **On a network you share with strangers,** it's best not to stream anything
  private. The picture isn't encrypted on the local network.

## Something isn't working

| What you see | What to do |
| --- | --- |
| **Installing** | |
| Double-clicking `install.sh` does nothing | Open Konsole and type `bash ~/Downloads/NightfallFrame/install.sh` (or wherever you unpacked it). |
| The installer says it couldn't reach Steam | Restart the headset, then run it again. Nightfall's files are already in place; only the library entry is missing. |
| The installer says Steam hasn't confirmed it yet | Restart the headset, then run it again. |
| The installer says Nightfall is running | Exit Nightfall from its menu, then run it again. |
| **Connecting** | |
| Scan Network doesn't find the PC | Press **+**, type the PC's IPv4 address and choose **Pair**. If Meteor's menu says the firewall is blocking the headset, choose **Allow the headset through the firewall...**. |
| It still doesn't connect by address | The host may use another port, for example `192.168.1.20:49989`. Meteor's menu > Game streaming host > **Open host web page** shows it: use one less than the port in the page's address. If the page asks for a login, it is in the same menu, under **Open the host's user name and password**. |
| No pairing window on the PC | Right-click Meteor's icon and choose **Approve pairing** within a minute. |
| Another streaming host is on the PC (Sunshine, Apollo, Vibepollo) | Run only one. Another host can answer the headset in place of Meteor's own, and Meteor then never asks about the PIN. Exit it from its icon near the clock, then pair; Meteor and Nightfall can stay open. If it starts with Windows, it can be back after a restart: in Windows' Services, set its service (**Sunshine Service**, for example) to Manual. |
| No PIN, or the PC never asks | Remove the headset on the host's web page (Clients), remove the PC in Nightfall's server list (press Remove twice), then pair again. |
| **The picture** | |
| It blinks to black for a moment | Turn off **Pause VR when headset is idle** ([why](#if-the-picture-blinks-to-black)). |
| It stops for a few seconds | Usually Wi-Fi: a weak signal, a busy channel, or a change of mesh node. Move closer, or use the wireless adapter. |
| It turns choppy all at once | SteamVR has probably halved the frame rate. Lower FPS or Resolution one step, or choose a lighter 3D model. |
| At 144 Hz every frame shows twice | Restart Nightfall. If it keeps happening, turn Motion Smoothing and throttling off for Nightfall in SteamVR's Settings > Video > Per-Application Video Settings. |
| The background is black at 120 or 144 Hz | That is Background Safeguard. To change it, go to Advanced Settings > Performance and click **Performance Safeguards** to reveal the menu beneath it. |
| A screen, the menu or the keyboard has vanished | They have no back side, so one that is turned away from you can't be seen. Recenter, or hold the menu or keyboard button. |
| The heat icon is amber | The headset is slowing itself down to cool off. Lower the FPS, use the Black background, or let Meteor make the 3D. |
| **Controls** | |
| The PC's cursor is hidden when it should show, or the other way round | Hold the Hide PC Cursor button for about a second, or press Advanced Settings > Connection > **Fix PC Cursor Hide**. |
| The VR cursor is always an arrow | Cursor shapes need this port's Meteor, and Cursor Type set to Pointer. One Meteor doesn't recognize shows as the arrow. |
| Clicks do nothing in Task Manager | Windows blocks ordinary programs from controlling administrator windows. Meteor's Setup has an option to run it as administrator; read [Known limits](steam-frame/KNOWN-LIMITS.md) first. |
| A Windows shortcut opens the wrong thing | A held Shift, Ctrl or Alt is sent along with it. Turn it off first. |
| Game Controller mode does nothing | Install ViGEmBus (see [above](#two-free-extras-for-the-pc)). |
| The PC can't hear the headset's microphone | Install VB-CABLE (see [above](#two-free-extras-for-the-pc)). |
| **Codec** | |
| AV1 isn't offered | It is offered only when both the PC and the headset can use it. Use HEVC or H.264. |

### Report a problem

1. Turn on Advanced Settings > About > **Logging**, exit Nightfall, start it
   again and repeat the problem.
2. Open an issue at
   [github.com/Wrexlax/nightfall/issues](https://github.com/Wrexlax/nightfall/issues)
   with the build shown in Advanced Settings > About.
3. Attach `~/Downloads/Nightfall-logs/nightfall-latest.log`. In that copy,
   addresses, ids and keys are masked, and the names of networks and devices
   are replaced with short tags.

Meteor's log (its menu > **Open log**) is cleaned as it is written. The
streaming host's own log is not, so look through it before you share it.

## Uninstall

- **On the headset:** double-click `uninstall.sh` in `~/Games/NightfallFrame`.
  It asks separately about your speech models and settings. Removing the
  settings also removes your button mappings and pairings.
- **On the PC:** Windows Settings > Apps > Nightfall Frame Meteor > Uninstall.
  It asks separately about Meteor's settings and downloads.

## How this port came about

I asked tB0nE on Reddit whether a Steam Frame version was planned, and tB0nE
[replied](https://reddit.com/r/virtualreality/s/5bL9sd3tce) that someone with
a Frame could take the source and add support. So I did. tB0nE has since
released a Steam Frame build too. The two were made separately, and can be
installed side by side.

I can't recommend tB0nE's Nightfall and Meteor enough. Nightfall was the one
app that kept me going back to my Quest before I started on this port.

## AI-assisted development

I made this port with the assistance of AI coding tools to help with code,
translations, documentation and the Artemis scenes. I decided what went in and
completed tests in the headset. The software may contain mistakes, so if
something acts up, please report it and include a log.

## Credits and source

This port is other people's work put together and adapted. With thanks to:

- [**Nightfall and Nightfall Meteor**](https://github.com/tB0nE/nightfall) by
  tB0nE: nearly everything here is tB0nE's design and code, including the
  EdgePad depth models, clipboard sharing and the way the launcher starts the
  app.
- **Takeya Saito**, for four pieces carried over from newer Nightfall
  versions: keeping Wi-Fi scans off the stream's radio, reconnecting when the
  video stalls, following a display rate changed in SteamVR, and Auto Screen Res.
- [**Moonlight XR for Frame**](https://github.com/simplysanatori/moonlight-xr-steam-frame):
  the hardware video decoder and the script that adds Nightfall to your Steam
  library. Its source also showed how an app can change SteamVR's display rate.
- [**Moonlight XR**](https://github.com/Gilleece/moonlight-android-xr) by Sean
  Gilleece: early release 1 used its conversions of ZipDepth.
- [**ZipDepth**](https://github.com/fabiotosi92/ZipDepth), which the EdgePad
  models are made from.
- **Godot Engine**, and David Snopek's fix for foveated rendering on the Steam
  Frame (Godot pull request 124811).
- [**KDE's Breeze cursors**](https://invent.kde.org/plasma/breeze): the VR
  cursor's shapes. Copyright 2014 Uri Herrera and others, cursors by Ken
  Vermette, LGPL version 3 or later, changed for Nightfall.
- **whisper.cpp** and OpenAI's Whisper models (voice typing), **ncnn** and
  **LiteRT** (depth models on the headset), and moonlight-common-c, FFmpeg,
  Opus and the others listed in the app under Advanced Settings > About >
  Licenses.

### Artemis

You stand on the floor of Schlüter, a real crater on the Moon, at night, lit
by the Earth. **Artemis** keeps it as dark as it would be. **Artemis Bright**
is brightened so the ground is easier to see. It is a drawn scene built from
these sources, all of them changed; the notices in the download list how.

| Source | Used for | Credit and license |
| --- | --- | --- |
| [SLDEM2015](https://pgda.gsfc.nasa.gov/products/54) | The shape of the land | NASA's LOLA Team and JAXA's SELENE/Kaguya Team; Barker et al. 2016, Icarus 273, 346-355 |
| [Lunar Kaguya Multiband Imager Mosaics](https://astrogeology.usgs.gov/search/map/lunar-kaguya-multiband-imager-mosaics) | The soil's brightness on the far hills to the right of the mountain | JAXA/SELENE; Lemelin et al. 2019, Planetary and Space Science 165, 230-243; USGS |
| [LROC](https://lroc.im-ldi.com/about/terms) Narrow Angle Camera terrain models and images | Closer land, the mountain, small relief, ground pattern and, in Artemis Bright, the detail on the far left wall | NASA/GSFC/Intuitive Machines; public domain |
| [Chang'e-4 rover terrain](https://doi.org/10.5281/zenodo.7645560) | The large near crater | Li, Fa and Jia (2023), doi 10.5281/zenodo.7645560, and Guo, Fa et al. (2021), [doi 10.5281/zenodo.4971121](https://doi.org/10.5281/zenodo.4971121); CC BY 4.0 |
| [NASA Astromaterials 3D](https://ares.jsc.nasa.gov/Astromaterials3D/) | The stones, from scans of 17 Apollo samples | NASA, Astromaterials 3D |
| [Apollo surface photographs](https://www.lpi.usra.edu/resources/apollopanoramas/) | The finest pattern of the ground | NASA; scans by the Lunar and Planetary Institute, CC BY 4.0 |
| [The Milky Way panorama](https://www.eso.org/public/images/eso0932a/) | The Milky Way's glow | ESO/S. Brunier, CC BY 4.0 |
| [Hipparcos](https://www.cosmos.esa.int/web/hipparcos/catalogues) and Tycho-2 catalogues | The stars | Credit: ESA; ESA 1997, The Hipparcos and Tycho Catalogues, SP-1200 (CC BY-NC 3.0 IGO); Høg et al. 2000, A&A 355, L27 |
| [GOES-East image, 22 April 2014](https://www.nasa.gov/image-article/satellite-view-of-americas-earth-day/) | The Earth | NASA/NOAA/GOES Project |

**The Artemis pictures are for non-commercial use only.** ESA distributes the
Hipparcos and Tycho catalogues under
[CC BY-NC 3.0 IGO](https://creativecommons.org/licenses/by-nc/3.0/igo/), and
the pictures contain their stars. Anyone who wants to use those pictures (the
files named `artemis_schluter`) commercially needs
[ESA's permission](https://www.cosmos.esa.int/web/esdc/terms-and-conditions)
first. The app's code is not affected and stays under the GPL.

The authors of the Chang'e-4 terrain ask that five more papers be cited with
it: Liu et al. 2015, Tang et al. 2020, Wu et al. 2021, Guo et al. 2021 and Bo
et al. 2022. They are listed in full in `NOTICE-moon-terrain.txt`, in the
download's `files/licenses` folder and in the app.

NASA, NOAA, JAXA, ESA, ESO and the others named here do not endorse this
software.

### Source and license

The source of both parts is at
[github.com/Wrexlax/nightfall](https://github.com/Wrexlax/nightfall), free
software under the GNU General Public License, version 3. The Artemis pictures
are the exception: [non-commercial use only](#artemis). The original
project's README is kept as [README-original.md](README-original.md).
Meteor's Setup includes tB0nE's build of [Vibepollo](https://github.com/tB0nE/Vibepollo), which is made by [Nonary](https://github.com/Nonary/Vibepollo), as its streaming host. It's the version from Nightfall Meteor 0.9.0, plus [a later change of tB0nE's](https://github.com/tB0nE/Vibepollo/commit/805235cf73ee37e5db334aba78b08a933ad84fbb) that allows Nightfall,
through Meteor, to directly tell Vibepollo to show or hide the host PC's
cursor in the stream.

This port is not affiliated with or endorsed by Valve. Steam, SteamVR and
Steam Frame are trademarks of Valve Corporation.
