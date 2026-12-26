Unofficial Steam Frame port of tB0nE's Nightfall

An unofficial port of Nightfall (github.com/tB0nE/nightfall) to the Steam
Frame: your PC's screen as a big virtual screen, in 2D or 3D. Nightfall
is tB0nE's work; this port adapts it to the Frame and is a separate project
from the original. Free software, GNU GPL version 3.

For non-commercial use only: the pictures of the Artemis backgrounds, because
their stars come from ESA's Hipparcos catalogue (Credit: ESA). Nightfall's code
is not affected. Details: files/licenses/NOTICE-stars.txt, or in the app under
Advanced Settings > About > Licenses.

In this folder:
- install.sh     double-click this to install or update (step 2 below)
- uninstall.sh   removes Nightfall again; it asks first
- README.txt     this file
- files          everything else; nothing in it needs opening

Install:
1. Unpack this archive (e.g. in Downloads).
2. Double-click install.sh in this folder, with Steam running, and choose
   Launch when asked. Answer its questions (the dashboard icon, the
   language you will speak, speech models, and Wi-Fi power saving; if
   SteamVR's "Pause VR when headset is idle" is on, whether to turn that
   off, because it can black out the picture while you're wearing the
   headset) and let it download. On its last page choose Done. It copies the app
   to ~/Games/NightfallFrame and adds "Nightfall (Unofficial Port)" to
   your Steam library. If double-clicking does nothing, type this in Konsole:
       bash ~/Downloads/NightfallFrame/install.sh
3. Launch "Nightfall (Unofficial Port)" from the library in the headset.

Nightfall's icon can be pinned to SteamVR's dashboard bar, if you want it.
The installer asks, and dashboard-icon.sh in ~/Games/NightfallFrame pins
or unpins it later.

On the PC you need a streaming host (Sunshine, Apollo or Vibepollo), or
Nightfall Frame Meteor, which brings its own. Meteor also makes the 3D depth on
the PC, presses media keys, and carries the stream over the Frame's wireless
adapter and Wi-Fi together (Stream Connection).

Two extras on the PC. Neither comes with Meteor's Setup, and Nightfall works
without them:
- For the headset's microphone on the PC (voice chat, Windows' own voice
  typing): install VB-CABLE from https://vb-audio.com/Cable/ and restart
  Meteor. In the program that should hear you, choose "CABLE Output" as the
  microphone. Needs Meteor. Voice typing on the headset (hold Y) needs
  neither.
- For Game Controller mode (the two controllers as a gamepad for PC games):
  install ViGEmBus, version 1.17 or newer, from
  https://github.com/nefarius/ViGEmBus/releases/latest and restart the PC.
  If gamepads already work with Sunshine or Apollo on that PC, you have it.

Pairing with your PC:
1. In Nightfall: Select Server, then Scan Network, and choose your PC in
   the list. Not in the list? Press +, enter the PC's address and choose
   Pair. Add the host's port when it isn't 47989 (192.168.1.20:49989).
   Meteor's host uses 47989 unless another host has it; then 49989. To see
   which: Meteor's menu > Game streaming host > Open host web page; the port
   to enter is one lower than the page's.
2. Nightfall shows a four-digit PIN and says what to do next.
3. With Meteor: a window on the PC asks to pair, with the same PIN. Choose
   Yes. No window? Right-click Meteor's icon by the clock > Approve pairing
   (within a minute), or Game streaming host > Pair headset... and type the
   PIN.
4. Without Meteor: open the host's web page, find PIN (Sunshine, Apollo) or
   Clients (Vibepollo), and type the PIN.
If no PIN appears or the PC never asks, the host may still know this headset:
remove it on the host's Clients page and remove the PC in Nightfall's server
list, then pair again.

What the installer downloads (voice typing):
Voice typing works on the headset itself and needs a speech model. The
installer asks which you want: both, Small only, Base only, or none (no
voice typing).
It first looks at what is already on the headset and says so, downloads only
what is missing, from whisper.cpp's model page on huggingface.co, shows how
far the download is, and checks each file before using it:
- ggml-base.en.bin, 142 MB (Speech Model: Base, quick)
- ggml-small.en.bin, 466 MB (Speech Model: Small, hears more correctly)
Voice typing and voice commands follow the language of Nightfall's menu
(Advanced Settings > Language). For another language than English the
installer fetches the multilingual models instead, the same sizes
(ggml-base.bin, ggml-small.bin): it asks which you want. The commands in
other languages are first drafts; Advanced Settings > Voice Commands lists
them in your language. To add the models for another language later (or
the English ones), or to remove them, double-click speech-models.sh in
~/Games/NightfallFrame. It asks again; choosing "No speech model" offers to
delete the installed ones.
They are kept in ~/.local/share/nightfall/whisper/ (about 610 MB together),
outside the app's folder, so reinstalling or updating doesn't download them
again. The larger one is skipped when less than 1 GB of space is free; voice
typing then uses Base. Nothing you say is sent anywhere
or saved: it is turned into text on the headset.

