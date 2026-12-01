class_name UISfx
extends RefCounted
## Synthesizes ultra-lightweight procedural sci-fi UI click & hover PCM tones
## once and attaches them cleanly to interactive Buttons across menus.

static var _click_wav: AudioStreamWAV = null
static var _hover_wav: AudioStreamWAV = null
static var _player: AudioStreamPlayer = null


static func _ensure_streams() -> void:
	if _click_wav == null:
		_click_wav = _synth_tone(540.0, 920.0, 0.045, 0.22)
	if _hover_wav == null:
		_hover_wav = _synth_tone(780.0, 980.0, 0.022, 0.10)


static func _synth_tone(freq_a: float, freq_b: float, dur: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var freq := lerpf(freq_a, freq_b, t)
		phase += TAU * freq / float(rate)
		var env := (1.0 - t) * (1.0 - t)
		var sample := int(clampf(sin(phase) * env * amp, -1.0, 1.0) * 32767.0)
		pcm.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


static func play_click(tree: SceneTree) -> void:
	_play(tree, true)


static func play_hover(tree: SceneTree) -> void:
	_play(tree, false)


static func _play(tree: SceneTree, is_click: bool) -> void:
	if DisplayServer.get_name() == "headless" or not tree or not tree.root:
		return
	_ensure_streams()
	if not _player or not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.name = "GlobalUISfx"
		_player.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child(_player)
	var s := SettingsManager.load_settings()
	var sfx_v := clampf(float(s.get("sfx_volume", 0.85)), 0.0, 1.0)
	if sfx_v <= 0.01:
		return
	_player.volume_db = linear_to_db(sfx_v) - 8.0
	_player.stream = _click_wav if is_click else _hover_wav
	_player.play()


static func wire_tree(node: Node, tree: SceneTree) -> void:
	if node is BaseButton:
		var b := node as BaseButton
		if not b.has_meta("_ui_sfx_wired"):
			b.set_meta("_ui_sfx_wired", true)
			b.mouse_entered.connect(func(): play_hover(tree))
			b.pressed.connect(func(): play_click(tree))
	for c in node.get_children():
		wire_tree(c, tree)


static func cleanup() -> void:
	if _player and is_instance_valid(_player):
		_player.stop()
		_player.stream = null
		_player.queue_free()
	_player = null
	_click_wav = null
	_hover_wav = null
