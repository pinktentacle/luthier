// Engine_Luthier — instruments that ring as they were made.
//
// Sixteen voices (15 in the frame, 1 on the bench), each a bank of
// eighteen resonators, one per mode: a bar's bending modes, a string's
// partials, a drum head's modes. The script works out the modes — their
// frequencies, how much a strike excites each, how long each rings — and
// sends them; a voice keeps ringing, so a new strike excites the same bar
// or string again, as a real one. A voice pauses itself when silent and
// wakes on the next strike, so the sixteen cost nothing at rest.
//
// The strike is a pulse whose length is the contact time: a yarn mallet or
// a finger cannot excite what rings faster than it, a stick or a plectrum
// excites everything. The pulse has unit area, so a resonator answers it
// with an amplitude near 1 below the corner and less above. A drum struck
// by hand adds the slap of the skin; a stick, a click.
//
// A zither's strings also feed its box: a few resonances (the top's, the
// air's) that sound with them. On the bench, a speaker under the top plays
// a tone to raise its Chladni figures.
//
//   bar(v, f1..f6, a1..a6, r1..r6, pan, buzz)        a bar (six modes)
//   modes(v, pan, buzz, send, f1..f18, a1..a18, r1..r18)
//   hit(v, vel, contact, click, slap)
//   body(f1..f7, a1..a7, r1..r7)                     the zither's box
//   sweep(freq, amp)                                 the speaker
//   wind(pitch, noise, vib, a1..a8, r1..r4)          a flute's note
//   breath(gate, attack, chiff)                      blowing it, or not
//   damp(v, amount)       1 rings free, 0.02 a hand on it; v 0 = all
//   tool(kind, dur)       the workshop's noises
//   space(x), level(x)

