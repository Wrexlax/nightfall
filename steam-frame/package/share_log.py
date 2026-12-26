#!/usr/bin/env python3
"""Makes a copy of a log that is fit to send to someone else.

Nightfall's own logs stay as they are on the headset (they are for finding
faults, and nobody else reads them there). The copy in
~/Downloads/Nightfall-logs/ is the one that gets attached to messages and
posted on forums, so that copy is made through this cleaner:

  network addresses     192.168.1.50 -> x.x.x.50 (the last number stays, so two
                        machines can still be told apart); IPv6 and hardware
                        (MAC) addresses are replaced whole
  device and pairing    the ids the headset and a PC give each other, session
  ids, keys, PINs       keys, pairing PINs, certificates
  names                 a PC's name, a Wi-Fi network's name, Bluetooth and
                        audio device names, the headset's host name, the home
                        folder's user name, e-mail addresses, Steam account
                        numbers

Names and hardware addresses become short tags (<wifi-3fa2>, <pc-91c0>,
<dev-07be>, <host-5d1e>, <user-c4a8>, <mac-2b19>): the same name gives the
same tag in every log from this headset, so two networks or two PCs can still
be told apart, but the name itself can't be read back. The tags come from a
random salt kept on the headset (~/.local/share/NightfallFrame/log-tag-salt),
so the same name on someone else's headset gets a different tag.

  share_log.py follow <log> <copy>   run beside Nightfall: every 20 seconds the
                                     log's new lines are cleaned and added to
                                     the copy; a last time when told to stop
  share_log.py clean <in> <out>      clean one file once ("-" for stdin/stdout)

Works on bytes, a line at a time: a log can hold anything.
"""
import hashlib
import os
import re
import signal
import sys
import time

FOLLOW_SECONDS = 20
HEADER = (b"# Cleaned for sharing: network addresses, device ids, keys and names are masked.\n"
          b"# The untouched log stays on the headset (WHERE-THINGS-ARE.txt says where).\n")

_VALUE = rb"""('[^'\n]*'|"[^"\n]*"|[^\s&,;)\]}'"]+)"""
_SEP = rb"""((?:\\?["'])?\s*[=:]\s*)"""

