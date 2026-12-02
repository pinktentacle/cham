-- the patterns of the rite: the cymbals' roll that quickens like a bouncing
-- ball, the drum and cymbal strokes of the prayer and of the dance, the
-- monks' recitation, the gyaling's ornamented melody.

local R = {}

-- a little random generator of our own, so a seed gives the same rite
function R.rng(seed)
  local s = (seed or 1) % 2147483647
  if s <= 0 then s = s + 2147483646 end
  return function(a, b)
    s = (s * 16807) % 2147483647
    local u = (s - 1) / 2147483646
    if a == nil then return u end
    if b == nil then return math.floor(u * a) + 1 end
    return a + math.floor(u * (b - a + 1))
  end
end

-- the roll: strokes closer and closer, each gap a fraction of the last, as
-- a ball bouncing to rest (but louder, not softer: the roll gathers), then
-- a pause and the great stroke. Returns { {dt, amp, open} ... }, the last
-- one the great stroke, and the roll's length.
function R.roll(first, ratio, rnd)
  local out, t, gap = {}, 0, first
  local n = 0
  while gap > 0.055 and n < 40 do
    n = n + 1
    local a = 0.45 + 0.4 * math.min(1, n / 12)
    out[#out + 1] = { t, a, n < 4 and 0.6 or 0.25 }
    t = t + gap
    gap = gap * ratio * (0.97 + 0.06 * (rnd and rnd() or 0.5))
  end
  -- the last flurry, as fast as the hands go, then the breath before the stroke
  for _ = 1, 5 do
    out[#out + 1] = { t, 0.8, 0.15 }
    t = t + 0.055
  end
  t = t + 0.45
  out[#out + 1] = { t, 1.25, 1 }
  return out, t
end

-- the recitation: syllables on a reciting tone, three to a stroke of the
-- drum; vowels as the words would give them, most often o, a, u; at the
-- end of a verse the voice falls a step and holds, and the deep voices'
-- chord comes out. vowels: 0 o, 1 u, 2 a, 3 e, 4 i
local VOWELS = { 0, 0, 2, 2, 1, 1, 0, 3, 2, 4, 1, 0 }

function R.verse(pulses, rnd)
  local out = {}
  for p = 1, pulses do
    local last = p == pulses
    for k = 1, 3 do
      local s = { pulse = p, k = k, vowel = VOWELS[rnd(#VOWELS)], cons = rnd() < 0.8, fall = 0, hold = false }
      if last then
        s.fall = (k == 1) and 0 or -1
        s.hold = k == 3
        s.vowel = (k == 3) and 0 or s.vowel
      elseif p == pulses - 1 and k == 3 then
        s.fall = 0.5 -- a little lift before the fall
      end
      out[#out + 1] = s
    end
  end
  return out
end

-- the prayer's strokes: the drum on every pulse, the closed cymbals with
-- it, open at the verse's end; a double stroke now and then
function R.prayer_pulse(p, pulses, rnd)
  -- the silnyen are left to ring between the strokes, as on the recording
  local ev = { drum = 0.8, cym = { 2, 0.6, 0.55 } }
  if p == 1 then ev.drum = 1.0 end
  if p == pulses then
    ev.cym = { 1, 0.9, 1 }
    ev.bell = true
  elseif rnd() < 0.15 then
    ev.double = true
  end
  return ev
end

-- the dance: a cycle of eight pulses. The drum: strong on the first, then
-- a pattern; the rolmo open on the first and the fifth, the silnyen closed
-- on the others; the dancer hops on the fourth and spins at the end.
R.DANCE = {
  drum = { 1.0, 0, 0.6, 0.5, 0.85, 0.45, 0.7, 0.6 },
  cym = { { 1, 1.0, 1 }, { 2, 0.4, 0.12 }, { 2, 0.5, 0.12 }, false, { 1, 0.8, 0.8 }, { 2, 0.4, 0.12 }, { 2, 0.55, 0.12 }, { 2, 0.65, 0.2 } },
  move = { "step", "step", "step", "hop", "step", "step", "spin", "spin" },
}

-- the gyaling's tones, as multiples of the horns' note. A duet recorded at
-- a monastery in Bhutan moved by steps of 170 to 180 cents, between a
-- semitone and a tone: 389, 431, 475 and 514 Hz, which are these steps
-- around the horns' seventh harmonic (the home); it held a tone for
-- seconds, and ornamented the upper ones with quick flicks and turns.
R.GYALING = { 7 * 2 ^ (-350 / 1200), 7 * 2 ^ (-177 / 1200), 7, 7 * 2 ^ (168 / 1200), 7 * 2 ^ (305 / 1200) }
R.HOME = 3

-- a phrase of n beats, in the gyaling's way: { {beat offset, degree,
-- ornament, beats} ... }; ornaments "flick" (a step up for a tenth of a
-- second), "turn" (a quick flourish over the two steps above), "trill"
function R.phrase(beats, rnd, home)
  home = home or R.HOME
  local out, b = {}, 0
  while b < beats do
    local r = rnd()
    if r < 0.4 then
      -- the long home tone, flicked up near its end
      local len = math.min(beats - b, ({ 2, 3, 3, 4 })[rnd(4)])
      out[#out + 1] = { b, home, rnd() < 0.7 and "flick" or nil, len }
      b = b + len
    elseif r < 0.65 then
      -- the step above, held and ornamented
      local len = math.min(beats - b, ({ 1, 2, 2, 3 })[rnd(4)])
      out[#out + 1] = { b, home + 1, (rnd() < 0.6) and "turn" or "trill", len }
      b = b + len
    elseif r < 0.88 then
      -- the step below, held
      local len = math.min(beats - b, ({ 2, 2, 3 })[rnd(3)])
      out[#out + 1] = { b, home - 1, nil, len }
      b = b + len
    else
      local len = math.min(beats - b, 1)
      out[#out + 1] = { b, home - 2, nil, len }
      b = b + len
    end
  end
  out[#out][2] = home
  out[#out][3] = nil
  return out
end

-- the horns in the call: blasts and long tones, the pair breathing in turn.
-- Returns { {start, length, horn, octave} ... } over about dur seconds.
function R.horn_call(dur, rnd)
  local out, t, h = {}, 0, 1
  while t < dur do
    local long = rnd() < 0.35
    local len = long and (6 + rnd() * 6) or (1.8 + rnd() * 1.6)
    local up = long and rnd() < 0.4
    out[#out + 1] = { t, len, h, up and 1 or 0 }
    if long then
      -- the other horn joins under it, so the pair sounds together
      out[#out + 1] = { t + 0.6 + rnd() * 1.2, len - 1.2, 3 - h, 0 }
    end
    t = t + len + (long and 1.2 or 0.9) + rnd() * 1.4
    h = 3 - h
  end
  return out
end

return R
