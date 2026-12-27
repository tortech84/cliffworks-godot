# Cliffworks deneme sürümü

Godot 4.8. Fırın Kayası'ndan 5 sipariş. Kural `core/rules.gd`, siparişler `core/levels.gd`, metinler `i18n/strings.csv` (yeni dil = yeni sütun).

- Kural ve çözülebilirlik testi: `godot --headless --path . -s tests/run.gd`
- Uçtan uca dokunma testi: `xvfb-run godot --fixed-fps 60 --path . res://tests/ui.tscn -- <klasör>` (kayıt dosyasını siler)
- APK: `tools/build_apk.sh`
