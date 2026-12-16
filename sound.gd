extends Node

const RATE = 22050
var sounds := {}
var motor := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var voices: Array[AudioStreamPlayer] = []
var current := 0
var muted := false
var beat := 0
var timer := 0.
var rng := RandomNumberGenerator.new()

func _ready():
	for entry in [
		["blade",635,68,.26,.52],["bow",953,249,.38,.17],["fist",234,41,.18,.33],
		["rapid",560,95,.14,.18],["flare",327,47,.33,.42],["lance",1620,117,.56,.13],
		["orbit",462,1048,.31,.069],["bell",1024,870,.91,.015],
		["hit",366,52,.16,.38],["break",188,31,.65,.41],["dash",234,427,.21,.59],
		["leap",250,475,.19,.03],["step",103,45,.1,.54],["orb",647,1294,.52,.01],
		["gong",392,392,1.76,.012],["buzz",121,100,.48,.13],["click",945,723,.092,.025],
		["harp",440,440,2.55,.003],["wind",59,59,1.,.79],["motor",66,66,1.,.11]
	]: sounds[entry[0]] = synth(entry[0],entry[1],entry[2],entry[3],entry[4])
	for i in 18:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	for loop in [wind,motor]:
		add_child(loop)
		loop.stream = sounds.wind if loop==wind else sounds.motor
		loop.volume_db = -75.
	muted = DisplayServer.get_name()=="headless"

func _exit_tree():
	silence()

func synth(id: String, a: float, b: float, length: float, fuzz: float) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	var count := roundi(RATE*length)
	var data := PackedByteArray()
	data.resize(count*2)
	var phi := 0.
	var filtered := 0.
	var loop := id=="wind" or id=="motor"
	for i in count:
		var t := float(i)/count
		var hz := lerpf(a,b,1.-pow(1.-t,3.))
		phi += TAU*hz/RATE
		var wave := .56*sin(phi)+.24*sin(2.*phi)+.13*sin(3.*phi)
		filtered = lerpf(filtered,rng.randf_range(-1.,1.),.048 if id=="wind" else .34)
		var sample := lerpf(wave,filtered,fuzz)
		if id in ["harp","gong","bell"]: sample += .17*sin(phi*1.502)+.079*sin(phi*4.018)
		var env := 1. if loop else minf(1.,i/74.)*pow(1.-t,3.)
		data.encode_s16(i*2,clampi(roundi(sample*env*27500.),-32768,32767))
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = data
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = count
	return clip

func play(id: String, gain := -12., pitch := 1.):
	if muted: return
	var voice := voices[current]
	voice.stream = sounds[id]
	voice.pitch_scale = pitch
	voice.volume_db = gain
	voice.play()
	current = (current+1)%voices.size()

func silence():
	for voice in voices: voice.stop()
	wind.stop()
	motor.stop()

func tick(dt: float, velocity: float, driving: bool, danger: bool):
	if muted: return
	if not wind.playing: wind.play()
	if driving and not motor.playing: motor.play()
	elif not driving and motor.playing: motor.stop()
	wind.volume_db = -30.+minf(13.,velocity*.38)
	motor.volume_db = -23.+minf(7.,velocity*.2) if driving else -75.
	motor.pitch_scale = .83+velocity*.028+fposmod(velocity,13.)*.041
	timer -= dt
	if timer<=0.:
		var tune := [0,7,12,16,19,16,12,7,-3,4,9,12,16,19,16,12,-5,2,7,11,14,19,14,11,-7,0,5,9,12,16,9,7]
		var interval: int = tune[beat%tune.size()]
		if beat%4==0: play("harp",-25.,.5*pow(2.,(interval-9.)/12.))
		if beat%8!=7: play("harp",-25. if not danger else -29.,pow(2.,(interval-9.)/12.))
		beat += 1
		timer = .274 if danger else .482
