extends Node

const MEW = preload("res://assets/audio/mew.wav")
const BLOOM = preload("res://assets/audio/bloom.wav")
var next_mew = 0
var music

func _exit_tree():
	if music:
		music.stop()
		music.stream = null

func soundtrack(on, board):
	if DisplayServer.get_name()=="headless":
		return
	if not music:
		music = AudioStreamPlayer.new()
		add_child(music)
		music.volume_db = -16
	if not on:
		music.stop()
		return
	var track = preload("res://assets/audio/adventure.wav") if board else preload("res://assets/audio/fireside.wav")
	if music.stream != track or not music.playing:
		music.stream = track
		music.play()

func effect(kitten = false):
	if not enabled or DisplayServer.get_name() == "headless":
		return
	if kitten:
		if Time.get_ticks_msec() < next_mew:
			return
		next_mew = Time.get_ticks_msec()+1500
	var player = AudioStreamPlayer.new()
	add_child(player)
	player.stream = MEW if kitten else BLOOM
	player.volume_db = -9 if kitten else -6
	player.finished.connect(player.queue_free)
	player.play()

var tones = {}
var enabled = true

func play(notes, duration = 0.19):
	if not enabled or DisplayServer.get_name() == "headless":
		return
	for i in notes.size():
		var hz = int(notes[i])
		var key = Vector2(hz,duration)
		if not key in tones:
			var wav = AudioStreamWAV.new()
			wav.mix_rate = 22050
			wav.format = AudioStreamWAV.FORMAT_16_BITS
			var data = PackedByteArray()
			var count = int(wav.mix_rate*duration)
			data.resize(count*2)
			for k in count:
				var t = float(k)/wav.mix_rate
				var env = minf(1,t*110)*pow(1-t/duration,2.4)
				var phase = t*TAU*hz
				data.encode_s16(k*2,int(5400*env*(sin(phase)+0.13*sin(phase*2.01))))
			wav.data = data
			tones[key] = wav
		var player = AudioStreamPlayer.new()
		add_child(player)
		player.stream = tones[key]
		player.finished.connect(player.queue_free)
		player.create_tween().tween_callback(player.play).set_delay(i*0.073)