# Each rule: what it finds, and what goes in its place.
_ID = re.compile(rb"(?i)\b((?:server_?)?unique_?id|uuid|rikey(?:id)?|client_?id|device_?id|session_?id)\b" + _SEP + _VALUE)
_SECRET = re.compile(rb"(?i)\b(pin|password|passwd|secret|token|api_?key|auth(?:orization)?)\b" + _SEP + _VALUE)
_NAME = re.compile(rb"(?i)\b(friendly(?:_?name)?|host_?name|computer_?name|pc_?name|user_?name|account_?name|persona_?name|ssid)\b" + _SEP + _VALUE)
_SERIAL = re.compile(rb"(?i)\b(serial(?:_?number| number)?)\b" + _SEP + _VALUE)
# Hardware addresses: AA:BB:..., AA-BB-..., and AA_BB_... (how PipeWire and
# BlueZ write a Bluetooth address inside names like bluez_output.AA_BB_...).
_MAC = re.compile(rb"(?<![0-9A-Fa-f:])[0-9A-Fa-f]{2}([:_-])(?:[0-9A-Fa-f]{2}\1){4}[0-9A-Fa-f]{2}(?![0-9A-Fa-f:])")
# Names of audio and Bluetooth devices (headphones are often named after their owner).
_DEVICE_NAME = re.compile(rb"(?i)((?:\b(?:node|device)\.(?:description|nick|alias)|\bapi\.bluez5\.alias|\bbluez5?\.alias|\balias)\b)" + _SEP + _VALUE)
_IPV6 = re.compile(rb"(?i)\bfe80:[0-9a-f:]*(?:%[\w.-]+)?|\[[0-9a-f]{0,4}(?::[0-9a-f]{0,4}){2,7}(?:%[\w.-]+)?\]")
# Four numbers with dots, and not part of a longer run of them.
_IPV4 = re.compile(rb"(?<!\d)(?<!\d\.)(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(?!\d|\.\d|-\d)")
_EMAIL = re.compile(rb"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z0-9.-]+")
_STEAM_ID = re.compile(rb"\b7656119\d{10}\b|(?<=\[U:1:)\d+(?=\])")
_HOME_USER = re.compile(rb"(/home/|/Users/|[A-Za-z]:\\Users\\)[^/\\\s\"']+")
# Steam's own logs (collect-steamos-logs.sh) name other devices on the
# network by their Steam name and a long number:
# "... from client 1234567890123456789 (EXAMPLE-PC): ...".
_STEAM_PEER = re.compile(rb"(?i)\b(client|device|machine) (\d{9,})(?: \([^)\n]{1,64}\))?")
# Wi-Fi networks as NetworkManager and wpa_supplicant name them in the
# SteamOS journal: "starting connection 'Home 5G'", "SSID 'Home 5G'".
_QUOTED_NETWORK = re.compile(rb"""(?i)\b(connection|access point|policy: set|ssid|ssid' value|network|connected to|connecting to|disconnected from)( +['"])([^'"\n]{1,64})(['"])""")
# NetworkManager's audit lines: 'audit: op="connection-activate" uuid=... name="Home 5G" ...'.
_AUDIT_NAME = re.compile(rb"""(?i)(\baudit: op=.*? name=)("[^"\n]*")""")
# iwd writes the network unquoted, to the end of the line: "Connected to Home 5G".
_IWD_NETWORK = re.compile(rb"(?i)\b(connected to|connecting to|disconnected from|roaming to) (?!<)(\S.{0,63}?)\s*$")
# systemd-hostnamed: "Hostname set to <frame> (static)", "Changed static host name to 'frame'".
_HOSTNAME_SET = re.compile(rb"""(?i)\b(hostname set to|host name to|hostname to)( +[<'"]?)([^>'"\s]{1,64})""")
# BlueZ: "Device AA:BB:CC:DD:EE:FF (Sample Buds)"; the kernel: "input: Sample Buds (AVRCP) as /devices/virtual/...".
_BT_DEVICE = re.compile(rb"(?i)\b(device [0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5} \()([^)\n]{1,64})(\))")
_VIRTUAL_INPUT = re.compile(rb"(\binput: )(.{1,80}?)( as /devices/virtual/)")
# Bluetooth device names on BlueZ lines ("Name: Sample Buds").
_BT_NAME = re.compile(rb"(?i)(?<![.\w])(name|alias)\b(\s*[=:]\s*)(\S.*?)\s*$")
_NAME_KIND = {b"ssid": b"wifi", b"user_name": b"user", b"username": b"user", b"account_name": b"user",
              b"accountname": b"user", b"persona_name": b"user", b"personaname": b"user"}
SALT_FILE = os.path.join(".local", "share", "NightfallFrame", "log-tag-salt")
_CERT_BEGIN = re.compile(rb"-----BEGIN [A-Z ]+-----")
_CERT_END = re.compile(rb"-----END [A-Z ]+-----")


def _ipv4(match):
    parts = [int(p) for p in match.groups()]
    if any(p > 255 for p in parts):
        return match.group(0)
    # This machine itself, "any address" and "everyone": no one's address.
    if parts[0] == 127 or parts == [0, 0, 0, 0] or parts == [255, 255, 255, 255]:
        return match.group(0)
    # A version number that happens to have four parts.
    before = match.string[max(0, match.start() - 24):match.start()].lower()
    if b"version" in before or before.rstrip().endswith((b"v", b"ver")):
        return match.group(0)
    return b"x.x.x." + match.group(4)


def _ipv6(match):
    text = match.group(0)
    # "[12:34:56]" is a time of day: an address in brackets has letters or "::".
    if text.startswith(b"[") and b"::" not in text and not re.search(rb"(?i)[a-f]", text):
        return text
    return b"<ipv6-address>"


