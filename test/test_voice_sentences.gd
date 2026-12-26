extends SceneTree

# Voice commands and ordinary sentences. In English and the 20 languages of
# the menu: every button in the menu can be set to each of its choices by its
# name, also when the speech model gets a letter wrong or writes a number as
# a word; and a sentence that only begins with a button's name, or holds a
# command, is left to be typed.

const EXTRA := ["Quality", "3D Mode", "Runs On", "Curved Filter", "Flat Screen", "Monitors", "Virtual", "Grid Mode", "Browser Res"]

## Ends of sentences that follow a button's name, and starts that come
## before one, by language.
const AROUND := {
	"en": [["is really good", "looks strange today", "was my idea"], ["i think", "tell me about"]],
	"de": [["ist wirklich gut", "sieht heute komisch aus", "war meine idee"], ["ich glaube", "erzähl mir von"]],
	"nl": [["is echt goed", "ziet er vandaag raar uit", "was mijn idee"], ["ik denk", "vertel me over"]],
	"af": [["is regtig goed", "lyk vandag vreemd", "was my idee"], ["ek dink", "vertel my van"]],
	"sv": [["är riktigt bra", "ser konstigt ut idag", "var min idé"], ["jag tror", "berätta om"]],
	"da": [["er virkelig godt", "ser mærkeligt ud i dag", "var min idé"], ["jeg tror", "fortæl mig om"]],
	"nb": [["er virkelig bra", "ser rart ut i dag", "var min idé"], ["jeg tror", "fortell meg om"]],
	"fi": [["on todella hyvä", "näyttää oudolta tänään", "oli minun ideani"], ["luulen", "kerro minulle"]],
	"fr": [["est vraiment bien", "a l'air bizarre aujourd'hui", "était mon idée"], ["je crois", "parle-moi de"]],
	"es": [["es muy bueno", "se ve raro hoy", "fue idea mía"], ["creo que", "háblame de"]],
	"it": [["è davvero buono", "sembra strano oggi", "era una mia idea"], ["penso che", "parlami di"]],
	"pt_BR": [["é muito bom", "parece estranho hoje", "foi ideia minha"], ["eu acho que", "me fale sobre"]],
	"pl": [["jest naprawdę dobre", "wygląda dziś dziwnie", "to był mój pomysł"], ["myślę że", "opowiedz mi o"]],
	"cs": [["je opravdu dobré", "dnes vypadá divně", "byl můj nápad"], ["myslím že", "řekni mi o"]],
	"ru": [["это действительно хорошо", "сегодня выглядит странно", "было моей идеей"], ["я думаю", "расскажи мне про"]],
	"uk": [["це справді добре", "сьогодні виглядає дивно", "було моєю ідеєю"], ["я думаю", "розкажи мені про"]],
	"tr": [["gerçekten iyi", "bugün garip görünüyor", "benim fikrimdi"], ["bence", "bana anlat"]],
	"ja": [["は本当にいいですね", "が今日は変に見える", "は私の考えでした"], ["私は思う", "教えて"]],
	"ko": [["정말 좋아요", "오늘 이상해 보여요", "내 생각이었어"], ["내 생각에는", "말해 줘"]],
	"zh_CN": [["真的很好", "今天看起来很奇怪", "是我的主意"], ["我觉得", "告诉我关于"]],
	"zh_TW": [["真的很好", "今天看起來很奇怪", "是我的主意"], ["我覺得", "告訴我關於"]],
}

