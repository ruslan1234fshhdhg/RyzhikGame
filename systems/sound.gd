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
		music.finished.connect(restart_track)
	music_on = on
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

var enabled = true
var music_on = false
const POP = preload("res://assets/audio/pop.wav")
const CRACK = preload("res://assets/audio/crystal.wav")
const WIN = preload("res://assets/audio/flourish.wav")

func restart_track():
	if music_on and is_inside_tree() and music.stream:
		music.play()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_RESUMED and music and not music.playing:
		restart_track()

func cue(stream, pitch = 1.0, volume = -9):
	if DisplayServer.get_name()=="headless" or not (music_on if stream==WIN else enabled):
		return
	var player = AudioStreamPlayer.new()
	add_child(player)
	player.stream = stream
	player.volume_db = volume
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	player.play()

func link(count):
	cue(POP,pow(2.0,minf(count-1,24)/12.0),-8)