def _salt(home):
    """This headset's random salt for the tags, made on first use."""
    path = os.path.join(home, SALT_FILE)
    try:
        with open(path, "rb") as f:
            salt = f.read()
        if len(salt) >= 16:
            return salt
    except OSError:
        pass
    salt = os.urandom(16)
    try:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "wb") as f:
            f.write(salt)
    except OSError:
        pass  # tags then differ between runs, but names are still hidden
    return salt


def tag(salt, kind, value):
    """<kind-xxxx>: the same value always gives the same tag with this salt."""
    value = value.strip(b"'\" ")
    digest = hashlib.sha256(salt + b"\0" + kind + b"\0" + value.lower()).hexdigest()[:4]
    return b"<" + kind + b"-" + digest.encode() + b">"


class Cleaner:
    """Cleans a log a line at a time (a certificate runs over several)."""

    def __init__(self, home=None, salt=None, host_name=None):
        home = os.path.expanduser("~") if home is None else home
        self._home = home.encode() if len(home) > 1 else None
        self._in_certificate = False
        self._salt = _salt(home) if salt is None else salt
        host = os.uname().nodename if host_name is None else host_name
        host = host.encode() if host and host != "localhost" and len(host) >= 3 else None
        # The host name is often an ordinary word (the Frame's own is "frame"),
        # so it is tagged only where it stands as a host name: after a log
        # line's time stamp, after "@", or before ".local" and the like.
        if host:
            h = re.escape(host)
            self._host = re.compile(
                rb"(^(?:[A-Z][a-z]{2} [ \d]\d \d\d:\d\d:\d\d|\d{4}-\d\d-\d\dT[\d:.+-]+) |@)(" + h + rb")(?![\w-])"
                rb"|()(?<![\w.-])(" + h + rb")(?=\.(?:local|lan|home|localdomain)\b)")
        else:
            self._host = None

    def _tag(self, kind, value):
        return tag(self._salt, kind, value)

    def _name(self, match):
        key = match.group(1).lower()
        kind = _NAME_KIND.get(key.replace(b" ", b"_"), b"pc")
        return match.group(1) + match.group(2) + self._tag(kind, match.group(3))

    def line(self, text):
        """One line without its line end -> the cleaned line, or None to drop it."""
        if self._in_certificate:
            if _CERT_END.search(text):
                self._in_certificate = False
            return None
        begin = _CERT_BEGIN.search(text)
        if begin:
            end = _CERT_END.search(text, begin.end())
            if not end:
                self._in_certificate = True
                return text[:begin.start()] + b"<certificate or key removed>"
            text = text[:begin.start()] + b"<certificate or key removed>" + text[end.end():]
        if self._home:
            text = text.replace(self._home, b"~")
        text = _HOME_USER.sub(rb"\1<user>", text)
        text = _ID.sub(rb"\1\2<id>", text)
        text = _SECRET.sub(rb"\1\2<removed>", text)
        text = _NAME.sub(self._name, text)
        text = _SERIAL.sub(rb"\1\2<serial>", text)
        text = _DEVICE_NAME.sub(lambda m: m.group(1) + m.group(2) + self._tag(b"dev", m.group(3)), text)
        text = _QUOTED_NETWORK.sub(lambda m: m.group(1) + m.group(2)[:-1] + self._tag(b"wifi", m.group(3)), text)
        text = _AUDIT_NAME.sub(lambda m: m.group(1) + self._tag(b"wifi", m.group(2)), text)
        if b"iwd" in text:
            text = _IWD_NETWORK.sub(lambda m: m.group(1) + b" " + self._tag(b"wifi", m.group(2)), text)
        text = _HOSTNAME_SET.sub(lambda m: m.group(1) + m.group(2) + self._tag(b"host", m.group(3)), text)
        text = _BT_DEVICE.sub(lambda m: m.group(1) + self._tag(b"dev", m.group(2)) + m.group(3), text)
        text = _VIRTUAL_INPUT.sub(lambda m: m.group(1) + self._tag(b"dev", m.group(2)) + m.group(3), text)
        if b"blue" in text.lower():
            text = _BT_NAME.sub(lambda m: m.group(1) + m.group(2) + self._tag(b"dev", m.group(3)), text)
        text = _MAC.sub(lambda m: self._tag(b"mac", m.group(0).replace(b"_", b":").replace(b"-", b":")), text)
        if self._host:
            text = self._host.sub(lambda m: (m.group(1) or m.group(3) or b"") + self._tag(b"host", m.group(2) or m.group(4)), text)
        text = _IPV6.sub(_ipv6, text)
        text = _IPV4.sub(_ipv4, text)
        text = _EMAIL.sub(b"<e-mail>", text)
        text = _STEAM_ID.sub(b"<steam-id>", text)
        # The same number often follows once more on the line.
        for number in {match.group(2) for match in _STEAM_PEER.finditer(text)}:
            text = _STEAM_PEER.sub(self._peer, text).replace(number, b"<id>")
        return text

    def _peer(self, match):
        name = match.group(0)[len(match.group(1)) + 1 + len(match.group(2)):]
        name = name.strip()[1:-1] if name.strip() else b""
        return match.group(1) + b" <id>" + ((b" (" + self._tag(b"pc", name) + b")") if name else b"")

    def lines(self, data):
        """Whole lines (each ending in a line break) -> their cleaned bytes."""
        out = []
        for raw in data.split(b"\n")[:-1]:
            cleaned = self.line(raw)
            if cleaned is not None:
                out.append(cleaned)
        return b"\n".join(out) + (b"\n" if out else b"")