AI 3D (a normal picture turned into 3D):
With Nightfall Frame Meteor running on the PC, the PC makes the depth, which is the
sharper and lighter way. Without Meteor the headset makes it itself. On the
AI 3D tab, Runs On chooses where: the PC, the headset's graphics chip (the
headset's default) or its processor. Quality chooses the size of the picture
the depth is worked out from: Light 256, Balanced 384, Detail 512 (the
default) or Fine 672 (graphics chip only). Smaller uses less of the headset;
try it if the picture stutters or the headset runs warm. At 144 Hz, use
a 1080p stream, or let Meteor make the 3D.

The depth models (about 74 MB) are in ~/Games/NightfallFrame/depth_models.
If you don't use some of them (with Meteor you need none), you can delete
those files; Nightfall then offers only the choices it finds. The processor's
models are the three .tflite files. On the graphics chip, two choices share
each weights file: zipdepth_wide_512x288.ncnn.bin is Detail 512 and Fine 672,
zipdepth_edgepad_384.ncnn.bin is Light 256 and Balanced 384. Running
install.sh again, or installing an update, puts them all back.

Good to know:
- On a network you share with strangers, it's best not to stream anything
  private. The picture isn't encrypted on the local network.
- Where mesh Wi-Fi hands over between units the picture can stop for a
  second or three.
- If Steam's own menu comes up over Nightfall and its Resume does nothing
  (Steam itself crashed and restarted; seen once), exit from Nightfall's
  menu and start it again.
- Wi-Fi power saving: with it on, the headset's Wi-Fi can stop working for a
  minute or more right after a stream ends. Nightfall's launcher switches it
  off while Nightfall runs and back on when it closes, with sudo running one
  command (iw dev wlan0 set power_save off, then on). The installer asks once
  whether it may. On SteamOS sudo has no password unless you set one. If you
  did, SteamOS's own window then asks for it, and the permission is one file,
  /etc/sudoers.d/zz-nightfall-wifi-power, for just those two commands.
  Advanced Settings > Wi-Fi Power Saving changes your answer.
  Off is recommended. In one test of about 10 minutes each way, no saving
  was seen with it on.
- Other languages than English are first drafts.
- This port keeps its settings in a folder of its own, so the original
  Nightfall's Steam Frame build can be installed beside it. (Older builds of
  this port shared a folder with it. If Nightfall ever starts with settings that
  aren't yours: Advanced Settings > General > Reset Settings, twice.)

Uninstall:
Double-click uninstall.sh in ~/Games/NightfallFrame (or run it in Konsole:
bash ~/Games/NightfallFrame/uninstall.sh). It asks first, and asks
separately whether to keep the speech models and your settings in case you
install again. Removing the settings also removes your button mappings and
PC pairings. WHERE-THINGS-ARE.txt lists every place Nightfall keeps files.

Logging is off on a new install. To get a log of a problem: in Nightfall,
Advanced Settings > About > Logging > On, close Nightfall, start it again and repeat
the problem. If Nightfall doesn't get as far as its menu, make an empty file
named  logging-on  in ~/Games/NightfallFrame/ and start it again (delete the
file to go back to the menu's choice).

Source code, newer builds and where to report a problem:
https://github.com/Wrexlax/nightfall (problems: its Issues page).

Logs to send with a report:
- ~/Downloads/Nightfall-logs/nightfall-latest.log (the current or last run)
  This copy is cleaned for sharing: network addresses, device and pairing
  ids, keys and names are masked (192.168.1.50 reads x.x.x.50). It is the
  one to attach or post.
The logs below are the untouched originals. They are for your own use;
send one only to someone you'd tell your home network's addresses to:
- ~/Games/NightfallFrame/logs/ (one log per launch, newest last)
- ~/Games/nightfall-install.log (if the installer had trouble)
