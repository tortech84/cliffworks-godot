# Cliffworks

Godot 4.8. 1. bölüm: Fırın Kayası, 7 sipariş ve büyük iş.

- Kural `core/rules.gd`, siparişler `core/levels.gd`, metinler `i18n/strings.csv` (yeni dil = yeni sütun ve `project.godot` içindeki çeviri listesi).
- Görseller `tools/art/game_art.py` ile Blender'da (bpy 5.3) çizilir, müzik ve efektler `tools/make_audio.py` ile hesaplanır.
- Kural ve çözülebilirlik testi: `godot --headless --path . -s tests/run.gd`
- Uçtan uca dokunma testi: `xvfb-run godot --fixed-fps 60 --path . res://tests/ui.tscn -- <klasör>`
- Performans ölçümü: `godot --path . res://tests/perf.tscn -- <klasör>`, telefonda Ayarlar > Performans göstergesi
- APK ve Windows sürümü: `tools/build.sh`. Çıktı `Cliffworks-<sürüm>.apk`; sürüm `project.godot` ve `export_presets.cfg` içinde aynı olmalı.
- GitHub: `.github/workflows/surum.yml` ana dala her gönderimde derler ve APK'yı "Cliffworks <sürüm>" sayfasına koyar.
- `BuildInfo.ALL_OPEN` mağaza sürümünden önce `false` yapılmalı.

Açılış maskotu `ui/mascot.gd` Inkuation projesinden kopyalandı.
