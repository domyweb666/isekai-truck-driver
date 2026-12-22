extends SceneTree
## 檢查程式字串裡的每個字，內建字型都畫得出來。缺字就以錯誤碼 1 結束。
## 用法：G --headless --path . -s tools/check_font.gd

var _missing := {}
var _count := 0


func _init() -> void:
	var font := load(ProjectSettings.get_setting("gui/theme/custom_font")) as Font
	if font == null:
		print("FONTCHECK 載入字型失敗")
		quit(1)
		return
	for f: Font in [font.base_font] + font.fallbacks:
		if (f as FontFile).allow_system_fallback:
			print("FONTCHECK %s 還開著系統字型代打" % f.resource_path)
			quit(1)
			return
	_scan("res://", font)
	print("FONTCHECK chars=%d missing=%s" % [_count, _missing])
	quit(1 if _count == 0 or not _missing.is_empty() else 0)


func _scan(dir: String, font: Font) -> void:
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d != "build":
			_scan(dir.path_join(d), font)
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() != "gd":
			continue
		for c in FileAccess.get_file_as_string(dir.path_join(f)):
			if c.unicode_at(0) > 32:
				_count += 1
				if not font.has_char(c.unicode_at(0)):
					_missing[c] = f
