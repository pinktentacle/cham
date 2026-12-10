// Engine_Cham — the ritual music of a Tibetan monastery.
//
// The dungchen, the long copper horns, were measured on a recording of
// monks at their rite: a pair a little less than a hertz apart around 62 Hz,
// the second harmonic weak, the strongest near the fourth to the sixth,
// and a bump of brightness around 1 kHz; an upper note a shade sharp of
// the octave. The great drum was measured too: a low membrane at 62.5 Hz
// ringing for two and a half seconds, its modes at 1, 1.56, 1.69, 2, 2.25
// and 2.5 times the fundamental. The cymbals ring on a set of tones
// between 420 Hz and 1.3 kHz over a wash of noise. The gyaling, the
// voices and the hand bell were set against other recordings (a pair of
// gyaling at a rite in Nepal and a duet in Bhutan, a monastery's deep
// chant, a drilbu).
//
// Every instrument that rings is one voice struck again and again, as the
// real one is, and sleeps when silent.
//
//   horn(i, freq, amp, rough, up)    dungchen 1 or 2 (up: its upper note); amp 0 lets it go
//   gyaling(i, freq, amp)            the shawms; amp 0 lets them go
//   drum(amp, hard)                  the nga
//   cymbal(i, amp, open)             1 the rolmo, 2 the silnyen; open 0 damped, 1 ringing
//   bell(amp, shake)                 the drilbu; shake: rung by shaking
//   voice(i, freq, amp, vowel, cons, chord)   the monks' voices
//   tune(drum_hz), space(x), level(x)