## Sentences with words of commands and choices in them, to be typed.
const SENTENCES := {
	"en": ["beam me up", "beam me up scotty", "background noise is loud", "glow in the dark", "curve ball", "volume two is out",
		"color me surprised", "resolution looks great", "cursor is stuck", "tracking number please", "she has a blue background",
		"i like the black background", "the microphone is off", "set the background to something nice", "monitor lizards",
		"load the dishwasher", "language barrier", "hide the screens from the kids", "show screens like that to nobody", "find a stronger coffee",
		"at launch we celebrate", "quality time together", "emulate the console", "virtual meeting tomorrow", "i will pause the music later",
		"pasta", "taste", "we should find a stronger node next week", "the pc cursor is hidden again", "maximize your chances",
		"full screen tests take long", "home is where the heart is", "next track meet is on sunday", "stats are due", "frame rate is low"],
	"de": ["der hintergrund ist zu laut", "die lautstärke zwei mal prüfen", "ich mag die farbe blau sehr", "die bildschirme sind alle neu", "wir sollten den knoten später suchen",
		"mach bitte morgen das fenster zu", "der mauszeiger ist schon wieder weg", "pause machen wir um zwölf", "die sprache ist schwer", "meine helligkeit ist besser als deine"],
	"nl": ["de achtergrond is te luid", "ik vind de kleur blauw mooi", "de schermen zijn allemaal nieuw", "we zoeken later een beter knooppunt", "de taal is moeilijk", "om twaalf uur is er pauze"],
	"af": ["die agtergrond is te hard", "ek hou van die kleur blou", "die skerms is almal nuut", "die taal is moeilik", "ons soek later weer"],
	"sv": ["bakgrunden är för högljudd", "jag gillar färgen blå", "skärmarna är alla nya", "språket är svårt", "vi tar en paus klockan tolv"],
	"da": ["baggrunden er for høj", "jeg kan godt lide farven blå", "skærmene er alle nye", "sproget er svært", "vi holder pause klokken tolv"],
	"nb": ["bakgrunnen er for høy", "jeg liker fargen blå", "skjermene er alle nye", "språket er vanskelig", "vi tar pause klokken tolv"],
	"fi": ["tausta on liian kova", "pidän sinisestä väristä", "näytöt ovat kaikki uusia", "kieli on vaikea", "pidämme tauon kello kaksitoista"],
	"fr": ["le fond est trop bruyant", "j'aime la couleur bleue", "les écrans sont tous neufs", "la langue est difficile", "on fait une pause à midi", "le volume deux est sorti hier"],
	"es": ["el fondo es demasiado ruidoso", "me gusta el color azul", "las pantallas son todas nuevas", "el idioma es difícil", "hacemos una pausa a las doce", "el volumen dos salió ayer"],
	"it": ["lo sfondo è troppo rumoroso", "mi piace il colore blu", "gli schermi sono tutti nuovi", "la lingua è difficile", "facciamo una pausa alle dodici"],
	"pt_BR": ["o fundo é barulhento demais", "eu gosto da cor azul", "as telas são todas novas", "o idioma é difícil", "fazemos uma pausa ao meio dia"],
	"pl": ["tło jest za głośne", "lubię kolor niebieski", "ekrany są wszystkie nowe", "język jest trudny", "robimy przerwę o dwunastej"],
	"cs": ["pozadí je moc hlasité", "mám rád modrou barvu", "obrazovky jsou všechny nové", "jazyk je těžký", "dáme si pauzu ve dvanáct"],
	"ru": ["фон слишком громкий", "мне нравится синий цвет", "экраны все новые", "язык очень трудный", "сделаем паузу в двенадцать"],
	"uk": ["фон занадто гучний", "мені подобається синій колір", "екрани всі нові", "мова дуже важка", "зробимо паузу о дванадцятій"],
	"tr": ["arka plan çok gürültülü", "mavi rengi severim", "ekranların hepsi yeni", "dil çok zor", "saat on ikide ara veriyoruz"],
	"ja": ["背景の音がうるさいです", "青い色が好きです", "画面は全部新しいです", "言語は難しいです", "十二時に休憩します", "メニューの料理はおいしい"],
	"ko": ["배경 소리가 너무 커요", "나는 파란색을 좋아해요", "화면이 모두 새것이에요", "언어가 어려워요", "열두 시에 쉬어요"],
	"zh_CN": ["背景声音太大了", "我喜欢蓝色", "屏幕都是新的", "语言很难学", "我们十二点休息", "菜单上的菜很好吃"],
	"zh_TW": ["背景聲音太大了", "我喜歡藍色", "螢幕都是新的", "語言很難學", "我們十二點休息", "菜單上的菜很好吃"],
}

