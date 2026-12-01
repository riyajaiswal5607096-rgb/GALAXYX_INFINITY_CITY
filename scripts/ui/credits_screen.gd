class_name CreditsScreen
extends Control
## Credits, Attribution & Technology Showcase for GALAXYX: INFINITY CITY.

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

@onready var back_btn: Button = %BackMainBtn


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	UISfx.wire_tree(self, get_tree())
	if back_btn:
		back_btn.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU_SCENE))
		back_btn.grab_focus()
