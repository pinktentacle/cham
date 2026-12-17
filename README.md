# cham

![the opening](screenshots/opening.png)

The ritual music of a Tibetan monastery, in its courtyard on a feast day.
Press K3: the umdze, the master of the rite, sounds his cymbals in a roll
that quickens like a bouncing ball, and the rite begins. The dungchen, the
long copper horns lying across the court, sound their call, low and rough,
the pair breathing in turn so the sound never stops; the monks recite over
the great drum and the cymbals; black hat dancers whirl in the court to
the drum, the gyaling above them; the horns call again; a last roll, three
strokes, and silence. You lead it as the umdze does: roll to move on, call
the horns, choose the next part, set the pace and the strength.

## Install

- **norns-js**: open the scripts store (the bag button, top right), find it on the *made for
  norns-js* shelf, press **get**, then **restart** when the page asks.
- **norns**: in maiden, `;install https://github.com/pinktentacle/cham`,
  then SYSTEM > RESTART once so its engine is loaded.

## Play

| | |
|---|---|
| K3 | the cymbals' roll: the rite begins, or moves on to its next part |
| K2 | the horns sound |
| E1 | the part to go to at the next roll (you lead from there) |
| E2 | the pace: the drum's strokes a minute |
| E3 | soft or loud |
| K1 + K2 | the voices, on or off |
| K1 + K3 | the end (a last roll, three strokes); when silent, begin with the prayer |
| K1 + E1 | page: the courtyard, the notation |

**The courtyard page** is the first: the monastery's front, the long horns lying across the court from the left, and the two black hat dancers on the paving. Here the horns are sounding the call.

![the call: the horns sounding across the court](screenshots/court.png)

**The notation page** shows the rite going by: what has sounded to the
left of the line, what is coming to the right. The horns as bars (raised
for their upper note), the gyaling's melody, the voices' syllables (falling
at the end of a verse, thick where the chord sounds), the cymbals (rings
when they are left open, ticks when damped), the drum (a dot as big as the
stroke). The name of the part and the pace are at the top.

Here it is during the prayer: the drum strikes on every pulse, the voices are the dashes, and the cymbals the dots and the ring.

![the notation: what has sounded and what is coming](screenshots/notation.png)

## How it plays

**The rite** leads itself unless you take over: the call, the prayer, the
dance, the call again, the end, about seven minutes. Each part ends with
the umdze's roll: strokes coming closer and closer, gathering, a breath,
and the great stroke on which the next part begins.

- **the call** — the horns lead: short blasts and long tones, the second
  horn joining under the first, now and then the leap to the upper note;
  the cymbals crash as a blast begins and patter quicker and quicker in the
  gaps; the gyaling hold their tone above, flicking up a step now and
  then, turning quickly over the steps above
- **the prayer** — the great drum every stroke, the silnyen ringing with
  it, the pulse swinging a little, long then short; the monks recite three
  syllables to the stroke, in verses of eight strokes, the last falling a
  step and held while the deep voices' chord comes out (one harmonic
  singled out of each voice, so that one voice sounds two notes); the bell
  shaken at the verse's end
- **the dance** — cycles of eight strokes, the drum and the two pairs of
  cymbals in a pattern, the gyaling's phrases over them; the dancers step,
  hop on the fourth, spin at the end of the cycle, raise their arms at the
  great stroke and bow at the end

During the dance the dancers move to the drum on the courtyard page: they step, hop, spin and raise their arms.

![the dance](screenshots/dance.png)

**The sound.** The dungchen, the great drum and the cymbals were set
against a recording of monks at their rite. The horns are built harmonic
by harmonic from it: on their low note (62 Hz, the pair a little less
than a hertz apart, so they beat slowly) the second harmonic weak, the
strongest the fourth to the sixth, a bump of brightness near 1 kHz; their
upper note a shade sharp of the octave, its fundamental strong. The drum
is a low membrane at 62.5 Hz ringing two and a half seconds, its modes as
measured; the cymbals ring on the tones measured between 420 Hz and
1.3 kHz over a wash of noise. The prayer's pace (a stroke every 1.36 s)
and the length of the call and of the prayer come from the same
recording.

The gyaling, the voices and the bell were set against other recordings.
The gyaling, from a pair heard at a monastery's rite in Nepal and a duet
at a monastery in Bhutan: its strength sits in a band around 1.3 to
1.5 kHz whatever the note, its fundamental some twenty decibels under it,
the reed's rasp in the upper harmonics; no regular vibrato, but a pitch
that wanders by a few cents, the pair a few cents apart so they beat
slowly; its steps of 170 to 180 cents, between a semitone and a tone,
around the horns' seventh harmonic; it holds a tone for seconds, flicks a
step up for a tenth of a second, turns quickly over the steps above,
trills; it sits well under the horns. The voices, from a monastery's deep chant: a note near
the horns' own, the fundamental itself thirty decibels down, the strength
on the fifth harmonic for the dark vowels (the chord: two octaves and a
third over the note) and on the seventh and eighth for the open ones; the
monks a little more than one percent apart, each voice's pitch wandering
by some ten cents, and no harmonic quite where another throat puts it, so
the lines are broad; the breath through the glottis heard between the
harmonics, low on the dark vowels, bright on the open ones. The bell, from a drilbu: a
fundamental near 985 Hz that beats at 5 Hz, swells after the stroke and
rings for twenty seconds, under a bright crown of modes up to 10 kHz, the
strongest near 5.3 kHz, gone within a second.

The voices sing no words, only vowels and consonants; the rite here is
music to listen to, not a liturgy.

**Grid** (optional): the top row chooses the part (1 to 3), rolls (5),
calls the horns (7), turns the voices (9) and the gyaling (11) through
auto, on and off, chooses who leads (14), begins or ends (16). Rows 3 to 6
are pads to strike yourself: the drum, the rolmo, the silnyen, the bell
(further right, harder). The bottom row shows the pulse. On a grid of 64:
the roll, the horns and begin or end are 5, 6 and 8, then on the second row
the voices (1), the gyaling (3) and who leads (8); the pads are the same
rows, the pulse the last two. On a grid of 256 each pad has three rows: the
drum from a soft to a hard beater, the cymbals from ringing to damped, the
bell struck on the first, shaken on the two others.

**MIDI**: a drum kit plays the instruments: the bass drum the great drum,
crash and snare the rolmo, the hi-hat the silnyen, the ride or the open
hi-hat the bell, a low tom the horns, a clap the roll. The mod wheel
(CC 1) is soft or loud, CC 2 the pace. The drum, the cymbals and the horns
can go out as notes (*midi out*).

## Parameters

- **the rite** — who leads (the rite or you), the part, the pace, soft or
  loud, the voices and the gyaling (auto, on, off)
- **the sound** — the horns' note, the drum's note, the voices' pitch (as
  a ratio of the horns'), the level of each instrument, the courtyard's
  echo, level
- **midi** — devices, channels, what goes out

## Licence

MIT. The engine and the images (drawn by `tools/cham/scene.py`) are this
script's own.
