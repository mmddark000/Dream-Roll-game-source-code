extends Node
## Procedural audio for Dream Roll.
## No audio files at all: every sound effect and every world's music loop is synthesised at
## runtime, so the web build stays tiny. Music loops are rendered in small slices per frame
## (the next world is prepared in the background while you play).

const SFX_RATE := 22050
const MUS_RATE := 12000
const POOL := 12
const MUSIC_DB := -11.0
const SFX_DB := -3.0

const C_MAJ := [0, 4, 7]
const C_MIN := [0, 3, 7]

# music voice kinds
const K_PLUCK := 0
const K_BELL := 1
const K_PAD := 2
const K_BASS := 3
const K_KICK := 4
const K_HAT := 5
const K_SAW := 6
const K_TRI := 7

# per-kind: exp decay rate (1/s), attack (s), release (s)
const K_DECAY := [6.0, 3.5, 0.0, 2.2, 11.0, 85.0, 4.0, 5.0]
const K_ATK := [0.004, 0.003, 0.35, 0.006, 0.001, 0.0005, 0.006, 0.006]
const K_REL := [0.03, 0.06, 0.4, 0.06, 0.02, 0.005, 0.03, 0.03]

const ORB_STEPS := [0, 2, 4, 7, 9, 12, 14, 16]

# One mood per world, same order as BIOMES in main.gd.
const MOODS := [
	# 0 Meadow Dawn - calm, warm
	{"root": 60, "bpm": 92, "scale": [0, 2, 4, 7, 9], "chords": [[0, C_MAJ], [7, C_MAJ], [9, C_MIN], [5, C_MAJ]],
		"lead": K_PLUCK, "lead_oct": 0, "density": 0.45, "bass": 0, "drums": 0, "pad": true, "arp": -1, "arp_step": 2},
	# 1 Candy Clouds - bouncy, sweet
	{"root": 65, "bpm": 112, "scale": [0, 2, 4, 7, 9], "chords": [[0, C_MAJ], [9, C_MIN], [5, C_MAJ], [7, C_MAJ]],
		"lead": K_TRI, "lead_oct": 12, "density": 0.6, "bass": 1, "drums": 1, "pad": false, "arp": K_BELL, "arp_step": 2},
	# 2 Frozen Lake - glassy, slow
	{"root": 69, "bpm": 80, "scale": [0, 3, 5, 7, 10], "chords": [[0, C_MIN], [8, C_MAJ], [3, C_MAJ], [10, C_MAJ]],
		"lead": K_BELL, "lead_oct": 0, "density": 0.3, "bass": 0, "drums": 0, "pad": true, "arp": K_BELL, "arp_step": 2},
	# 3 Red Canyon - steady, desert groove
	{"root": 62, "bpm": 96, "scale": [0, 3, 5, 7, 10], "chords": [[0, C_MIN], [8, C_MAJ], [10, C_MAJ], [0, C_MIN]],
		"lead": K_PLUCK, "lead_oct": 0, "density": 0.4, "bass": 2, "drums": 1, "pad": false, "arp": -1, "arp_step": 2},
	# 4 Ember Fields - driving, warm danger
	{"root": 64, "bpm": 108, "scale": [0, 1, 3, 7, 8], "chords": [[0, C_MIN], [1, C_MAJ], [0, C_MIN], [10, C_MAJ]],
		"lead": K_SAW, "lead_oct": 0, "density": 0.5, "bass": 1, "drums": 2, "pad": false, "arp": -1, "arp_step": 2},
	# 5 Neon Night - synthwave
	{"root": 57, "bpm": 118, "scale": [0, 3, 5, 7, 10, 12, 15], "chords": [[0, C_MIN], [8, C_MAJ], [3, C_MAJ], [10, C_MAJ]],
		"lead": K_SAW, "lead_oct": 12, "density": 0.5, "bass": 1, "drums": 2, "pad": true, "arp": K_TRI, "arp_step": 1},
	# 6 Storm Plateau - big and windy
	{"root": 55, "bpm": 100, "scale": [0, 3, 5, 7, 10], "chords": [[0, C_MIN], [8, C_MAJ], [3, C_MAJ], [10, C_MAJ]],
		"lead": K_PLUCK, "lead_oct": 12, "density": 0.35, "bass": 0, "drums": 1, "pad": true, "arp": -1, "arp_step": 2},
	# 7 Moon Drift - floaty, spacey
	{"root": 63, "bpm": 72, "scale": [0, 2, 4, 6, 7, 9, 11], "chords": [[0, C_MAJ], [7, C_MAJ], [9, C_MIN], [5, C_MAJ]],
		"lead": K_BELL, "lead_oct": 12, "density": 0.25, "bass": 0, "drums": 0, "pad": true, "arp": K_BELL, "arp_step": 2},
	# 8 Crystal Maze - sparkly, mysterious
	{"root": 59, "bpm": 108, "scale": [0, 3, 5, 7, 10], "chords": [[0, C_MIN], [8, C_MAJ], [3, C_MAJ], [10, C_MAJ]],
		"lead": K_BELL, "lead_oct": 12, "density": 0.5, "bass": 1, "drums": 1, "pad": false, "arp": K_BELL, "arp_step": 2},
	# 9 Dream Core - everything at once
	{"root": 60, "bpm": 120, "scale": [0, 2, 4, 7, 9, 11], "chords": [[0, C_MAJ], [7, C_MAJ], [9, C_MIN], [5, C_MAJ]],
		"lead": K_SAW, "lead_oct": 0, "density": 0.6, "bass": 2, "drums": 2, "pad": true, "arp": K_BELL, "arp_step": 2},
]