class FakeUI extends RefCounted:
	var pressed := 0
	var choices := {}  # label -> its choices
	func press_option(b: Button) -> void:
		pressed += 1
		var all: Array = choices[b.get_meta(&"nightfall_option_label")]
		if not all.is_empty():
			var at := (int(b.get_meta(&"at", 0)) + 1) % all.size()
			b.set_meta(&"at", at)
			b.set_meta(&"nightfall_option_value", all[at])

class Menu extends VoiceMenu:
	var list := []
	var given := {}  # label -> choices, once they are known
	func entries() -> Array:
		return list
	func choices_of(label: String) -> Array:
		return given[label] if given.has(label) else super(label)

var _problems: Array[String] = []
var _tried := 0
var _ui := FakeUI.new()
var _menu: Menu
var _pack := {}
var _real := {}  # label -> what choices_of() gives

## A clip, the way VoiceTyping looks at it. "" when it would be typed.
func _say(text: String) -> String:
	var as_command := VoicePacks.to_english(text, _pack, _menu.vocabulary()) if not _pack.is_empty() else text
	var command := VoiceCommands.match_command(as_command, false)
	if not command.is_empty():
		return "command " + command["id"]
	return _menu.run(as_command, false)

func _problem(text: String) -> void:
	_problems.append("%s: %s" % [Localization.current(), text])

func _initialize() -> void:
	await process_frame
	MenuSchema._IS_FRAME = true
	Localization.load_translations()
	var main = load("res://main.gd").new()
	main.device_is_steam_frame = true
	main.settings_controller = SettingsController.new(main)
	_menu = Menu.new(main)
	main.ui_controller = null
	# Every button of the menu, with its choices.
	var labels: Array = []
	for tab in MenuSchema.get_tabs():
		for row in tab["rows"]:
			for option in row["options"]:
				var label: String = option["label"]
				if label in VoiceMenu.SKIP or label in labels or option.get("slider", false):
					continue
				labels.append(label)
				var choices: Array = _menu.choices_of(label)
				var value: String = option["value"]
				_real[label] = choices
				if choices.is_empty() and value not in ["", "On", "Off"]:
					_problem("%s (%s) has more than On and Off, and no list of choices" % [label, value])
				_ui.choices[label] = choices if not choices.is_empty() else (["Off", "On"] if value != "" else [])
	for label in EXTRA:
		if label in labels:
			continue
		labels.append(label)
		_real[label] = _menu.choices_of(label)
		_ui.choices[label] = _menu.choices_of(label) if label != "Grid Mode" else ["Off", "On"]
		if _ui.choices[label].is_empty():
			_problem("%s has no list of choices" % label)
	var fake := FakeMain.new()
	fake.ui_controller = _ui
	fake.settings_controller = null
	# (A list can hold a value twice; the button shows each once.)
	for label in _ui.choices:
		var once: Array = []
		for choice in _ui.choices[label]:
			if choice not in once:
				once.append(choice)
		_ui.choices[label] = once
	# ("-- de fr" after the command line picks the languages. On its own only
	# two, since each takes some seconds.)
	var only := OS.get_cmdline_user_args()
	if only.is_empty():
		only = ["en", "de"]
	for code in AROUND:
		if code not in only:
			continue
		Localization.apply(code)
		_pack = VoicePacks.pack(code)
		_menu.list = []
		for label in labels:
			var button := Button.new()
			button.set_meta(&"nightfall_option_label", label)
			button.set_meta(&"nightfall_option_value", "" if _ui.choices[label].is_empty() else _ui.choices[label][0])
			_menu.list.append({"button": button, "label": label, "names": VoiceMenu.names_for(label)})
		_menu.given = _real
		_menu.main = fake
		for entry in _menu.list:
			_choices(entry)
			_sentences(entry, AROUND[code])
		for sentence in SENTENCES[code]:
			_typed(sentence)
		for entry in _menu.list:
			entry["button"].free()
	Localization.apply("en")
	for line in _commands:
		print("COMMAND ", line)
	for line in _problems.slice(0, 4000):
		print("PROBLEM ", line)
	print("%d clips tried, %d problems" % [_tried, _problems.size()])
	quit(0 if _problems.is_empty() else 1)
	assert(_problems.is_empty(), "%d problems, listed above" % _problems.size())
	print("All voice_sentences tests passed")

