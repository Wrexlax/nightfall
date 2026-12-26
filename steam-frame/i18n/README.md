# Steam Frame: draft translations

`source.json` lists 251 English strings that this port's menu added or that had
no translation: button names, titles, tooltips, notices and popups. Each entry is
`[text, kind]`; a `*` after the kind marks upstream's placeholders, a `+` the
tooltips set in code.

`drafts/<language>.json` holds the first round of drafts, 192 of them.
`source.json` has been changed and added to since, so the two no longer line up.
The drafts were merged into `locale/<language>.json` (new keys added; a key whose
value was still the English text replaced; upstream's real translations left
alone), and the four CJK font subsets were rebuilt with
`tools/i18n/build_cjk_fonts.py`.

**These are drafts written without a native speaker's review.** What was
checked: every tooltip fits the tooltip bar's two lines in a real `Label`
(1160 px bar, 24 px margins, size 24, word wrap) in all 20 languages, and every
character is in the font used. The names on the menu's tabs and the Buttons pages were
checked for fit in a simulated headset, in all 20 languages. Not checked: wording by
native speakers, and how it reads on a real Frame.

Kept in English on purpose: names (Nightfall, Meteor, SteamVR, Stream Connection,
Multi-Link, Artemis, HEVC and the like), the speech models Base and Small, the
gamepad's letters and short names (A, LB, L3, View, Start), and the keyboard's keys
(Enter, Alt+Tab, F1). Voice commands have their own words in each language (see
[VOICE.md](VOICE.md)).

Notices are checked for the same blanks (`%s`, `%d`) in the same order and for
four lines at most in the notice panel (`test/test_frame_8b.gd`).

The app reads `locale/<language>.json`, which has the current texts.

Still in English: the replies to some voice commands ("... isn't available right now"),
and parts of the status line and of a few connection errors.