# public state
var idle := true     # true on menu / game over: music renders faster in the background
var muted := false

# setup
var ts := PackedFloat32Array()
var tsaw := PackedFloat32Array()
var ttri := PackedFloat32Array()
var kdec := PackedFloat32Array()
var katk := PackedFloat32Array()
var krel := PackedFloat32Array()
var kick_dec := exp(-28.0 / float(MUS_RATE))
var nrng := RandomNumberGenerator.new()

var bus_music := 0
var bus_sfx := 0
var lp: AudioEffectLowPassFilter
var pool: Array = []
var pool_i := 0
var mus: Array = []
var cur_mp := 0
var roll_p: AudioStreamPlayer
var roll_db := -60.0
var music_cur := -1
var music_pitch := 1.0
var want_track := -1
var fade_tw: Tween
var duck_tw: Tween

# caches
var sfx_cache := {}
var tracks := {}
var todo: Array = []
var sb := PackedFloat32Array()   # scratch buffer for sound effects

# music render job (done in slices)
var jb_bio := -1
var jb_notes: Array = []
var jb_ni := 0
var jb_pos := 0
var jb_total := 1
var jb_buf := PackedFloat32Array()
var jb_stage := 0
var jb_peak := 0.0
var jb_ci := 0
var jb_data := PackedByteArray()
var nph := 0.0
var nph2 := 0.0
var nenv := 1.0
var nfe := 1.0
var nlast := 0.0


func _ready() -> void:
	nrng.randomize()
	build_tables()
	setup_buses()
	for i in range(POOL):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool.append(p)
	for i in range(2):
		var mp := AudioStreamPlayer.new()
		mp.bus = "Music"
		mp.volume_db = -60.0
		add_child(mp)
		mus.append(mp)
	roll_p = AudioStreamPlayer.new()
	roll_p.bus = "SFX"
	roll_p.stream = build_roll()
	roll_p.volume_db = -60.0
	add_child(roll_p)


func build_tables() -> void:
	var n := 1024
	ts.resize(n)
	tsaw.resize(n)
	ttri.resize(n)
	for i in range(n):
		var x := TAU * float(i) / float(n)
		ts[i] = sin(x)
		var s := 0.0
		for h in range(1, 6):
			s += sin(x * float(h)) / float(h)
		tsaw[i] = s * 0.55
		ttri[i] = asin(sin(x)) * 2.0 / PI
	for k in range(K_DECAY.size()):
		var d: float = K_DECAY[k]
		var a: float = K_ATK[k]
		var r: float = K_REL[k]
		kdec.append(exp(-d / float(MUS_RATE)))
		katk.append(1.0 / maxf(a * float(MUS_RATE), 1.0))
		krel.append(1.0 / maxf(r * float(MUS_RATE), 1.0))