class FakeMain extends Node:
	var ui_controller
	var settings_controller

func _typed(sentence: String) -> void:
	_tried += 1
	_ui.pressed = 0
	var did := _say(sentence.substr(0, 1).to_upper() + sentence.substr(1) + ".")
	if did != "" or _ui.pressed > 0:
		_problem("\"%s\" is a sentence, and did: %s" % [sentence, did])

func _sentences(entry: Dictionary, around: Array) -> void:
	var gap := "" if Localization.current() in ["ja", "zh_CN", "zh_TW"] else " "
	var shown := Localization.t(entry["label"])
	for end in around[0]:
		_typed(shown + gap + end)
	for start in around[1]:
		_typed(start + " " + shown)

func _latin(letter: String) -> bool:
	return letter.unicode_at(0) < 0x250

func _choices(entry: Dictionary) -> void:
	var button: Button = entry["button"]
	var label: String = entry["label"]
	var shown := Localization.t(label)
	var all: Array = _ui.choices[label]
	for choice in all:
		var said: String = Localization.t(choice)
		# (Two Latin words have a space between them in every language.)
		var gap := "" if Localization.current() in ["ja", "zh_CN", "zh_TW"] and not (_latin(shown.right(1)) and _latin(said.left(1))) else " "
		var ways := ["%s%s%s." % [shown, gap, said], ("%s %s" % [shown, said]).to_lower()]
		# (Nobody says the little word twice: "Draait op op PC".)
		if not _pack.is_empty() and not _pack["to"].is_empty() and shown.ends_with(" " + _pack["to"][0]):
			pass
		elif not _pack.is_empty() and not _pack["to"].is_empty():
			ways.append("%s %s %s." % [shown, _pack["to"][0], said])
		elif _pack.is_empty():
			ways.append("Set %s to %s." % [shown, said])
		# One letter not heard.
		if said.length() >= 6 and not RegEx.create_from_string("\\d").search(said) and not all.size() < 2 and RegEx.create_from_string("^\\p{L}+$").search(said):
			ways.append("%s %s." % [shown, said.substr(0, said.length() - 2) + said.substr(said.length() - 1)])
		# The number as a word.
		var number := RegEx.create_from_string("^(\\d+)%?$").search(said)
		if number:
			var word := ""
			if _pack.is_empty():
				word = {"30": "thirty", "60": "sixty", "72": "seventy two", "90": "ninety", "120": "one twenty", "5": "five", "10": "ten", "50": "fifty", "2": "two", "4": "four", "3": "three"}.get(number.get_string(1), "")
				if word == "one twenty":
					word = ""
			else:
				for spoken in _pack["numbers"]:
					if int(_pack["numbers"][spoken]) == int(number.get_string(1)):
						word = spoken
						break
			if word != "":
				ways.append(shown + gap + word)
		for way in ways:
			_tried += 1
			_ui.pressed = 0
			var other := (all.find(choice) + 1) % all.size()
			button.set_meta(&"at", other)
			button.set_meta(&"nightfall_option_value", all[other])
			var did := _say(way)
			var now: String = button.get_meta(&"nightfall_option_value")
			if now != choice and not did.begins_with("command "):
				_problem("%s: \"%s\" gave %s, not %s (%s)" % [label, way, now, choice, did if did != "" else "typed"])
			elif did.begins_with("command "):
				_commands[label + " " + choice + " -> " + did] = true

var _commands := {}
