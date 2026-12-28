extends Node
## SfxManager — 程式化合成音效管理器
## 使用 AudioStreamGenerator 即時合成復古台灣味音效，不依賴外部音檔，並在 Headless 模式下完全安全。

const SAMPLE_RATE := 22050.0
const POOL_SIZE := 4

signal mute_changed(is_muted: bool)

var muted: bool = false
var volume_db: float = -8.0

var _is_headless: bool = false
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_is_headless = (DisplayServer.get_name() == "headless") or OS.has_feature("headless")
	if _is_headless:
		return
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		player.volume_db = volume_db
		add_child(player)
		_players.append(player)


## 設定靜音狀態（手機／網頁版頂部列開關共用）
func set_muted(value: bool) -> void:
	if muted == value:
		return
	muted = value
	if muted:
		for player in _players:
			if is_instance_valid(player):
				player.stop()
	mute_changed.emit(muted)


## 切換靜音狀態並回傳切換後結果
func toggle_mute() -> bool:
	set_muted(not muted)
	return muted


## 取得目前是否靜音
func is_muted() -> bool:
	return muted


## 播放指定名稱的程式合成音效
## 支援：click / card_play / hit / block / heal / poison / summon / coin / upgrade / victory / defeat / bag_swallow
func play(sfx_name: String) -> void:
	if _is_headless or muted or _players.is_empty():
		return

	var samples: PackedFloat32Array = _synthesize(sfx_name)
	if samples.is_empty():
		return

	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	if not is_instance_valid(player):
		return

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	var duration := float(samples.size()) / SAMPLE_RATE
	gen.buffer_length = maxf(0.12, duration + 0.06)

	player.stop()
	player.stream = gen
	player.volume_db = volume_db
	player.play()

	var playback: AudioStreamGeneratorPlayback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return

	var frames_avail: int = playback.get_frames_available()
	if frames_avail <= 0:
		return
	var to_push: int = mini(frames_avail, samples.size())
	var frame_buf := PackedVector2Array()
	frame_buf.resize(to_push)
	for i in range(to_push):
		var v := clampf(samples[i], -0.95, 0.95)
		frame_buf[i] = Vector2(v, v)
	playback.push_buffer(frame_buf)


func _synthesize(sfx_name: String) -> PackedFloat32Array:
	match sfx_name:
		"click":
			return _gen_sweep(580.0, 880.0, 0.055, "sine", 0.35)
		"card_play":
			return _gen_card_whoosh()
		"hit":
			return _gen_hit()
		"block":
			return _gen_block()
		"heal":
			return _gen_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.065, "sine", 0.32)
		"poison":
			return _gen_poison()
		"summon":
			return _gen_arpeggio([440.0, 554.37, 659.25, 880.0], 0.06, "triangle", 0.36)
		"coin":
			return _gen_arpeggio([987.77, 1318.51], 0.085, "sine", 0.34)
		"upgrade":
			return _gen_arpeggio([523.25, 659.25, 783.99, 987.77, 1318.51], 0.058, "triangle", 0.34)
		"victory":
			# 台灣五聲音階歡樂凱旋號角（C5-D5-E5-G5-A5-C6）
			return _gen_arpeggio([523.25, 587.33, 659.25, 783.99, 880.0, 1046.5], 0.085, "triangle", 0.38)
		"defeat":
			return _gen_arpeggio([440.0, 392.0, 329.63, 261.63], 0.12, "sine", 0.34)
		"bag_swallow":
			return _gen_bag_swallow()
		_:
			return _gen_sweep(480.0, 620.0, 0.06, "sine", 0.25)


func _gen_sweep(f0: float, f1: float, dur: float, wave: String, gain: float) -> PackedFloat32Array:
	var count := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(count, 1))
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / SAMPLE_RATE
		var env := pow(1.0 - t, 1.6) * minf(1.0, t * 22.0)
		out[i] = _sample_wave(phase, wave) * env * gain
	return out


func _gen_card_whoosh() -> PackedFloat32Array:
	var dur := 0.14
	var count := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(count, 1))
		var freq := lerpf(320.0, 760.0, t)
		phase += TAU * freq / SAMPLE_RATE
		var env := sin(t * PI)
		var noise := _rng.randf_range(-1.0, 1.0) * 0.16 * (1.0 - t)
		out[i] = (sin(phase) * 0.24 + noise) * env
	return out


func _gen_hit() -> PackedFloat32Array:
	var dur := 0.16
	var count := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(count, 1))
		var freq := lerpf(190.0, 52.0, pow(t, 0.6))
		phase += TAU * freq / SAMPLE_RATE
		var env := pow(1.0 - t, 2.2)
		var punch := _sample_wave(phase, "square") * 0.34
		var crack := _rng.randf_range(-1.0, 1.0) * 0.26 * pow(1.0 - t, 3.5)
		out[i] = (punch + crack) * env
	return out


func _gen_block() -> PackedFloat32Array:
	var dur := 0.18
	var count := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var p1 := 0.0
	var p2 := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(count, 1))
		p1 += TAU * 540.0 / SAMPLE_RATE
		p2 += TAU * 812.0 / SAMPLE_RATE
		var env := pow(1.0 - t, 2.0) * minf(1.0, t * 30.0)
		out[i] = (sin(p1) * 0.28 + sin(p2) * 0.18) * env
	return out


func _gen_poison() -> PackedFloat32Array:
	var dur := 0.26
	var count := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(count, 1))
		var wobble := sin(t * TAU * 11.0) * 55.0
		var freq := lerpf(420.0, 180.0, t) + wobble
		phase += TAU * maxf(60.0, freq) / SAMPLE_RATE
		var env := pow(1.0 - t, 1.3) * minf(1.0, t * 18.0)
		out[i] = _sample_wave(phase, "triangle") * 0.34 * env
	return out


func _gen_bag_swallow() -> PackedFloat32Array:
	var dur := 0.42
	var count := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(count, 1))
		var freq := 240.0 + 360.0 * sin(t * PI) + 90.0 * sin(t * TAU * 5.0)
		phase += TAU * freq / SAMPLE_RATE
		var env := sin(t * PI) * 0.42
		var nylon := _rng.randf_range(-1.0, 1.0) * 0.18 * sin(t * PI)
		out[i] = (_sample_wave(phase, "triangle") * 0.65 + nylon) * env
	return out


func _gen_arpeggio(notes: Array, note_dur: float, wave: String, gain: float) -> PackedFloat32Array:
	var per_note := int(note_dur * SAMPLE_RATE)
	var total := per_note * notes.size()
	var out := PackedFloat32Array()
	out.resize(total)
	var idx := 0
	for n in notes:
		var freq := float(n)
		var phase := 0.0
		for i in range(per_note):
			var t := float(i) / float(maxi(per_note, 1))
			phase += TAU * freq / SAMPLE_RATE
			var env := minf(1.0, t * 24.0) * pow(1.0 - t, 1.2)
			out[idx] = _sample_wave(phase, wave) * env * gain
			idx += 1
	return out


func _sample_wave(phase: float, wave: String) -> float:
	match wave:
		"square":
			return 0.7 if sin(phase) >= 0.0 else -0.7
		"triangle":
			return (2.0 / PI) * asin(sin(phase))
		_:
			return sin(phase)