func add_bus(nm: String) -> int:
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, nm)
	AudioServer.set_bus_send(idx, "Master")
	return idx


func setup_buses() -> void:
	bus_music = add_bus("Music")
	bus_sfx = add_bus("SFX")
	lp = AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20500.0
	AudioServer.add_bus_effect(bus_music, lp)


# ---------------------------------------------------------------- public API

func sfx(id: String, pitch: float = 1.0, db: float = 0.0) -> void:
	if not sfx_cache.has(id):
		var made := build_sfx(id)
		if made == null:
			return
		sfx_cache[id] = made
	var p: AudioStreamPlayer = pool[pool_i]
	pool_i = (pool_i + 1) % POOL
	p.stream = sfx_cache[id]
	p.pitch_scale = pitch
	p.volume_db = SFX_DB + db
	p.play()


func sfx_delayed(id: String, delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(func() -> void: sfx(id))


## Orb pickup: climbs a pentatonic ladder as the chain grows.
func orb(chain: int) -> void:
	var k := clampi(chain - 1, 0, ORB_STEPS.size() - 1)
	var semis: int = ORB_STEPS[k]
	sfx("orb", pow(2.0, float(semis) / 12.0), 0.0)


## Start (or crossfade to) the music of world `bi`; also prepares the next world.
func music(bi: int) -> void:
	bi = bi % MOODS.size()
	want_track = bi
	queue_track(bi, true)
	queue_track((bi + 1) % MOODS.size(), false)
	if tracks.has(bi):
		crossfade_to(bi)


## Muffle the music (game over) or restore it.
func duck(on: bool) -> void:
	if duck_tw != null and duck_tw.is_valid():
		duck_tw.kill()
	duck_tw = create_tween()
	duck_tw.set_parallel(true)
	duck_tw.tween_property(lp, "cutoff_hz", 650.0 if on else 20500.0, 0.5)
	duck_tw.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(bus_music, v),
		AudioServer.get_bus_volume_db(bus_music), -6.0 if on else 0.0, 0.5)


## Dream mode: music rises slightly in pitch.
func dream(on: bool) -> void:
	music_pitch = 1.1 if on else 1.0
	for p in mus:
		var pp: AudioStreamPlayer = p
		var tw := create_tween()
		tw.tween_property(pp, "pitch_scale", music_pitch, 0.7)


func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(bus_music, muted)
	AudioServer.set_bus_mute(bus_sfx, muted)
	return muted


## Soft rolling rumble that follows the ball's speed (call every frame).
func roll(speed: float, grounded: bool) -> void:
	var target := -60.0
	if grounded and speed > 1.0:
		target = -26.0 + minf(speed / 30.0, 1.0) * 8.0
	roll_db = lerpf(roll_db, target, 0.2)
	roll_p.volume_db = roll_db
	roll_p.pitch_scale = 0.7 + minf(speed / 30.0, 1.0) * 0.9
	if roll_db > -55.0 and not roll_p.playing:
		roll_p.play()
	elif roll_db <= -55.0 and roll_p.playing:
		roll_p.stop()


# ---------------------------------------------------------------- music playback

func queue_track(bi: int, front: bool) -> void:
	if tracks.has(bi) or bi == jb_bio:
		return
	if todo.has(bi):
		if front:
			todo.erase(bi)
			todo.push_front(bi)
		return
	if front:
		todo.push_front(bi)
	else:
		todo.push_back(bi)


func crossfade_to(bi: int) -> void:
	if bi == music_cur:
		return
	music_cur = bi
	var old: AudioStreamPlayer = mus[cur_mp]
	cur_mp = 1 - cur_mp
	var nw: AudioStreamPlayer = mus[cur_mp]
	nw.stream = tracks[bi]
	nw.pitch_scale = music_pitch
	nw.volume_db = -60.0
	nw.play()
	if fade_tw != null and fade_tw.is_valid():
		fade_tw.kill()
	fade_tw = create_tween()
	fade_tw.set_parallel(true)
	fade_tw.tween_property(nw, "volume_db", MUSIC_DB, 1.6)
	fade_tw.tween_property(old, "volume_db", -60.0, 1.6)
	fade_tw.chain().tween_callback(old.stop)


