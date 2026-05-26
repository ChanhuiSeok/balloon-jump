extends Node

# Centralized SFX/BGM playback.

const MAIN_BGM := preload("res://assets/audio/title.mp3")
const FLIGHT_BGM := preload("res://assets/audio/superman-8bit.mp3")
const JUMP_SFX := preload("res://assets/audio/coin.wav")
const SHOOT_SFX := preload("res://assets/audio/shoot.wav")
const HIT_SFX := preload("res://assets/audio/hit.wav")
const CHAMPION_SFX := preload("res://assets/audio/champion.wav")
const LEVELUP_SFX := preload("res://assets/audio/levelup.mp3")

const BGM_LINEAR_VOLUME: float = 0.18
const BGM_FADE_START_LINEAR: float = 0.02
const BGM_FADE_DURATION: float = 0.9

var _bgm: AudioStreamPlayer
var _bgm_fade_tween: Tween
var _sfx_jump: AudioStreamPlayer
var _sfx_shoot: AudioStreamPlayer
var _sfx_hit: AudioStreamPlayer
var _sfx_champion: AudioStreamPlayer
var _sfx_levelup: AudioStreamPlayer


func _ready() -> void:
	# Loop both BGM tracks once at load — AudioStreamMP3 doesn't loop unless
	# its `loop` flag is set on the stream resource itself. Bind through a
	# local var; the parser rejects property writes on a `const`-cast lvalue.
	var main_mp3 := MAIN_BGM as AudioStreamMP3
	if main_mp3 != null:
		main_mp3.loop = true
	var flight_mp3 := FLIGHT_BGM as AudioStreamMP3
	if flight_mp3 != null:
		flight_mp3.loop = true

	_bgm = AudioStreamPlayer.new()
	_bgm.bus = &"Master"
	_bgm.volume_db = linear_to_db(BGM_LINEAR_VOLUME)
	add_child(_bgm)
	_bgm.stream = MAIN_BGM
	_bgm.play()

	_sfx_jump = _make_sfx(JUMP_SFX, 0.35, 1)
	_sfx_shoot = _make_sfx(SHOOT_SFX, 0.28, 4)
	_sfx_hit = _make_sfx(HIT_SFX, 0.55, 4)
	_sfx_champion = _make_sfx(CHAMPION_SFX, 0.55, 1)
	_sfx_levelup = _make_sfx(LEVELUP_SFX, 0.45, 2)


func _make_sfx(stream: AudioStream, linear_vol: float, polyphony: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"Master"
	p.stream = stream
	p.volume_db = linear_to_db(linear_vol)
	p.max_polyphony = polyphony
	add_child(p)
	return p


func play_jump() -> void:
	if _sfx_jump != null:
		_sfx_jump.play()


func play_shoot() -> void:
	if _sfx_shoot != null:
		_sfx_shoot.play()


func play_hit() -> void:
	if _sfx_hit != null:
		_sfx_hit.play()


func play_champion() -> void:
	if _sfx_champion != null:
		_sfx_champion.stop()
		_sfx_champion.play()


func play_levelup() -> void:
	if _sfx_levelup != null:
		_sfx_levelup.stop()
		_sfx_levelup.play()


func play_flight_bgm() -> void:
	_swap_bgm(FLIGHT_BGM, 0.0)


func play_main_bgm() -> void:
	_swap_bgm(MAIN_BGM, BGM_FADE_DURATION)


func _swap_bgm(stream: AudioStream, fade_in_seconds: float) -> void:
	if _bgm == null or stream == null:
		return
	if _bgm.stream == stream and _bgm.playing:
		return
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
		_bgm_fade_tween = null
	_bgm.stop()
	_bgm.stream = stream
	if fade_in_seconds > 0.0:
		_bgm.volume_db = linear_to_db(BGM_FADE_START_LINEAR)
		_bgm.play()
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_bgm_fade_tween.tween_property(_bgm, "volume_db", linear_to_db(BGM_LINEAR_VOLUME), fade_in_seconds)
	else:
		_bgm.volume_db = linear_to_db(BGM_LINEAR_VOLUME)
		_bgm.play()


func play_sfx(_name: String) -> void:
	pass


func play_bgm(_name: String) -> void:
	pass
