extends Node
var muted = false
var bank = {}
func play_note(a,b,length):
	if muted: return
	var id = str([a,b,length])
	if not bank.has(id):
		var wave = AudioStreamWAV.new()
		wave.mix_rate = 22050
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		var n = int(length*wave.mix_rate)
		var sound = PackedByteArray()
		sound.resize(2*n)
		var phase = 0.
		for i in n:
			var t = float(i)/n
			phase += TAU*lerpf(a,b,t)/wave.mix_rate
			var val = (sin(phase)+.29*sin(phase*2.01)+.12*sin(phase*3.97))*minf(t*23,1.)*pow(1-t,2)
			sound.encode_s16(2*i,int(5900*val))
		wave.data = sound
		bank[id]=wave
	var player = AudioStreamPlayer.new()
	player.stream=bank[id]
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