func _process(_delta: float) -> void:
	if jb_bio < 0 and not todo.is_empty():
		start_job(int(todo.pop_front()))
	if jb_bio >= 0:
		var budget := 2000
		if idle:
			budget = 12000
		elif jb_bio == want_track:
			budget = 5000
		step_job(budget)


# ---------------------------------------------------------------- music rendering

func mtof(m: int) -> float:
	return 440.0 * pow(2.0, float(m - 69) / 12.0)


func add_note(arr: Array, st: int, ln: int, fr: float, vol: float, kind: int) -> void:
	arr.append([st, ln, fr, vol, kind])


func build_notes(bi: int) -> Array:
	var m: Dictionary = MOODS[bi]
	var beat := 60.0 / float(m["bpm"])
	var step_n := beat * 0.5 * float(MUS_RATE)   # samples per 8th note
	var sn := int(round(step_n))
	var steps := 64                               # 8 bars of 4/4
	jb_total = int(round(step_n * float(steps)))
	var notes: Array = []
	var root: int = m["root"]
	var chords: Array = m["chords"]
	var scale: Array = m["scale"]
	var sc_n: int = scale.size()
	var dens: float = m["density"]
	var lead_kind: int = m["lead"]
	var lead_oct: int = m["lead_oct"]
	var arp_kind: int = m["arp"]
	var astep: int = m["arp_step"]
	var bass_style: int = m["bass"]
	var drums: int = m["drums"]
	var use_pad: bool = m["pad"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + bi * 7919

	# melody: 4 bars, then a lightly varied repeat
	var mel: Array = []
	var deg := 2
	for s in range(32):
		var p_on := dens if (s & 1) == 0 else dens * 0.45
		var on := rng.randf() < p_on
		if (s & 7) == 0:
			on = rng.randf() < 0.9
		deg = clampi(deg + rng.randi_range(-2, 2), 0, sc_n + 2)
		mel.append(deg if on else -1)
	for s in range(32):
		var dg: int = mel[s]
		if dg >= 0 and rng.randf() < 0.3:
			dg = clampi(dg + rng.randi_range(-2, 2), 0, sc_n + 2)
		mel.append(dg)

	var pattern := [0, 1, 2, 1]
	for s in range(steps):
		var bar := s >> 3
		var stp := s & 7
		var ch: Array = chords[bar % 4]
		var cr: int = ch[0]
		var tones: Array = ch[1]
		var pc := cr if cr <= 6 else cr - 12
		var t0 := int(round(float(s) * step_n))

		# lead melody
		var lead_dg: int = mel[s]
		if lead_dg >= 0:
			var oct := floori(float(lead_dg) / float(sc_n))
			var semi: int = int(scale[lead_dg % sc_n]) + 12 * oct
			add_note(notes, t0, sn * rng.randi_range(1, 3), mtof(root + lead_oct + semi), 0.30, lead_kind)

		# pad (one chord per bar, overlapping so it never "breathes" out)
		if use_pad and stp == 0:
			add_note(notes, t0, sn * 8 + int(0.35 * MUS_RATE), mtof(root + pc + int(tones[1])), 0.10, K_PAD)
			add_note(notes, t0, sn * 8 + int(0.35 * MUS_RATE), mtof(root + pc + int(tones[2])), 0.10, K_PAD)

		# sparkly arpeggio
		if arp_kind >= 0 and s % astep == 0:
			var ai := floori(float(s) / float(astep)) % 4
			var tn: int = pattern[ai]
			var alen := sn * 2 if astep == 1 else sn * 3
			add_note(notes, t0, alen, mtof(root + pc + int(tones[tn]) + 12), 0.11, arp_kind)

		# bass
		var bnote := root - 12 + pc
		if bass_style == 0:
			if stp == 0 or stp == 4:
				add_note(notes, t0, sn * 4, mtof(bnote), 0.34, K_BASS)
		elif bass_style == 1:
			if stp != 1 and stp != 5:
				add_note(notes, t0, int(step_n * 1.6), mtof(bnote), 0.27, K_BASS)
		else:
			add_note(notes, t0, int(step_n * 1.2), mtof(bnote + (12 if (stp & 1) == 1 else 0)), 0.22, K_BASS)

		# soft drums
		if drums >= 1:
			if stp == 0 or (drums >= 2 and stp == 4) or (stp == 4 and bar % 2 == 1):
				add_note(notes, t0, int(0.22 * MUS_RATE), 0.0, 0.5, K_KICK)
			if stp == 2 or stp == 6:
				add_note(notes, t0, int(0.05 * MUS_RATE), 0.0, 0.06, K_HAT)
			if drums >= 2 and (stp & 1) == 1:
				add_note(notes, t0, int(0.04 * MUS_RATE), 0.0, 0.035, K_HAT)
	return notes


func start_job(bi: int) -> void:
	jb_bio = bi
	jb_notes = build_notes(bi)
	jb_buf = PackedFloat32Array()
	jb_buf.resize(jb_total)
	jb_ni = 0
	jb_pos = 0
	jb_stage = 0


func render_notes(budget: int) -> void:
	var inv := 1.0 / float(MUS_RATE)
	while budget > 0 and jb_ni < jb_notes.size():
		var nt: Array = jb_notes[jb_ni]
		var st0: int = nt[0]
		var ln: int = nt[1]
		var fr: float = nt[2]
		var vol: float = nt[3]
		var kind: int = nt[4]
		if jb_pos == 0:
			nph = 0.0
			nph2 = 0.0
			nenv = 1.0
			nfe = 1.0
			nlast = 0.0
		var stop_i := mini(ln, jb_pos + budget)
		var dph := fr * inv
		var dec: float = kdec[kind]
		var ainv: float = katk[kind]
		var rinv: float = krel[kind]
		for i in range(jb_pos, stop_i):
			var v := 0.0
			if kind == K_PLUCK:
				v = ts[int(nph * 1024.0) & 1023] + 0.25 * ts[int(nph * 2048.0) & 1023]
				nph += dph
			elif kind == K_BELL:
				v = ts[int(nph * 1024.0) & 1023] + 0.4 * nenv * ts[int(nph2 * 1024.0) & 1023]
				nph += dph
				nph2 += dph * 2.76
			elif kind == K_PAD:
				v = (ts[int(nph * 1024.0) & 1023] + 0.6 * ts[int(nph2 * 1024.0) & 1023]) * 0.6
				nph += dph
				nph2 += dph * 1.006
			elif kind == K_BASS:
				v = ts[int(nph * 1024.0) & 1023] + 0.5 * ts[int(nph * 2048.0) & 1023]
				nph += dph
			elif kind == K_KICK:
				nfe *= kick_dec
				nph += (42.0 + 95.0 * nfe) * inv
				v = ts[int(nph * 1024.0) & 1023]
			elif kind == K_HAT:
				var r := nrng.randf_range(-1.0, 1.0)
				v = (r - nlast) * 0.5
				nlast = r
			elif kind == K_SAW:
				v = tsaw[int(nph * 1024.0) & 1023]
				nph += dph
			else:
				v = ttri[int(nph * 1024.0) & 1023]
				nph += dph
			var amp := nenv * vol * minf(float(i) * ainv, 1.0) * minf(float(ln - i) * rinv, 1.0)
			jb_buf[(st0 + i) % jb_total] += v * amp
			nenv *= dec
		budget -= stop_i - jb_pos
		jb_pos = stop_i
		if jb_pos >= ln:
			jb_ni += 1
			jb_pos = 0


func step_job(budget: int) -> void:
	if jb_stage == 0:
		render_notes(budget)
		if jb_ni >= jb_notes.size():
			jb_stage = 1
			jb_ci = 0
			jb_peak = 0.0
	elif jb_stage == 1:
		var stop1 := mini(jb_ci + budget * 4, jb_total)
		for i in range(jb_ci, stop1):
			var a := absf(jb_buf[i])
			if a > jb_peak:
				jb_peak = a
		jb_ci = stop1
		if jb_ci >= jb_total:
			jb_stage = 2
			jb_ci = 0
			jb_data = PackedByteArray()
			jb_data.resize(jb_total * 2)
	else:
		var g := 0.8 / maxf(jb_peak, 0.001)
		var stop2 := mini(jb_ci + budget * 4, jb_total)
		for i in range(jb_ci, stop2):
			jb_data.encode_s16(i * 2, int(clampf(jb_buf[i] * g, -1.0, 1.0) * 32767.0))
		jb_ci = stop2
		if jb_ci >= jb_total:
			finish_job()


func finish_job() -> void:
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = MUS_RATE
	st.stereo = false
	st.data = jb_data
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = jb_total
	var done := jb_bio
	tracks[done] = st
	jb_bio = -1
	jb_buf = PackedFloat32Array()
	jb_data = PackedByteArray()
	jb_notes = []
	if want_track == done:
		crossfade_to(done)


# ---------------------------------------------------------------- sound effects

func wav_from(buf: PackedFloat32Array, rate: int, peak: float) -> AudioStreamWAV:
	var mx := 0.0001
	for i in range(buf.size()):
		mx = maxf(mx, absf(buf[i]))
	var g := peak / mx
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in range(buf.size()):
		data.encode_s16(i * 2, int(clampf(buf[i] * g, -1.0, 1.0) * 32767.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = rate
	st.stereo = false
	st.data = data
	return st


func build_roll() -> AudioStreamWAV:
	var n := 5512
	var src := PackedFloat32Array()
	src.resize(n)
	for i in range(n):
		src[i] = nrng.randf_range(-1.0, 1.0)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var y := 0.0
	for pass_i in range(2):
		for i in range(n):
			y += 0.12 * (src[i] - y)
			buf[i] = y
	var st := wav_from(buf, 11025, 0.7)
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = n
	return st


func sb_begin(dur: float) -> void:
	sb = PackedFloat32Array()
	sb.resize(int(dur * float(SFX_RATE)))


## Bell / chime note (sine + inharmonic partials, exponential decay).
func sb_bell(t0: float, f: float, dur: float, vol: float, decay: float) -> void:
	var s0 := int(t0 * float(SFX_RATE))
	var n := int(dur * float(SFX_RATE))
	for i in range(n):
		var j := s0 + i
		if j >= sb.size():
			break
		var t := float(i) / float(SFX_RATE)
		var env := exp(-t * decay) * minf(t * 600.0, 1.0)
		var p := TAU * f * t
		var v := sin(p) + 0.45 * sin(p * 2.76) * exp(-t * decay * 1.8) + 0.2 * sin(p * 5.4) * exp(-t * decay * 3.0)
		sb[j] += v * env * vol


## Pitch sweep (f0 -> f1) with a fade-out; harm adds softness, vib adds wobble.
func sb_sweep(t0: float, dur: float, f0: float, f1: float, vol: float, harm: float = 0.0, vib: float = 0.0) -> void:
	var s0 := int(t0 * float(SFX_RATE))
	var n := int(dur * float(SFX_RATE))
	var ph := 0.0
	for i in range(n):
		var j := s0 + i
		if j >= sb.size():
			break
		var u := float(i) / float(n)
		var f := lerpf(f0, f1, u)
		if vib > 0.0:
			f *= 1.0 + vib * sin(TAU * 6.0 * u * dur)
		ph += TAU * f / float(SFX_RATE)
		var env := minf(float(i) / 120.0, 1.0) * pow(1.0 - u, 1.4)
		sb[j] += (sin(ph) + harm * sin(ph * 2.0) + harm * 0.5 * sin(ph * 3.0)) * env * vol


## Filtered noise. smooth: 1 = bright hiss, 0.1 = dark rumble. swell: fade in/out instead of decay.
func sb_noise(t0: float, dur: float, vol: float, decay: float, smooth: float, swell: bool = false) -> void:
	var s0 := int(t0 * float(SFX_RATE))
	var n := int(dur * float(SFX_RATE))
	var y := 0.0
	for i in range(n):
		var j := s0 + i
		if j >= sb.size():
			break
		var t := float(i) / float(SFX_RATE)
		y += smooth * (nrng.randf_range(-1.0, 1.0) - y)
		var env := sin(PI * float(i) / float(n)) if swell else exp(-t * decay)
		sb[j] += y * env * vol


func build_sfx(id: String) -> AudioStreamWAV:
	sb = PackedFloat32Array()
	var peak := 0.6
	match id:
		"jump":
			sb_begin(0.16)
			sb_sweep(0.0, 0.15, 320.0, 760.0, 0.8, 0.25)
			peak = 0.45
		"djump":
			sb_begin(0.2)
			sb_sweep(0.0, 0.18, 520.0, 1250.0, 0.7, 0.3)
			sb_bell(0.03, 1560.0, 0.15, 0.25, 18.0)
			peak = 0.45
		"land":
			sb_begin(0.12)
			sb_sweep(0.0, 0.1, 130.0, 55.0, 0.9)
			sb_noise(0.0, 0.05, 0.15, 60.0, 0.3)
			peak = 0.4
		"orb":
			sb_begin(0.4)
			sb_bell(0.0, 880.0, 0.38, 0.8, 8.0)
			peak = 0.5
		"nice":
			sb_begin(0.35)
			sb_bell(0.0, 784.0, 0.3, 0.6, 9.0)
			sb_bell(0.07, 1175.0, 0.3, 0.6, 9.0)
			peak = 0.5
		"boost":
			sb_begin(0.5)
			sb_sweep(0.0, 0.45, 220.0, 1100.0, 0.7, 0.3)
			sb_noise(0.0, 0.45, 0.35, 0.0, 0.5, true)
			peak = 0.5
		"shield":
			sb_begin(0.5)
			sb_bell(0.0, 660.0, 0.35, 0.6, 7.0)
			sb_bell(0.1, 990.0, 0.4, 0.6, 6.0)
			peak = 0.5
		"shieldbreak":
			sb_begin(0.4)
			sb_noise(0.0, 0.35, 0.8, 12.0, 0.6)
			sb_sweep(0.0, 0.3, 500.0, 90.0, 0.7)
			peak = 0.6
		"smash":
			sb_begin(0.25)
			sb_noise(0.0, 0.22, 0.9, 20.0, 0.7)
			sb_sweep(0.0, 0.15, 200.0, 70.0, 0.6)
			peak = 0.45
		"crash":
			# silly "wah wah wah waaah"
			sb_begin(0.9)
			sb_sweep(0.0, 0.16, 392.0, 380.0, 0.7, 0.6)
			sb_sweep(0.17, 0.16, 349.0, 340.0, 0.7, 0.6)
			sb_sweep(0.34, 0.5, 294.0, 262.0, 0.7, 0.6, 0.02)
			sb_noise(0.0, 0.08, 0.4, 40.0, 0.5)
			peak = 0.6
		"fall":
			sb_begin(1.0)
			sb_sweep(0.0, 0.95, 900.0, 140.0, 0.7, 0.1, 0.015)
			peak = 0.4
		"dash":
			sb_begin(0.35)
			sb_noise(0.0, 0.33, 0.9, 0.0, 0.25, true)
			sb_sweep(0.0, 0.3, 300.0, 900.0, 0.25)
			peak = 0.45
		"phase":
			sb_begin(0.6)
			sb_sweep(0.0, 0.55, 520.0, 780.0, 0.6, 0.3, 0.08)
			sb_sweep(0.0, 0.55, 780.0, 1170.0, 0.2, 0.0, 0.08)
			peak = 0.4
		"levelup":
			sb_begin(0.9)
			var notes := [523.25, 659.25, 783.99, 1046.5]
			for i in range(notes.size()):
				var nf: float = notes[i]
				sb_bell(float(i) * 0.1, nf, 0.5, 0.6, 5.0)
			peak = 0.55
		"dream":
			sb_begin(1.4)
			var scale := [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.7, 1318.5]
			for i in range(scale.size()):
				var sf: float = scale[i]
				sb_bell(float(i) * 0.085, sf, 0.55, 0.5, 4.0)
			peak = 0.55
		"dreamend":
			sb_begin(0.6)
			sb_sweep(0.0, 0.55, 1000.0, 220.0, 0.6, 0.15)
			peak = 0.4
		"start":
			sb_begin(0.4)
			sb_bell(0.0, 523.25, 0.3, 0.6, 8.0)
			sb_bell(0.08, 783.99, 0.3, 0.6, 8.0)
			peak = 0.4
	if sb.is_empty():
		return null
	return wav_from(sb, SFX_RATE, peak)