Engine_Luthier : CroneEngine {
	var voices, voiceGroup, toolGroup, mixBus, bodyBus, body, sweep, wind, master;

	*new { arg context, doneCallback;
		^super.new(context, doneCallback);
	}

	alloc {
		var s = context.server;

		SynthDef(\lu_voice, {
			var freqs = \freqs.kr(Array.fill(18, 440)), amps = \amps.kr(Array.fill(18, 0)), rings = \rings.kr(Array.fill(18, 0.1));
			var trig = \t_hit.tr(0), vel = \vel.kr(0.5), contact = \contact.kr(0.0015).clip(0.0002, 0.012);
			var att = contact * 0.25;
			var imp = T2A.ar(trig);
			var pulse = Decay2.ar(imp, att, contact) * (6.908 / ((contact - att) * SampleRate.ir)) * vel;
			var damp = Lag.kr(\damp.kr(1), 0.04);
			var modes = Ringz.ar(pulse * amps, freqs.clip(20, 18000), (rings * damp).max(0.01));
			var sig = Mix(modes);
			var click = BPF.ar(WhiteNoise.ar(1), \clickf.kr(2800), 1.2) * Decay2.ar(imp, 0.0002, contact * 3) * vel * \click.kr(0);
			var slap = BPF.ar(WhiteNoise.ar(1), 1700, 0.8) * Decay2.ar(imp, 0.0004, 0.035) * vel * \slap.kr(0) * 3;
			// a gourd's membrane: it slaps against the hole when the air pushes hard enough
			var buzz = BPF.ar(PinkNoise.ar(1), 2300, 0.9) * ((sig * 5).abs - 0.08).max(0) * \buzz.kr(0);
			// a resonator near 1 per mode, many modes, a tuned tube: keep the sum well under the limiter
			sig = LeakDC.ar(sig + click + slap + buzz) * 0.25;
			// silent for a while: pause. At control rate, and a strike counts as
			// sound at once: DetectSilence pauses again on every silent sample once
			// it has fired, and a strike's very first sample is zero, so at audio
			// rate a woken voice paused itself in the block it woke in.
			// (Amplitude.kr on an audio input runs its times 64 times too fast)
			DetectSilence.kr(A2K.kr(Amplitude.ar(sig, 0.01, 0.1)) + Trig1.kr(trig, 0.1), 0.00002, 0.4, doneAction: 1);
			Out.ar(\out.kr(0), Pan2.ar(sig, \pan.kr(0)));
			Out.ar(\bodyOut.kr(0), sig * \send.kr(0));
		}).add;

		// the zither's box: band-pass resonances (unit gain at the centre), so
		// whatever the strings send, it colours and does not explode
		SynthDef(\lu_body, {
			var in = In.ar(\in.kr(0), 1);
			var freqs = \freqs.kr(Array.fill(7, 100)), amps = \amps.kr(Array.fill(7, 0)), rings = \rings.kr(Array.fill(7, 0.3));
			var q = (pi * freqs * rings / 6.908).max(2);
			var sig = Mix(Resonz.ar(in, freqs.clip(20, 18000), 1 / q) * amps);
			Out.ar(\out.kr(0), Pan2.ar(sig * 1.5, 0));
		}).add;

		// A flute: its harmonics, their strengths worked out by the script from
		// the air column's resonances for the fingering; breath noise coloured by
		// those resonances; the chiff of the jet catching at each attack. One
		// voice, a flute playing one note at a time; it pauses when silent.
		SynthDef(\lu_wind, {
			var gate = \gate.kr(0);
			var pitch = Lag.kr(\pitch.kr(440), 0.025);
			var amps = Lag.kr(\amps.kr(Array.fill(8, 0)), 0.04);
			var res = Lag.kr(\res.kr([440, 880, 1320, 1760]), 0.03);
			var env = EnvGen.kr(Env.asr(\att.kr(0.03), 1, 0.07, [2, -3]), gate);
			var vib = 1 + (SinOsc.kr(5.3, 0, 0.0045) * \vib.kr(0) * EnvGen.kr(Env([0, 0, 1], [0.25, 0.4]), gate));
			var wob = 1 + LFNoise2.kr(6, 0.0012);
			var harm = Mix(SinOsc.ar(pitch * vib * wob * (1..8), 0, amps));
			var breath = (Mix(Resonz.ar(PinkNoise.ar(1), res, 0.03)) * 3) + HPF.ar(WhiteNoise.ar(0.04), 2500);
			var chiff = BPF.ar(WhiteNoise.ar(1), (pitch * 4).clip(200, 12000), 0.6)
				* EnvGen.kr(Env.perc(0.003, 0.05), \t_tongue.tr(0)) * \chiff.kr(0.3);
			var sig = (harm * (1 + LFNoise2.kr(2.5, 0.05)) + (breath * Lag.kr(\noise.kr(0.1), 0.05))) * env + chiff;
			DetectSilence.kr(env + gate + Trig1.kr(\t_tongue.tr, 0.1), 0.0001, 0.3, doneAction: 1);
			sig = LeakDC.ar(sig) * 0.28;
			Out.ar(\out.kr(0), Pan2.ar(sig, 0));
		}).add;

		SynthDef(\lu_sweep, {
			var sig = SinOsc.ar(Lag.kr(\freq.kr(100), 0.05)) * Lag.kr(\amp.kr(0), 0.1) * 0.25;
			Out.ar(\out.kr(0), Pan2.ar(sig, 0));
		}).add;

		// The workshop: a saw's strokes, a plane's swish, a gouge's scrape, a
		// drill, a crack, a peg or a stopper turning.
		SynthDef(\lu_tool, {
			var kind = \kind.kr(1), dur = \dur.kr(0.6), amp = \amp.kr(0.2);
			var env = EnvGen.kr(Env([0, 1, 1, 0], [0.01, dur, 0.08]), doneAction: 2);
			var n = WhiteNoise.ar(1);
			var saw = BPF.ar(n, 2600, 0.6) * (LFPulse.kr(5.5, 0, 0.55).lag(0.02) * 0.9 + 0.1);
			var plane = HPF.ar(n, 1800) * EnvGen.kr(Env.perc(0.02, dur * 0.8, 1, -3));
			var gouge = BPF.ar(n, 1300, 0.5) * (Dust.kr(30).lag(0.01) * 3).min(1);
			var drill = BPF.ar(n + (Saw.ar(110) * 0.3), Line.kr(900, 2200, dur), 0.2) * 1.5;
			var crack = HPF.ar(n, 600) * EnvGen.kr(Env.perc(0.0005, 0.12, 1, -8)) * 3 + (Decay2.ar(Impulse.ar(0), 0.0001, 0.03) * 0.8);
			var slide = BPF.ar(n, Line.kr(500, 700, dur), 0.3) * 0.6;
			var sig = Select.ar(kind - 1, [saw, plane, gouge, drill, crack, slide]);
			Out.ar(\out.kr(0), Pan2.ar(sig * env * amp, 0));
		}).add;

		SynthDef(\lu_master, {
			var sig = In.ar(\in.kr(0), 2);
			var verb = FreeVerb2.ar(sig[0], sig[1], 1, 0.75, 0.45);
			sig = sig + (verb * \space.kr(0.25));
			sig = Limiter.ar(LeakDC.ar(sig) * \level.kr(1), 0.95, 0.01);
			Out.ar(\out.kr(0), sig);
		}).add;

		s.sync;

		mixBus = Bus.audio(s, 2);
		bodyBus = Bus.audio(s, 1);
		voiceGroup = Group.tail(context.xg);
		toolGroup = Group.tail(context.xg);
		s.sync;
		voices = Array.fill(16, { Synth.tail(voiceGroup, \lu_voice, [\out, mixBus, \bodyOut, bodyBus]) });
		body = Synth.tail(context.xg, \lu_body, [\in, bodyBus, \out, mixBus]);
		sweep = Synth.tail(context.xg, \lu_sweep, [\out, mixBus]);
		wind = Synth.tail(context.xg, \lu_wind, [\out, mixBus]);
		master = Synth.tail(context.xg, \lu_master, [\in, mixBus, \out, context.out_b]);

		this.addCommand("bar", "iffffffffffffffffffff", { arg msg;
			var v = (msg[1].asInteger - 1).clip(0, 15);
			voices[v].setn(\freqs, msg[2..7] ++ Array.fill(12, 1000), \amps, msg[8..13] ++ Array.fill(12, 0),
				\rings, msg[14..19] ++ Array.fill(12, 0.05));
			voices[v].set(\pan, msg[20], \buzz, msg[21], \send, 0);
		});

		this.addCommand("modes", "ifff" ++ String.fill(54, $f), { arg msg;
			var v = (msg[1].asInteger - 1).clip(0, 15);
			voices[v].setn(\freqs, msg[5..22], \amps, msg[23..40], \rings, msg[41..58]);
			voices[v].set(\pan, msg[2], \buzz, msg[3], \send, msg[4]);
		});

		// The strike first, then the wake-up, in one bundle: a trigger set on a
		// paused voice waits for it, where a voice woken first could pause
		// again (it was silent) before the trigger arrived, and lose it.
		this.addCommand("hit", "iffff", { arg msg;
			var v = (msg[1].asInteger - 1).clip(0, 15);
			context.server.makeBundle(nil, {
				voices[v].set(\vel, msg[2], \contact, msg[3], \click, msg[4], \slap, msg[5], \t_hit, 1);
				voices[v].run(true);
			});
		});

		this.addCommand("body", String.fill(21, $f), { arg msg;
			body.setn(\freqs, msg[1..7], \amps, msg[8..14], \rings, msg[15..21]);
		});

		this.addCommand("sweep", "ff", { arg msg; sweep.set(\freq, msg[1], \amp, msg[2]) });

		// wind(pitch, noise, vib, a1..a8, r1..r4): what the flute sounds now
		this.addCommand("wind", String.fill(15, $f), { arg msg;
			wind.setn(\amps, msg[4..11], \res, msg[12..15]);
			wind.set(\pitch, msg[1], \noise, msg[2], \vib, msg[3]);
		});

		// breath(gate, attack, chiff): blow (or tongue a new note), or stop;
		// the gate before the wake-up, in one bundle, as for a strike
		this.addCommand("breath", "fff", { arg msg;
			if (msg[1] > 0) {
				context.server.makeBundle(nil, {
					wind.set(\gate, 1, \att, msg[2], \chiff, msg[3], \t_tongue, 1);
					wind.run(true);
				});
			} { wind.set(\gate, 0) };
		});

		this.addCommand("damp", "if", { arg msg;
			var v = msg[1].asInteger;
			if (v == 0) { voices.do({ arg b; b.set(\damp, msg[2]) }) } { voices[(v - 1).clip(0, 15)].set(\damp, msg[2]) };
		});

		this.addCommand("tool", "if", { arg msg;
			Synth.tail(toolGroup, \lu_tool, [\out, mixBus, \kind, msg[1].asInteger.clip(1, 6), \dur, msg[2]]);
		});

		this.addCommand("space", "f", { arg msg; master.set(\space, msg[1]) });
		this.addCommand("level", "f", { arg msg; master.set(\level, msg[1]) });
	}

	free {
		if (master.notNil) { master.free; master = nil };
		if (sweep.notNil) { sweep.free; sweep = nil };
		if (wind.notNil) { wind.free; wind = nil };
		if (body.notNil) { body.free; body = nil };
		if (voiceGroup.notNil) { voiceGroup.free; voiceGroup = nil; voices = nil };
		if (toolGroup.notNil) { toolGroup.free; toolGroup = nil };
		if (mixBus.notNil) { mixBus.free; mixBus = nil };
		if (bodyBus.notNil) { bodyBus.free; bodyBus = nil };
	}
}
