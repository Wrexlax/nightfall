# Measurements

Everything here was logged on one headset and one PC (an RTX 5090), with this
port's test builds from December 2026.
The [README](../README.md) has the short version.

## Frame rate

Every Steam Frame is the same headset, so what the headset can hold should
be the same for you. What your PC and your Wi-Fi can send is the part that
differs. All of these were 1080p streams (1920x1080). The frame rate is what
the headset showed, second by second:

|Stream|3D made by|Average|Seconds within 5% of full rate|
|-|-|-|-|
|72 fps|Meteor|71.9|99.6%|
|72 fps|the headset|72.0|99.9%|
|90 fps|Meteor|90.0|100%|
|120 fps|Meteor|119.9|99.8%|
|144 fps|Meteor|143.7|99.8%|
|144 fps|off|143.7|100%|

* Passthrough was off in all of these.
* Nightfall starts at **72 fps**, the lightest on the battery and the
coolest. **FPS** is on the Stream tab.
* For **144**, use a 1080p stream. Larger streams, up to 4K, may work but
need more testing. With AI 3D on, 4K is sent as 1440p (2560x1440) unless 3D
Mode is Standard.
* Now and then a launch at 144 Hz shows every frame twice (see [Known limits](KNOWN-LIMITS.md)); two such launches are left out of the table.
* If the picture turns choppy all at once, SteamVR has probably halved the
rate because the headset fell behind: lower FPS or Resolution one step,
or, if the headset is making the 3D, choose a lighter model.

## Stream Connection

Measured on 1080p streams with the headset in one place, while Wi-Fi and the
adapter were both working. With Multi-Link, about 1 frame was lost every 13
minutes.

Out of about 19 million packets, more than 99% arrived over both connections.
The adapter's copy came first for about 87% of them. When one connection lost a
packet, the other nearly always had it.

## Heat

* **If the headset runs hot:** let Meteor make the 3D, lower the FPS,
turn Passthrough off, lower the stream's resolution, or use the Black
background.
* Hz Cap on Auto (AI 3D tab) runs a headset model at up to about 80% of
what it can manage, and about half while the headset is slowing that
model's chip to cool it. Meteor's depth is not affected.
* Backgrounds other than Black cost more at high refresh rates, so with
Background Safeguard on (as it comes) landscape backgrounds such as Artemis
show as black at 120 and 144 Hz.

## Battery

Measured unplugged, from the headset's own battery readings:

|What was running|Battery power|
|-|-|
|72 Hz (as it comes), 3D from Meteor|12.9 W|
|72 Hz, 3D on the graphics chip, Light 256|13.0 W|
|72 Hz, 3D on the graphics chip, Balanced 384|14.8 W|
|72 Hz, 3D on the graphics chip, Detail 512|14.8 W|
|72 Hz, 3D on the graphics chip, Fine 672|15.4 W|
|144 Hz, 3D off|15.2 W|
|144 Hz, 3D from Meteor|18.2 W|

All with the Black background and Passthrough off. The PC sent about 25 to 50
new frames a second, as it does for video and desktop work; a fast game would
draw more.

At these rates, a full battery lasts roughly 1 to 1½ hours, depending on your
settings.

## Wi-Fi power saving

One run of about 10 minutes each way: battery power was within 0.1 W with power
saving on or off, so no saving was seen.
