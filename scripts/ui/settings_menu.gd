extends Control
## Graphics, display, audio, and mouse sensitivity Settings Menu UI.

const MODE_SELECT_PATH := "res://scenes/ui/mode_select.tscn"

@onready var quality_option: OptionButton = %QualityOption
@onready var resolution_option: OptionButton = %ResolutionOption
@onready var fullscreen_check: CheckBox = %FullscreenCheck
@onready var vsync_check: CheckBox = %VsyncCheck
@onready var shadows_check: CheckBox = %ShadowsCheck
@onready var glow_check: CheckBox = %GlowCheck
@onready var ambient_check: CheckBox = %AmbientCheck

@onready var master_lbl: Label = %MasterLbl
@onready var master_slider: HSlider = %MasterSlider
@onready var music_lbl: Label = %MusicLbl
@onready var music_slider: HSlider = %MusicSlider
@onready var sfx_lbl: Label = %SfxLbl
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sens_lbl: Label = %SensLbl
@onready var sens_slider: HSlider = %SensSlider

@onready var status_label: Label = %StatusLabel
@onready var back_btn: Button = %BackButton
@onready var reset_btn: Button = %ResetButton
@onready var apply_btn: Button = %ApplyButton

var _current: Dictionary = {}


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	for qname in SettingsManager.QUALITY_NAMES:
		quality_option.add_item(qname)
	for res in SettingsManager.RESOLUTIONS:
		resolution_option.add_item("%d x %d" % [res.x, res.y])

	_current = SettingsManager.load_settings()
	_sync_ui_from_data()
	UISfx.wire_tree(self, get_tree())

	quality_option.item_selected.connect(_on_quality_selected)
	master_slider.value_changed.connect(func(_v: float): _refresh_slider_labels())
	music_slider.value_changed.connect(func(_v: float): _refresh_slider_labels())
	sfx_slider.value_changed.connect(func(_v: float): _refresh_slider_labels())
	sens_slider.value_changed.connect(func(_v: float): _refresh_slider_labels())

	apply_btn.pressed.connect(_on_apply_pressed)
	reset_btn.pressed.connect(_on_reset_pressed)
	back_btn.pressed.connect(_on_back_pressed)


func _on_quality_selected(idx: int) -> void:
	_current = SettingsManager.apply_preset(_current, idx)
	shadows_check.button_pressed = bool(_current["shadows_enabled"])
	glow_check.button_pressed = bool(_current["glow_enabled"])
	ambient_check.button_pressed = bool(_current["ambient_effects_enabled"])
	status_label.text = "Preset '%s' selected — press APPLY & SAVE to commit." % SettingsManager.QUALITY_NAMES[clampi(idx, 0, 2)]


func _sync_ui_from_data() -> void:
	quality_option.select(clampi(int(_current["graphics_quality"]), 0, 2))
	resolution_option.select(clampi(int(_current["resolution_index"]), 0, SettingsManager.RESOLUTIONS.size() - 1))
	fullscreen_check.button_pressed = bool(_current["fullscreen"])
	vsync_check.button_pressed = bool(_current["vsync"])
	shadows_check.button_pressed = bool(_current["shadows_enabled"])
	glow_check.button_pressed = bool(_current["glow_enabled"])
	ambient_check.button_pressed = bool(_current["ambient_effects_enabled"])
	master_slider.value = float(_current["master_volume"])
	music_slider.value = float(_current["music_volume"])
	sfx_slider.value = float(_current["sfx_volume"])
	sens_slider.value = float(_current["mouse_sensitivity"])
	_refresh_slider_labels()


func _refresh_slider_labels() -> void:
	master_lbl.text = "Master Volume (%d%%)" % int(round(master_slider.value * 100.0))
	music_lbl.text = "Ambience / Music Volume (%d%%)" % int(round(music_slider.value * 100.0))
	sfx_lbl.text = "SFX Volume (%d%%)" % int(round(sfx_slider.value * 100.0))
	sens_lbl.text = "Mouse Sensitivity (%.1fx)" % sens_slider.value


func _read_ui_to_data() -> Dictionary:
	return {
		"graphics_quality": quality_option.selected,
		"resolution_index": resolution_option.selected,
		"fullscreen": fullscreen_check.button_pressed,
		"vsync": vsync_check.button_pressed,
		"shadows_enabled": shadows_check.button_pressed,
		"glow_enabled": glow_check.button_pressed,
		"ambient_effects_enabled": ambient_check.button_pressed,
		"master_volume": master_slider.value,
		"music_volume": music_slider.value,
		"sfx_volume": sfx_slider.value,
		"mouse_sensitivity": sens_slider.value,
	}


func apply_and_save() -> Dictionary:
	_current = _read_ui_to_data()
	SettingsManager.save_settings(_current)
	SettingsManager.apply_to_engine(get_tree(), _current)
	status_label.text = "Settings saved and applied cleanly."
	return _current


func _on_apply_pressed() -> void:
	apply_and_save()


func _on_reset_pressed() -> void:
	_current = SettingsManager.get_defaults()
	_sync_ui_from_data()
	SettingsManager.save_settings(_current)
	SettingsManager.apply_to_engine(get_tree(), _current)
	status_label.text = "Reset to recommended Intel UHD 620 defaults."


func _on_back_pressed() -> void:
	var target: String = GameModeConfig.get_return_scene(MODE_SELECT_PATH)
	if ResourceLoader.exists(target):
		get_tree().change_scene_to_file(target)
	elif ResourceLoader.exists(MODE_SELECT_PATH):
		get_tree().change_scene_to_file(MODE_SELECT_PATH)
	else:
		get_tree().change_scene_to_file("res://scenes/ui/character_select.tscn")