Engine_Cham : CroneEngine {
	var grp, bus, master, horns, gyalings, cymbals, bell, voices, drumHz = 62.5;

	*new { arg context, doneCallback;
		^super.new(context, doneCallback);
	}

	alloc {
		var s = context.server;

		// a dungchen, built harmonic by harmonic from the measured spectrum:
		// on its low note the second harmonic weak, the strongest the fourth
		// to the sixth, a bump near 1 kHz; on its upper note (a shade sharp
		// of the octave) the fundamental strong and the rest falling away.
		// More breath brightens it; the player's lips make it rough.
		SynthDef(\cham_horn, {
			var gate = \gate.kr(0), freq = \freq.kr(62).lag(0.09), amp = \amp.kr(0.3).lag(0.25), rough = \rough.kr(0.3);
			var up = \up.kr(0).lag(0.08);
			var env = EnvGen.kr(Env.asr(0.35, 1, 1.4, [3, -3]), gate);
			var press = env * amp;
			var blat = 1 + (0.6 * EnvGen.kr(Env.perc(0.04, 0.7), gate));
			var f = freq * (1 + LFNoise2.kr(4, 0.0035)) * (1 + (LFNoise1.kr(17, 0.004) * rough));
			var lowDb = [0, -11, -4, 4, -1, 3, 0, -7, -4, -10, -9, -10, -16, -13, -13, -10, -8, -13, -13, -13, -16, -14, -19, -14, -19, -19, -18, -17, -17, -18, -17, -24];
			var highDb = [0, -15, -17, -21, -21, -36, -28, -15, -17, -25, -29, -29, -31, -32, -32, -30];
			// as measured at the players' full breath (an amp of 0.45 here)
			var bright = ((press / 0.45).clip(0.3, 1.3).sqrt * blat).min(1.4);
			var lowH = (1..32), highH = (1..16);
			var low = Mix(SinOsc.ar(f * lowH, 0, lowDb.dbamp * (bright ** (lowH / 10))));
			var high = Mix(SinOsc.ar(f * 2.03 * highH, 0, highDb.dbamp * (bright ** (highH / 6))));
			var sig = (low * (1 - up)) + (high * up * 1.6);
			sig = sig * (1 + (LFNoise2.ar(30) * rough * 0.3));
			sig = sig * press * 0.08;
			// (Amplitude.ar, then to control rate: Amplitude.kr on an audio
			// input runs its times 64 times too fast)
			DetectSilence.kr(A2K.kr(Amplitude.ar(sig, 0.05, 0.5)) + Trig1.kr(gate, 0.5), 0.0001, 1.0, doneAction: 1);
			Out.ar(\out.kr(0), Pan2.ar(sig, \pan.kr(-0.3)));
		}).add;

		// a gyaling: a double reed in a conical wooden bore with a wide metal
		// bell, played with circular breathing so it never stops. Built on
		// two recordings (a pair at a rite in Nepal, a duet in Bhutan): its
		// strength sits in a band around 1.3-1.5 kHz whatever the note, the
		// fundamental some 20 dB under it, the upper harmonics still strong
		// to 5 kHz; no regular vibrato but a pitch that wanders a few cents,
		// quickly and slowly; and the reed's grain, a noise that pulses with
		// each cycle and a shimmer from one cycle to the next
		SynthDef(\cham_gyaling, {
			var gate = \gate.kr(0), freq = \freq.kr(430).lag(\glide.kr(0.035)), amp = \amp.kr(0.1).lag(0.08);
			var env = EnvGen.kr(Env.asr(0.12, 1, 0.4), gate);
			var wob = (LFNoise2.kr(2.5) * 0.0045) + (LFNoise1.kr(0.25) * 0.004);
			var f = freq * (1 + wob);
			var resp = Env([-18, -18, -24, -5, -11, -4, 0, 0, -3, -11, -12, -14, -18, -27, -24, -29, -38],
				[365, 76, 289, 150, 215, 229, 136, 340, 400, 400, 400, 300, 700, 1000, 1000, 6000]);
			var hs = (1..16);
			var amps = hs.collect({ |h| IEnvGen.kr(resp, (f * h).min(10000)).dbamp });
			var shimmer = 1 + (LFNoise1.ar(f * 0.5) * \grain.kr(0.04));
			var tone = Mix(SinOsc.ar(f * hs, 0, amps * ((f * hs) < 15000))) * shimmer;
			// the reed's noise, mostly above 2 kHz, where the recorded ones
			// were only 10-15 dB clearer than the noise between harmonics
			var rasp = BPF.ar(PinkNoise.ar(1), [1350, 2700, 4300], [0.9, 1.0, 1.0], [0.15, 1, 1.1]).sum
				* LFPulse.ar(f, 0, 0.35).lag(0.0004) * \rasp.kr(0.55);
			var sig = (tone * 0.3 + rasp) * env * amp;
			DetectSilence.kr(A2K.kr(Amplitude.ar(sig, 0.02, 0.3)) + Trig1.kr(gate, 0.3), 0.0001, 0.6, doneAction: 1);
			Out.ar(\out.kr(0), Pan2.ar(sig, \pan.kr(-0.6)));
		}).add;

		// the nga: a big double-headed drum on a pole, struck with a curved
		// padded stick; its membrane modes as measured
		SynthDef(\cham_drum, {
			var f0 = \freq.kr(62.5), amp = \amp.kr(0.4), hard = \hard.kr(0.5), ring = \ring.kr(2.5);
			var contact = 0.006 - (hard * 0.0035), att = contact * 0.3;
			var imp = Impulse.ar(0);
			var pulse = Decay2.ar(imp, att, contact) * (6.908 / ((contact - att) * SampleRate.ir));
			var f = f0 * (1 + (0.04 * hard * EnvGen.kr(Env([1, 0], [0.08], -4))));
			var ratios = [1, 1.56, 1.69, 2.0, 2.25, 2.5];
			var ramps = [1, 0.45, 0.3, 0.32, 0.18, 0.12] * [1, 1, 1, 0.7 + (0.5 * hard), 0.7 + (0.6 * hard), 0.6 + (0.8 * hard)];
			var sig = Mix(Ringz.ar(pulse * ramps, ratios * f, [1, 0.5, 0.42, 0.35, 0.28, 0.22] * ring));
			var slap = LPF.ar(WhiteNoise.ar(1), 700 + (hard * 1500)) * Decay2.ar(imp, 0.001, 0.025) * 0.35;
			Line.kr(0, 0, ring * 1.1, doneAction: 2);
			Out.ar(\out.kr(0), Pan2.ar((sig + slap) * amp, \pan.kr(-0.75)));
		}).add;

		// a pair of cymbals: the tones they ring on, a little different in
		// each, and the wash of noise; damped, the player presses them
		// together and they stop at once
		SynthDef(\cham_cymbal, {
			var trig = \t_strike.tr(0), amp = \amp.kr(0.2), open = \open.kr(1).lag(0.008), size = \size.kr(1);
			var t = T2A.ar(trig);
			var exc = (WhiteNoise.ar(1) * Decay2.ar(t, 0.0004, 0.004)) * amp;
			var fs = [421, 501, 576, 590, 656, 663, 744, 754, 1007, 1069, 1093, 1320, 1950, 2710] * size;
			var decs = ([5.5, 4.8, 4.6, 4.2, 4.0, 3.9, 3.2, 3.0, 3.6, 3.4, 3.2, 2.2, 1.1, 0.8] * open.max(0.04));
			var tones = Mix(Ringz.ar(exc, fs, decs, [1, 0.8, 1, 0.9, 1, 0.9, 0.6, 0.6, 1.0, 0.9, 0.9, 0.6, 0.3, 0.25] * 0.055));
			var wash = HPF.ar(WhiteNoise.ar(1), 2400) * Decay2.ar(t, 0.002, 0.12 + (open * 1.4)) * amp * 0.8;
			var clash = BPF.ar(WhiteNoise.ar(1), 4500, 1.2) * Decay2.ar(t, 0.0005, 0.03) * amp * 0.9;
			var sig = tones + wash + clash;
			DetectSilence.kr(A2K.kr(Amplitude.ar(sig, 0.01, 0.3)) + Trig1.kr(trig, 0.2), 0.00003, 0.5, doneAction: 1);
			Out.ar(\out.kr(0), Pan2.ar(sig, \pan.kr(-0.85)));
		}).add;

		// the drilbu: a small bronze hand bell, its modes measured on one: a
		// fundamental near 985 Hz that beats at 5 Hz and rings for twenty
		// seconds, and a bright crown of upper modes, the strongest near
		// 5.3 kHz, gone within a second; shaken, its clapper chatters
		SynthDef(\cham_bell, {
			var trig = \t_strike.tr(0), amp = \amp.kr(0.1), shake = \shake.kr(0), f = \freq.kr(985);
			var hits = T2A.ar(trig) + (Impulse.ar(13 + LFNoise1.kr(3, 3)) * shake * LFNoise1.kr(8).range(0.3, 1));
			var exc = Decay2.ar(hits, 0.0002, 0.0008) * amp * 3;
			// the fundamental swells for a few tenths of a second after the
			// stroke, as on the bell measured, then rings on
			var ratios = [2.947, 3.667, 3.99, 5.371, 6.386, 7.766, 9.40, 10.26];
			var amps = [4.5, 0.4, 0.56, 54, 5, 18, 11, 18] * 0.0016;
			var decs = [1.0, 3.0, 2.0, 0.4, 0.8, 0.65, 0.4, 0.65];
			var beats = [15.8, 0, 0, 20, 0, 14, 0, 35];
			var fund = (Formlet.ar(exc, f, 0.8, 20) + Formlet.ar(exc, f + 5, 0.8, 20)) * 0.0022;
			var sig = fund + Mix(Ringz.ar(exc, (ratios * f).min(15000), decs, amps))
				+ Mix(Ringz.ar(exc, (ratios * f + beats).min(15000), decs, amps * 0.8 * beats.sign));
			DetectSilence.kr(A2K.kr(Amplitude.ar(sig, 0.01, 0.3)) + Trig1.kr(trig + shake, 0.2), 0.00003, 0.5, doneAction: 1);
			Out.ar(\out.kr(0), Pan2.ar(sig, \pan.kr(-0.95)));
		}).add;

		// a monk's voice in the deep style, built harmonic by harmonic on a
		// recording of a monastery's chant: a pitch near the horns' (62 Hz),
		// the fundamental itself some 30 dB down, and the strength on one
		// high harmonic, the fifth on the dark vowels (o, u: the voice sounds
		// a chord, two octaves and a third over its note), the seventh and
		// eighth on the open ones (a, e, i), whose upper harmonics stay
		// strong. A consonant at each syllable; chord: the fifth rings out
		SynthDef(\cham_voice, {
			var gate = \gate.kr(0), freq = \freq.kr(62).lag(0.07), amp = \amp.kr(0.2).lag(0.06);
			var vowel = \vowel.kr(0), cons = \t_cons.tr(0), chord = \chord.kr(0).lag(0.5);
			var open = Select.kr(vowel, [0.08, 0, 1, 0.75, 0.9]).lag(0.07);
			var darkDb = [-32, -8, -12, -6, 0, -11, -9, -21, -15, -14, -25, -31, -32, -37, -37, -42, -40, -43, -40, -43, -44, -46, -48, -50];
			var openDb = [-28, -5, -9, -5, -3, -12, 0, -2, -4, -8, -13, -15, -17, -17, -17, -14, -14, -16, -18, -19, -20, -21, -22, -24];
			var hs = (1..24);
			var ring = hs.collect({ |h| if (h == 5) { 1 + (chord * 0.8) } { if ((h == 4) || (h == 6)) { 1 - (chord * 0.3) } { 1 } } });
			var amps = ((darkDb * (1 - open)) + (openDb * open)).dbamp * ring;
			var env = EnvGen.kr(Env.asr(0.08, 1, 0.25), gate);
			// the pitch wanders some ten cents, more on the open vowels, as
			// the recorded monks' did
			var f = freq * (1 + (LFNoise2.kr(2.2) * (0.008 + (open * 0.006))) + (LFNoise1.kr(0.3) * 0.005));
			// in a choir no harmonic is quite where another voice puts it: each
			// wanders on its own, which widens the lines as many throats do
			var spread = hs.collect({ |h| LFNoise2.kr(0.6 + (h * 0.07)) * (0.006 + (h * 0.0004)) });
			var tone = Mix(SinOsc.ar(f * hs * (1 + spread), 0, amps)) * (1 + (LFNoise1.ar(f * 0.5) * 0.16));
			// the breath through the glottis, pulsing with it: low on the dark
			// vowels, bright on the open ones
			var air = PinkNoise.ar(1);
			var breath = ((LPF.ar(BPF.ar(air, 650 + (open * 450), 1.4), 1600) * 2.4) + (BPF.ar(air, 2900 + (open * 700), 1.3) * (0.12 + (open * 3.5))))
				* LFPulse.ar(f, 0, 0.5).lag(0.001) * \breath.kr(0.6);
			var c = BPF.ar(WhiteNoise.ar(1), 3200, 0.8) * Decay2.ar(T2A.ar(cons), 0.002, 0.035) * 0.5;
			var sig = ((tone * 0.35) + breath) * env * amp + (c * amp);
			DetectSilence.kr(A2K.kr(Amplitude.ar(sig, 0.02, 0.3)) + Trig1.kr(gate + cons, 0.3), 0.0001, 0.6, doneAction: 1);
			Out.ar(\out.kr(0), Pan2.ar(sig, \pan.kr(-0.4)));
		}).add;

		// the courtyard's walls give it back
		SynthDef(\cham_master, {
			var sig = In.ar(\in.kr(0), 2);
			var wet = FreeVerb2.ar(sig[0], sig[1], 1, 0.78, 0.5);
			sig = sig + (wet * \space.kr(0.3));
			sig = Limiter.ar(LeakDC.ar(sig) * \level.kr(1), 0.95, 0.01);
			Out.ar(\out.kr(0), sig);
		}).add;

		s.sync;

		bus = Bus.audio(s, 2);
		grp = Group.tail(context.xg);
		s.sync;
		horns = [Synth.tail(grp, \cham_horn, [\out, bus, \pan, -0.15]), Synth.tail(grp, \cham_horn, [\out, bus, \pan, 0.05])];
		gyalings = [Synth.tail(grp, \cham_gyaling, [\out, bus, \pan, -0.55]), Synth.tail(grp, \cham_gyaling, [\out, bus, \pan, -0.45])];
		cymbals = [Synth.tail(grp, \cham_cymbal, [\out, bus, \pan, -0.85]), Synth.tail(grp, \cham_cymbal, [\out, bus, \pan, -0.7, \size, 1.18])];
		bell = Synth.tail(grp, \cham_bell, [\out, bus]);
		voices = Array.fill(3, { |i| Synth.tail(grp, \cham_voice, [\out, bus, \pan, -0.4 + (i * 0.25)]) });
		master = Synth.tail(context.xg, \cham_master, [\in, bus, \out, context.out_b]);
		s.sync;
		(horns ++ gyalings ++ cymbals ++ [bell] ++ voices).do({ |v| v.run(false) });

		// a voice that sleeps is woken in the same bundle that sets it, so it
		// cannot fall asleep again before it hears
		this.addCommand("horn", "iffff", { arg msg;
			var h = horns[(msg[1].asInteger - 1).clip(0, 1)];
			if (msg[3] > 0) {
				s.makeBundle(nil, { h.set(\freq, msg[2], \amp, msg[3], \rough, msg[4], \up, msg[5], \gate, 1); h.run(true) });
			} { h.set(\gate, 0) };
		});

		this.addCommand("gyaling", "iff", { arg msg;
			var g = gyalings[(msg[1].asInteger - 1).clip(0, 1)];
			if (msg[3] > 0) {
				s.makeBundle(nil, { g.set(\freq, msg[2], \amp, msg[3], \gate, 1); g.run(true) });
			} { g.set(\gate, 0) };
		});

		this.addCommand("drum", "ff", { arg msg;
			Synth.head(grp, \cham_drum, [\out, bus, \freq, drumHz, \amp, msg[1], \hard, msg[2]]);
		});

		this.addCommand("cymbal", "iff", { arg msg;
			var cy = cymbals[(msg[1].asInteger - 1).clip(0, 1)];
			s.makeBundle(nil, { cy.set(\amp, msg[2], \open, msg[3], \t_strike, 1); cy.run(true) });
		});

		// damp the cymbals (pressed together) without striking
		this.addCommand("damp", "i", { arg msg;
			cymbals[(msg[1].asInteger - 1).clip(0, 1)].set(\open, 0);
		});

		this.addCommand("bell", "ff", { arg msg;
			s.makeBundle(nil, { bell.set(\amp, msg[1], \shake, msg[2], \t_strike, 1); bell.run(true) });
		});

		this.addCommand("voice", "ifffff", { arg msg;
			var v = voices[(msg[1].asInteger - 1).clip(0, 2)];
			if (msg[3] > 0) {
				s.makeBundle(nil, {
					v.set(\freq, msg[2], \amp, msg[3], \vowel, msg[4], \chord, msg[6], \gate, 1);
					if (msg[5] > 0) { v.set(\t_cons, 1) };
					v.run(true);
				});
			} { v.set(\gate, 0) };
		});

		this.addCommand("tune", "f", { arg msg; drumHz = msg[1] });
		this.addCommand("space", "f", { arg msg; master.set(\space, msg[1]) });
		this.addCommand("level", "f", { arg msg; master.set(\level, msg[1]) });
	}

	free {
		if (master.notNil) { master.free; master = nil };
		if (grp.notNil) { grp.free; grp = nil };
		if (bus.notNil) { bus.free; bus = nil };
	}
}