def clean_file(source, target):
    cleaner = Cleaner()
    data = sys.stdin.buffer.read() if source == "-" else open(source, "rb").read()
    if not data.endswith(b"\n"):
        data += b"\n"
    out = HEADER + cleaner.lines(data)
    if target == "-":
        sys.stdout.buffer.write(out)
    else:
        with open(target, "wb") as f:
            f.write(out)


def follow(source, targets, seconds=FOLLOW_SECONDS):
    """Keeps each of `targets` as the cleaned copy of the growing `source` until
    told to stop, or until the launcher that started it is gone (a run
    ended from outside left this copying on, and the next run's copier wrote
    into the same file)."""
    if isinstance(targets, str):
        targets = [targets]
    parent = os.getppid()
    stop = {"now": False}

    def _stop(*_):
        stop["now"] = True
    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)

    cleaner = Cleaner()
    for target in targets:
        with open(target, "wb") as f:
            f.write(HEADER)
    offset = 0
    rest = b""   # the part of a line that has been read before its end arrived

    def add(final=False):
        nonlocal offset, rest
        try:
            with open(source, "rb") as f:
                f.seek(offset)
                data = f.read()
        except OSError:
            return
        offset += len(data)
        data = rest + data
        cut = data.rfind(b"\n") + 1
        whole, rest = data[:cut], data[cut:]
        if final and rest:
            whole, rest = whole + rest + b"\n", b""
        if whole:
            # Opened only for the write: an upload can't take a file that
            # something still has open.
            cleaned = cleaner.lines(whole)
            for target in targets:
                try:
                    with open(target, "ab") as f:
                        f.write(cleaned)
                except OSError:
                    pass

    waited = 0.0
    while not stop["now"]:
        time.sleep(0.5)
        if os.getppid() != parent:
            break
        waited += 0.5
        if waited >= seconds:
            waited = 0.0
            add()
    add(final=True)


def main(argv):
    if len(argv) >= 4 and argv[1] == "follow":
        follow(argv[2], argv[3:])
    elif len(argv) == 4 and argv[1] == "clean":
        clean_file(argv[2], argv[3])
    else:
        sys.stderr.write(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
