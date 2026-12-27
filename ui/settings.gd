class_name Settings
## Ayarlar ve ilerleme. Tek kayıt dosyası: user://cliffworks.cfg
static var path := "user://cliffworks.cfg"

static var lang := "en"
static var music := 0.7
static var sound := 0.9
static var vibrate := true
static var perf := false
static var last := 0            # en son açılan sipariş
static var stars := {}          # sipariş kimliği -> 0..3


static func load_all() -> void:
	var c := ConfigFile.new()
	c.load(path)   # dosya yoksa varsayılanlar kalır
	lang = c.get_value("ayar", "lang", "en")
	music = clampf(c.get_value("ayar", "music", 0.7), 0, 1)
	sound = clampf(c.get_value("ayar", "sound", 0.9), 0, 1)
	vibrate = c.get_value("ayar", "vibrate", true)
	perf = c.get_value("ayar", "perf", false)
	last = clampi(c.get_value("ilerleme", "last", 0), 0, Levels.ALL.size() - 1)
	stars = c.get_value("ilerleme", "stars", {})
	TranslationServer.set_locale(lang)


static func save() -> void:
	var c := ConfigFile.new()
	c.set_value("ayar", "lang", lang)
	c.set_value("ayar", "music", music)
	c.set_value("ayar", "sound", sound)
	c.set_value("ayar", "vibrate", vibrate)
	c.set_value("ayar", "perf", perf)
	c.set_value("ilerleme", "last", last)
	c.set_value("ilerleme", "stars", stars)
	c.save(path)


## Bir sipariş, öncekiler bitince açılır. Deneme sürümünde hepsi açıktır.
static func unlocked(i: int) -> bool:
	return BuildInfo.ALL_OPEN or i == 0 or stars.has(Levels.ALL[i - 1].id)
