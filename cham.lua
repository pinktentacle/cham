-- cham
-- the ritual music of a
-- Tibetan monastery
--
-- K3 the cymbals' roll: the
--   rite begins, or moves on
-- K2 the horns
-- E1 the next part
-- E2 tempo E3 soft / loud
-- K1+K2 the voices
-- K1+K3 the end / begin softly
-- K1+E1 page
--
-- grid: parts, roll, horns,
--   and pads to strike
-- midi: drum, cymbals, bell

engine.name = "Cham"

local L = include("lib/layout")
local R = include("lib/rite")
local Splash = include("lib/splash")
local splash_t0 = nil      -- the opening plays until splash_t0 + Splash.DUR, or a key

local function splashing()
  return splash_t0 ~= nil and util.time() < splash_t0 + Splash.DUR
end
local function skip_splash()
  if splashing() then splash_t0 = nil; return true end
  return false
end

local g = grid.connect()
-- the grid's keys across and down: 8 x 8, 16 x 8 or 16 x 16
local function grid_size()
  local c, r = g.cols or 0, g.rows or 0
  return c > 0 and math.min(c, 16) or 16, r > 0 and math.min(r, 16) or 8
end
local m_in, m_out

-- ------------------------------------------------------------------------
-- the parts of the rite. Their tempos are the drum's strokes a minute: the
-- prayer's was measured from a recording of monks at their rite (a stroke
-- every 1.36 s), as was the call's pace between the horns' blasts.

local SECTIONS = {
  { name = "the call", tempo = 42, dyn = 0.8 },
  { name = "the prayer", tempo = 44, dyn = 0.62 },
  { name = "the dance", tempo = 66, dyn = 0.78 },
}

-- the rite when it leads itself: the call, the prayer, the dance, the call
-- again and the end (the parts' lengths in seconds, the first and the
-- second measured on the same recording)
local RITE = {
  { sec = 1, dur = 80 },
  { sec = 2, dur = 150 },
  { sec = 3, dur = 110 },
  { sec = 1, dur = 55 },
}
local LEADS = { "the rite", "you" }
local AUTO3 = { "auto", "on", "off" }

local AMP = { horn = 0.55, gyaling = 0.028, drum = 0.7, rolmo = 0.55, silnyen = 0.45, bell = 0.08, voice = 0.22 }

-- ------------------------------------------------------------------------
-- state

local mode = "rest" -- rest, play
local cur = 1
local want_sec       -- the part to go to after the next roll
local want_roll, want_end = false, false
local tempo, dyn, tempo_t, dyn_t = 42, 0.8, 42, 0.8
local T = 0           -- when the next unit starts
local sec_t0 = 0      -- when the part began
local rite_i          -- the rite's part, when it leads
local unit_n = 0      -- units played in this part
local rnd = R.rng(108)
local verse, verse_i = nil, 0
local call_q = {}
local gy_phrase, gy_deg = nil, 3
local k1 = false
local page = 1
local PAGES = { "court", "notation" }
local msg, msg_until
local marks = {}      -- what was and will be played, for the screen
local last = {}       -- last stroke time by kind
local dancers = {}
local breath = {}
local grid_dirty = true

local function say(s, dur)
  msg = s
  msg_until = util.time() + (dur or 1.6)
end

local function leader() return LEADS[params:get("leads")] end

-- ------------------------------------------------------------------------
-- the strokes waiting for their moment, sent from the script's clock

local queue = {}
local function sched(t, f)
  local i = #queue
  while i > 0 and queue[i].t > t do i = i - 1 end
  table.insert(queue, i + 1, { t = t, f = f })
end

local function dispatcher()
  while true do
    local e = queue[1]
    if not e then
      clock.sleep(0.004)
    else
      local w = e.t - util.time()
      if w > 0.0012 then
        clock.sleep(math.min(w - 0.0008, 0.02))
      else
        table.remove(queue, 1)
        e.f()
      end
    end
  end
end

local function mark(t, kind, a, b, c)
  marks[#marks + 1] = { t = t, kind = kind, a = a, b = b, c = c }
end

local function midi_note(note, vel, t)
  if not m_out or params:get("midi_out") < 2 then return end
  local ch = params:get("midi_ch")
  sched(t, function()
    m_out:note_on(note, util.clamp(math.floor(vel), 1, 127), ch)
    clock.run(function() clock.sleep(0.15) m_out:note_off(note, 0, ch) end)
  end)
end

local function gain(d) return 0.25 + 0.75 * d end

-- the instruments ------------------------------------------------------

local function drum(t, a, hard)
  local amp = a * AMP.drum * params:get("drum_lvl")
  local h = hard or 0.5
  sched(t, function() engine.drum(amp, h) end)
  mark(t, "drum", a)
  midi_note(36, 30 + 97 * math.min(1, a), t)
end

local function cym(t, which, a, open)
  local amp = a * (which == 1 and AMP.rolmo or AMP.silnyen) * params:get("cym_lvl")
  sched(t, function() engine.cymbal(which, amp, open) end)
  mark(t, which == 1 and "rolmo" or "silnyen", a, open)
  midi_note(which == 1 and 49 or 42, 30 + 97 * math.min(1, a), t)
end

local function bell(t, a, shake)
  local amp = a * AMP.bell * params:get("bell_lvl")
  sched(t, function() engine.bell(amp, shake) end)
  if shake > 0 then sched(t + 1.6, function() engine.bell(0, 0) end) end
  mark(t, "bell", a)
end

local function horn_hz() return params:get("horn_hz") end

-- a horn note of len seconds; up: the upper note, a shade sharp of the octave
local function horn(t, i, len, a, up)
  -- the pair a little less than a hertz apart, as measured
  local f = horn_hz() * (i == 2 and 1.011 or 1)
  local amp = a * AMP.horn * params:get("horn_lvl")
  local rough = up and 0.15 or 0.35
  sched(t, function() engine.horn(i, f, amp, rough, up and 1 or 0) end)
  sched(t + len, function() engine.horn(i, 0, 0, 0, 0) end)
  mark(t, "horn", i, len, up)
  midi_note(36 + 12 + (up and 12 or 0), 30 + 90 * a, t)
end

local function gyaling_on(s)
  local v = AUTO3[params:get("gyaling")]
  if v == "auto" then return s ~= 2 end
  return v == "on"
end

local function voices_on(s)
  local v = AUTO3[params:get("voices")]
  if v == "auto" then return s == 2 end
  return v == "on"
end

local function gyaling(t, deg, len, a, orn)
  local f = horn_hz() * R.GYALING[deg]
  local amp = a * AMP.gyaling * params:get("gyaling_lvl")
  local function both(tt, ff, aa)
    sched(tt, function()
      engine.gyaling(1, ff, aa)
      -- the second a few cents off the first, so the pair beats slowly as
      -- the recorded ones did on a held tone (about 2 Hz on the second
      -- harmonic)
      engine.gyaling(2, ff * 1.0025, aa * 0.9)
    end)
  end
  -- the steps above, where the flicks, the turns and the trills go
  local up = horn_hz() * R.GYALING[math.min(#R.GYALING, deg + 1)]
  local up2 = horn_hz() * R.GYALING[math.min(#R.GYALING, deg + 2)]
  if orn == "trill" then
    -- a short trill on the step above, then the held tone (never long)
    both(t, f, amp)
    local k, t1 = 0, t + math.min(len * 0.5, 0.4)
    while k < 10 and k * 0.09 < math.min(1.4, len * 0.5) do
      both(t1 + k * 0.09, (k % 2 == 0) and up or f, amp)
      k = k + 1
    end
    both(t1 + k * 0.09, f, amp)
  elseif orn == "turn" then
    -- a quick flourish over the two steps above, as the duet played them
    both(t, f, amp)
    local t1 = t + math.min(len * 0.6, 1.2)
    local seq = { up, up2, up, f, up, f }
    for i, ff in ipairs(seq) do both(t1 + (i - 1) * 0.07, ff, amp) end
  elseif orn == "flick" then
    -- up for a tenth of a second near the end of the held tone, and back
    both(t, f, amp)
    both(t + len * 0.75, up, amp)
    both(t + len * 0.75 + 0.1, f, amp)
  else
    both(t, f, amp)
  end
  mark(t, "gy", deg, len)
end

local function gyaling_stop(t)
  sched(t, function()
    engine.gyaling(1, 0, 0)
    engine.gyaling(2, 0, 0)
  end)
end

-- a syllable sung by the three voices, a little apart
local VOICE_DETUNE = { 1, 1.011, 0.989 } -- the chant's voices were about this far apart
local function syllable(t, f, a, vowel, cons, chord, len)
  local amp = a * AMP.voice * params:get("voice_lvl")
  for i = 1, 3 do
    local ti = t + (i - 1) * 0.012
    sched(ti, function() engine.voice(i, f * VOICE_DETUNE[i], amp, vowel, cons and 1 or 0, chord) end)
  end
  mark(t, "syl", f, len, chord)
end

local function voices_stop(t)
  sched(t, function() for i = 1, 3 do engine.voice(i, 0, 0, 0, 0, 0) end end)
end

local function vis(t, kind, a)
  mark(t, "vis", kind, a)
end

-- ------------------------------------------------------------------------
-- the parts: each plays one unit (a pulse, or a phrase of the horns) and
-- says when the next one starts

local function pulse_len() return 60 / tempo end

local function play_call(T0)
  -- the horns lead; the cymbals crash as each blast begins, roll softly in
  -- the gaps; the gyaling holds its melody over them
  if #call_q == 0 then call_q = R.horn_call(40, rnd) end
  local e = table.remove(call_q, 1)
  local nxt = call_q[1]
  local scale = 42 / tempo
  local start, len = 0, e[2]
  local gap = nxt and math.max(0.8, (nxt[1] - e[1]) * scale - len) or 1.5
  local ga = gain(dyn)
  horn(T0, e[3], len, ga, e[4] == 1)
  if not (nxt and nxt[1] - e[1] < 1.5) then
    cym(T0, 1, ga * 1.1, 1)
    drum(T0, ga, 0.7)
    vis(T0, "raise")
  end
  -- in the gap: a few strokes quickening into the next blast
  if gap > 1.4 then
    local tt, d = T0 + len + 0.2, math.min(0.9, gap / 3)
    while tt < T0 + len + gap - 0.15 and d > 0.06 do
      cym(tt, 2, ga * 0.6, 0.3)
      tt = tt + d
      d = d * 0.72
    end
    drum(T0 + len + gap * 0.5, ga * 0.6, 0.4)
  end
  -- the gyaling: a note for this blast
  if gyaling_on(1) then
    if not gy_phrase or #gy_phrase == 0 then gy_phrase = R.phrase(6, rnd) end
    local p = table.remove(gy_phrase, 1)
    gyaling(T0 + 0.3, p[2], len + gap, ga, p[3])
  end
  vis(T0, "step")
  return T0 + len + gap
end

local function play_prayer(T0)
  local P = pulse_len()
  if not verse or verse_i >= #verse / 3 then
    verse = R.verse(8, rnd)
    verse_i = 0
  end
  verse_i = verse_i + 1
  local p = verse_i
  local ev = R.prayer_pulse(p, 8, rnd)
  local ga = gain(dyn)
  -- the pulses swing a little, long then short, as the monks' did
  local swing = (p % 2 == 1) and 0.08 or -0.08
  local len = P * (1 + swing) * (p == 8 and 1.25 or 1)
  drum(T0, ev.drum * ga, 0.45)
  if ev.double then drum(T0 + P * 0.33, ev.drum * ga * 0.55, 0.3) end
  local c = ev.cym
  cym(T0, c[1], c[2] * ga, c[3])
  if c[3] < 0.5 then sched(T0 + 0.2, function() engine.damp(c[1]) end) end
  if ev.bell then bell(T0 + P * 0.5, ga, 1) end
  -- the voices: three syllables to the stroke
  if voices_on(2) then
    local f0 = horn_hz() * params:get("voice_ratio")
    for k = 1, 3 do
      local s = verse[(p - 1) * 3 + k]
      local t = T0 + (k - 1) * len / 3 + 0.02
      local f = f0 * 2 ^ (s.fall * 2 / 12)
      syllable(t, f, ga * (k == 1 and 1 or 0.85), s.vowel, s.cons, s.hold and 1 or 0, len / 3)
    end
  else
    voices_stop(T0)
  end
  vis(T0, (p == 8) and "bow" or "stand")
  return T0 + len
end

local function play_dance(T0)
  local P = pulse_len()
  unit_n = unit_n + 1
  local b = ((unit_n - 1) % 8) + 1
  local ga = gain(dyn)
  local d = R.DANCE.drum[b]
  if d > 0 then drum(T0, d * ga, 0.55) end
  local c = R.DANCE.cym[b]
  if c then
    cym(T0, c[1], c[2] * ga, c[3])
    if c[3] < 0.5 then sched(T0 + P * 0.4, function() engine.damp(c[1]) end) end
  end
  -- an off-beat stroke now and then
  if b == 6 and rnd() < 0.5 then drum(T0 + P * 0.5, ga * 0.4, 0.3) end
  if gyaling_on(3) then
    if b == 1 then gy_phrase = R.phrase(8, rnd) end
    for _, n in ipairs(gy_phrase or {}) do
      if n[1] == b - 1 then gyaling(T0, n[2], n[4] * P, ga, n[3]) end
    end
  end
  vis(T0, R.DANCE.move[b])
  return T0 + P
end

local PLAY = { play_call, play_prayer, play_dance }

-- the roll that moves the rite on: the umdze's cymbals, the drum under them
local function play_roll(T0)
  local strokes, len = R.roll(0.8 * (44 / math.max(30, tempo)) ^ 0.5, 0.84, rnd)
  local ga = gain(math.max(dyn, 0.6))
  for i, s in ipairs(strokes) do
    local last_one = i == #strokes
    cym(T0 + s[1], 1, s[2] * ga, s[3])
    if i % 3 == 1 or last_one then drum(T0 + s[1], (last_one and 1.2 or 0.5) * ga, last_one and 0.9 or 0.4) end
  end
  vis(T0 + len, "raise")
  return T0 + len + 0.25
end

-- the end: a last roll, three strokes slowing, the horns' last long note
local function play_end(T0)
  local t = play_roll(T0)
  local ga = gain(math.max(dyn, 0.6))
  for i, d in ipairs({ 1.6, 2.3, 3.2 }) do
    cym(t, 1, ga * (1.1 - i * 0.15), 1)
    drum(t, ga * (1.1 - i * 0.15), 0.6)
    t = t + d
  end
  horn(T0 + 0.5, 1, t - T0 + 3, ga, false)
  horn(T0 + 1.5, 2, t - T0 + 2, ga * 0.9, false)
  gyaling_stop(t)
  voices_stop(T0)
  bell(t, ga, 1)
  vis(t, "bow")
  return t + 5
end

-- ------------------------------------------------------------------------
-- the conductor

local LOOK = 0.3

local function lead_to(t, d)
  if t then
    tempo_t = util.clamp(t, 20, 120)
    params:set("tempo", math.floor(tempo_t + 0.5), true)
  end
  if d then
    dyn_t = util.clamp(d, 0, 1)
    params:set("dynamics", math.floor(dyn_t * 100 + 0.5), true)
  end
end

local function enter(s)
  cur = s
  sec_t0 = T
  unit_n = 0
  verse, verse_i = nil, 0
  call_q = {}
  gy_phrase = nil
  lead_to(SECTIONS[s].tempo, SECTIONS[s].dyn)
  params:set("section", s, true)
  if not gyaling_on(s) then gyaling_stop(T) end
  if not voices_on(s) then voices_stop(T) end
  say(SECTIONS[s].name, 2)
end

local function next_part()
  if leader() == "the rite" and rite_i then
    rite_i = rite_i + 1
    if RITE[rite_i] then return RITE[rite_i].sec end
    return nil
  end
  return want_sec or cur
end

local function conductor()
  while true do
    if mode ~= "play" then
      clock.sleep(0.05)
    else
      local wait = (T - LOOK) - util.time()
      if wait > 0 then clock.sleep(wait) end
      if mode == "play" then
        tempo = tempo + (tempo_t - tempo) * 0.3
        dyn = dyn + (dyn_t - dyn) * 0.3
        -- the rite moves on by itself when a part has had its time
        if leader() == "the rite" and rite_i and not want_roll and not want_end then
          local r = RITE[rite_i]
          if r and T - sec_t0 > r.dur then
            if RITE[rite_i + 1] then want_roll = true else want_end = true end
          end
        end
        if want_end then
          want_end = false
          local done = play_end(T)
          T = done
          clock.run(function()
            clock.sleep(math.max(0, done - util.time()))
            if mode == "ending" and T == done then
              mode = "rest"
              rite_i = nil
              say("the rite is done", 2.5)
            end
          end)
          mode = "ending"
        elseif want_roll then
          want_roll = false
          T = play_roll(T)
          local s = next_part()
          want_sec = nil
          if s then enter(s) else want_end = true end
        else
          T = PLAY[cur](T)
        end
      end
    end
  end
end

local function begin(soft)
  if mode ~= "rest" then return end
  mode = "play"
  T = util.time() + 0.3
  rite_i = nil
  if leader() == "the rite" then
    rite_i = soft and 2 or 1
    cur = RITE[rite_i].sec
  else
    cur = want_sec or cur
  end
  want_sec = nil
  enter(cur)
  if soft then
    say("the prayer begins", 1.6)
  else
    -- the rite opens with the cymbals' roll
    T = play_roll(T)
    sec_t0 = T
  end
end

local function roll_now()
  if mode == "rest" then begin(false) return end
  if mode == "play" and not want_end then
    want_roll = true
    say("the roll", 1)
  end
end

local function finish()
  if mode == "play" then
    want_end = true
    say("to the end", 1.6)
  end
end

local function horns_now()
  local t = util.time() + 0.05
  local ga = gain(math.max(dyn, 0.5))
  local long = rnd() < 0.5
  local len = long and 6 or 2.5
  horn(t, 1, len, ga, false)
  horn(t + 0.5, 2, len - 0.5, ga * 0.9, long and rnd() < 0.5)
  if mode == "rest" then cym(t, 1, ga, 1) end
  say("the horns", 1)
end

local function set_section(i)
  i = util.clamp(i, 1, #SECTIONS)
  if leader() == "the rite" and mode == "play" then
    params:set("leads", 2, true)
    rite_i = nil
  end
  if mode == "play" then
    want_sec = (i ~= cur) and i or nil
    say(SECTIONS[i].name .. " after the roll", 1.6)
  else
    cur = i
    want_sec = nil
    lead_to(SECTIONS[i].tempo, SECTIONS[i].dyn)
    tempo, dyn = tempo_t, dyn_t
    say(SECTIONS[i].name, 1.2)
  end
end

-- ------------------------------------------------------------------------
-- drawing

local IMG = {}
local function img(name)
  if IMG[name] == nil then
    local ok, im = pcall(screen.load_png, norns.state.path .. "img/" .. name .. ".png")
    IMG[name] = ok and im or false
  end
  return IMG[name] or nil
end

local function lv(v) return util.clamp(math.floor(v + 0.5), 0, 15) end

-- what the screen does with the marks as their moments come
local function process_marks(now)
  local keep = {}
  for _, m in ipairs(marks) do
    if m.t <= now and not m.done then
      m.done = true
      if m.kind == "vis" then
        for _, d in ipairs(dancers) do
          d.move, d.move_t = m.a, m.t
          if m.a == "step" then d.side = -d.side end
        end
      elseif m.kind == "syl" then
        if #breath < 24 then
          breath[#breath + 1] = { x = 18 + math.random(0, 10), y = 27, age = 0 }
        end
      else
        last[m.kind] = { t = m.t, a = m.a, b = m.b }
      end
    end
    if m.t > now - 12 then keep[#keep + 1] = m end
  end
  marks = keep
end

local function draw_drum(now)
  local D = L.drum
  local hit = last.drum and now - last.drum.t < 0.12
  screen.level(hit and 11 or 6)
  screen.move(D.x + D.r, D.y)
  screen.circle(D.x, D.y, D.r)
  screen.fill()
  screen.level(hit and 15 or 9)
  screen.move(D.x + D.r - 1, D.y)
  screen.circle(D.x, D.y, D.r - 1.5)
  screen.stroke()
  -- the stick
  local h = L.drummer.hands
  screen.level(10)
  if hit then
    screen.move(h[1], h[2])
    screen.line(D.x - 2, D.y + 1)
  else
    screen.move(h[1], h[2])
    screen.line(h[1] - 2, h[2] - 4)
  end
  screen.stroke()
end

local function draw_cymbals(now)
  local h = L.umdze.hands
  local r = last.rolmo
  local age = r and now - r.t or 9
  local apart = (age < 0.1) and 3 or ((age < 0.25) and 1 or 0)
  for s = -1, 1, 2 do
    local x = h[1] + s * (1 + apart)
    screen.level((age < 0.15) and 15 or 11)
    screen.rect(x - 1, h[2] - 2, 2, 4)
    screen.fill()
  end
  local sn = last.silnyen
  if sn and now - sn.t < 0.12 then
    screen.level(13)
    screen.pixel(h[1] + 6, h[2] - 3)
    screen.fill()
  end
  local b = last.bell
  if b and now - b.t < 1.6 then
    screen.level(math.random(9, 15))
    screen.pixel(h[1] - 3, h[2] - 3 + math.random(0, 1))
    screen.fill()
  end
end

local horn_on = { 0, 0 }
local function draw_horns(now)
  -- which horns sound now, from the marks
  for i = 1, 2 do horn_on[i] = 0 end
  for _, m in ipairs(marks) do
    if m.kind == "horn" and m.t <= now and now < m.t + m.b then horn_on[m.a] = m.c and 2 or 1 end
  end
  for i, d in ipairs(L.dungchen) do
    if horn_on[i] > 0 then
      for k, p in ipairs(d.pts) do
        local w = math.sin(now * 40 + k * 0.9) * 0.5 + 0.5
        screen.level(lv(10 + 5 * w))
        screen.pixel(math.floor(p[1]), math.floor(p[2]))
      end
      screen.fill()
      screen.level(15)
      screen.rect(d.bell[1] + 1, d.bell[2] - 2, 2, 5)
      screen.fill()
    end
  end
end

local function draw_gyaling(now)
  local on = false
  for _, m in ipairs(marks) do
    if m.kind == "gy" and m.t <= now and now < m.t + (m.b or 1) then on = true end
  end
  if on then
    for _, gy in ipairs(L.gyaling) do
      screen.level(math.random(10, 15))
      screen.pixel(gy.bell[1], gy.bell[2])
      screen.fill()
    end
  end
end

local function draw_breath()
  for i = #breath, 1, -1 do
    local b = breath[i]
    b.age = b.age + 1 / 15
    b.y = b.y - 0.35
    b.x = b.x + 0.15 * math.sin(b.age * 3 + i)
    if b.age > 1.6 then
      table.remove(breath, i)
    else
      screen.level(lv(7 * (1 - b.age / 1.6)))
      screen.pixel(math.floor(b.x), math.floor(b.y))
      screen.fill()
    end
  end
end

local DF = { stand = 0, stepL = 1, stepR = 2, hop = 3, spinA = 4, spinB = 5, bow = 6, raise = 7 }

local function draw_dancers(now)
  local im = img("dancer")
  if not im then return end
  local F = L.floor
  table.sort(dancers, function(a, b) return math.sin(a.phi) < math.sin(b.phi) end)
  for _, d in ipairs(dancers) do
    -- they go round the court, clockwise as seen from above
    local moving = mode == "play" and cur ~= 2
    if moving then d.phi = d.phi + (cur == 3 and 0.012 or 0.004) end
    local x = (F.x0 + F.x1) / 2 + (F.x1 - F.x0) / 2 * 0.8 * math.cos(d.phi)
    local foot = F.foot - 4 + 3 * math.sin(d.phi)
    local age = now - (d.move_t or 0)
    local f = DF.stand
    if mode ~= "rest" then
      if d.move == "step" then
        f = (age < 0.35) and ((d.side > 0) and DF.stepL or DF.stepR) or DF.stand
      elseif d.move == "hop" then
        f = (age < 0.3) and DF.hop or DF.stand
      elseif d.move == "spin" then
        f = (age < 0.6) and ((math.floor(age * 12) % 2 == 0) and DF.spinA or DF.spinB) or DF.stand
      elseif d.move == "raise" then
        f = (age < 0.9) and DF.raise or DF.stand
      elseif d.move == "bow" then
        f = (age < 1.6) and DF.bow or DF.stand
      end
    elseif d.move == "bow" and age < 4 then
      f = DF.bow
    end
    local w, h = L.dancer.w, L.dancer.h
    -- the shadow on the stones
    screen.level(1)
    screen.rect(math.floor(x) - 4, math.floor(foot) + 1, 9, 1)
    screen.fill()
    screen.display_image_region(im, f * w, 0, w, h, math.floor(x - w / 2), math.floor(foot - h + 1))
  end
end

local function draw_court(now)
  local bg = img("court")
  if bg then screen.display_image(bg, 0, 0) end
  draw_horns(now)
  draw_drum(now)
  draw_cymbals(now)
  draw_gyaling(now)
  draw_breath()
  draw_dancers(now)
end

-- the notation: what has sounded (left of the line) and what is coming
local ROWS = { horn = 13, gy = 23, syl = 33, rolmo = 44, silnyen = 44, bell = 44, drum = 55 }
local NOW_X, PPS = 84, 7

local function draw_notation(now)
  screen.level(15)
  screen.move(2, 6)
  screen.text(SECTIONS[cur].name)
  screen.level(4)
  screen.move(126, 6)
  screen.text_right(mode == "rest" and "K3 to begin" or (math.floor(tempo + 0.5) .. " a minute"))
  local names = { { "horns", 13 }, { "gyaling", 23 }, { "voices", 33 }, { "cymbals", 44 }, { "drum", 55 } }
  for _, n in ipairs(names) do
    screen.level(1)
    screen.rect(0, n[2], 128, 1)
    screen.fill()
  end
  screen.level(6)
  screen.rect(NOW_X, 9, 1, 54)
  screen.fill()
  for _, m in ipairs(marks) do
    local x = NOW_X + (m.t - now) * PPS
    if x > -40 and x < 130 then
      local past = m.t <= now
      if m.kind == "horn" then
        local w = math.max(1, m.b * PPS)
        screen.level(past and 12 or 4)
        screen.rect(x, ROWS.horn - (m.c and 3 or 1) + (m.a - 1), w, 2)
        screen.fill()
      elseif m.kind == "gy" then
        screen.level(past and 10 or 3)
        screen.rect(x, ROWS.gy + 3 - m.a, math.max(1, (m.b or 1) * PPS), 1)
        screen.fill()
      elseif m.kind == "syl" then
        local up = math.floor(math.log(m.a / (horn_hz() * params:get("voice_ratio"))) / math.log(2) * 12 + 0.5)
        screen.level(past and 11 or 3)
        screen.rect(x, ROWS.syl - 1 - up, math.max(1, (m.b or 0.3) * PPS - 1), m.c and m.c > 0 and 2 or 1)
        screen.fill()
      elseif m.kind == "rolmo" or m.kind == "silnyen" then
        local r = (m.kind == "rolmo") and 1.5 or 0.8
        screen.level(past and 14 or 4)
        if m.b and m.b > 0.5 then
          screen.move(x + r + 0.5, ROWS.rolmo - (m.kind == "rolmo" and 0 or 3))
          screen.circle(x, ROWS.rolmo - (m.kind == "rolmo" and 0 or 3), r + 0.5)
          screen.stroke()
        else
          screen.rect(x, ROWS.rolmo - (m.kind == "rolmo" and 1 or 4), 1, 2)
          screen.fill()
        end
      elseif m.kind == "bell" then
        screen.level(past and 12 or 4)
        screen.pixel(x, ROWS.bell - 6)
        screen.fill()
      elseif m.kind == "drum" then
        local r = 0.6 + 1.6 * math.min(1.2, m.a)
        screen.level(past and 15 or 5)
        screen.move(x + r, ROWS.drum)
        screen.circle(x, ROWS.drum, r)
        screen.fill()
      end
    end
  end
  for _, n in ipairs(names) do
    screen.level(0)
    screen.rect(0, n[2] - 5, 31, 6)
    screen.fill()
    screen.level(5)
    screen.move(1, n[2])
    screen.text(n[1])
  end
end

function redraw()
  if splashing() then
    Splash.draw(util.time() - splash_t0)
    screen.update()
    return
  end
  screen.clear()
  screen.aa(0)
  screen.font_face(1)
  screen.font_size(8)
  local now = util.time()
  process_marks(now)
  if page == 1 then draw_court(now) else draw_notation(now) end
  if msg and now < msg_until then
    local w = screen.text_extents(msg)
    local x = 64 - w // 2
    local y = (page == 1) and 7 or 63
    screen.level(0)
    screen.rect(x - 3, y - 7, w + 6, 9)
    screen.fill()
    screen.level(15)
    screen.rect(x - 3, y - 7, w + 6, 9)
    screen.stroke()
    screen.move(x, y)
    screen.text(msg)
  end
  for i = 1, #PAGES do
    screen.level(i == page and 15 or 3)
    screen.rect(127 - (#PAGES - i) * 3, 0, 2, 1)
    screen.fill()
  end
  screen.update()
end

-- ------------------------------------------------------------------------
-- the grid: the parts, the roll, the horns, the voices and the gyaling,
-- who leads, begin or end on top; pads to strike the drum, the rolmo, the
-- silnyen and the bell (further right, harder); the pulse along the bottom

-- by the number of keys: where each one is, the pads' first row and how
-- many rows each has, the rows of the pulse
local LAYOUT = {
  [64] = { roll = { 5, 1 }, horns = { 6, 1 }, go = { 8, 1 },
    voices = { 1, 2 }, gyaling = { 3, 2 }, leads = { 8, 2 }, pads = 3, h = 1, pulse = { 7, 8 } },
  [128] = { roll = { 5, 1 }, horns = { 7, 1 }, voices = { 9, 1 }, gyaling = { 11, 1 },
    leads = { 14, 1 }, go = { 16, 1 }, pads = 3, h = 1, pulse = { 8 } },
  [256] = { roll = { 5, 1 }, horns = { 7, 1 }, voices = { 9, 1 }, gyaling = { 11, 1 },
    leads = { 14, 1 }, go = { 16, 1 }, pads = 3, h = 3, pulse = { 16 } },
}
local PADS = { "drum", "rolmo", "silnyen", "bell" }

local function grid_layout()
  local cols, rows = grid_size()
  return LAYOUT[cols < 16 and 64 or (rows > 8 and 256 or 128)]
end

local function grid_redraw()
  if not g or not g.device then return end
  g:all(0)
  local cols, rows = grid_size()
  if splashing() then
    Splash.grid(g, util.time() - splash_t0, cols, rows)
    g:refresh()
    return
  end
  local L = grid_layout()
  local function led(k, l) g:led(L[k][1], L[k][2], l) end
  for i = 1, #SECTIONS do g:led(i, 1, (i == cur) and 12 or ((i == want_sec) and 7 or 3)) end
  led("roll", want_roll and 15 or 6)
  led("horns", (horn_on[1] > 0 or horn_on[2] > 0) and 15 or 6)
  led("voices", ({ 6, 12, 2 })[params:get("voices")])
  led("gyaling", ({ 6, 12, 2 })[params:get("gyaling")])
  led("leads", (params:get("leads") == 1) and 10 or 3)
  led("go", (mode ~= "rest") and 12 or 5)
  local now = util.time()
  for i, kind in ipairs(PADS) do
    local hit = last[kind] and now - last[kind].t < 0.12
    for r = 0, L.h - 1 do
      for x = 1, cols do
        g:led(x, L.pads + (i - 1) * L.h + r, hit and 6 or ((x % 4 == 1 and r == 0) and 2 or 1))
      end
    end
  end
  if mode == "play" then
    local p = math.floor((now * tempo / 60) % 16)
    g:led(p % cols + 1, L.pulse[p // cols + 1], 8)
  end
  g:refresh()
end

local function grid_key(x, y, z)
  if z == 1 and skip_splash() then return end
  if z == 0 then return end
  local cols = grid_size()
  local L = grid_layout()
  local t = util.time() + 0.01
  local a = x / cols * 1.2
  local function at(k) return x == L[k][1] and y == L[k][2] end
  if y == 1 and x <= #SECTIONS then set_section(x)
  elseif at("roll") then roll_now()
  elseif at("horns") then horns_now()
  elseif at("voices") then params:set("voices", params:get("voices") % 3 + 1)
  elseif at("gyaling") then params:set("gyaling", params:get("gyaling") % 3 + 1)
  elseif at("leads") then params:set("leads", params:get("leads") % 2 + 1)
  elseif at("go") then if mode == "rest" then begin(false) else finish() end
  elseif y >= L.pads and y < L.pads + #PADS * L.h then
    local i = (y - L.pads) // L.h + 1
    -- three rows a pad: soft to hard felt, ringing to damped, struck to
    -- shaken
    local r = L.h > 1 and (y - L.pads) % L.h + 1 or nil
    if i == 1 then drum(t, a, r and ({ 0.15, 0.5, 0.95 })[r] or x / cols)
    elseif i == 2 then cym(t, 1, a, r and ({ 1, 0.5, 0.1 })[r] or 1)
    elseif i == 3 then cym(t, 2, a, r and ({ 0.8, 0.2, 0.05 })[r] or 0.2)
    else bell(t, a, (r and r > 1 or not r and x > cols * 3 / 4) and 1 or 0) end
  end
  grid_dirty = true
end

-- ------------------------------------------------------------------------
-- MIDI: a drum kit's notes strike the instruments

local function midi_event(data)
  local m = midi.to_msg(data)
  if params:get("midi_ch_in") > 1 and m.ch and m.ch ~= params:get("midi_ch_in") - 1 then return end
  if m.type == "note_on" and m.vel > 0 then
    local t, a = util.time() + 0.005, m.vel / 127 * 1.2
    local n = m.note
    if n == 35 or n == 36 then drum(t, a, a / 1.2)
    elseif n == 49 or n == 57 or n == 38 then cym(t, 1, a, 1)
    elseif n == 42 or n == 44 or n == 37 then cym(t, 2, a, 0.15)
    elseif n == 46 or n == 51 then bell(t, a, 0)
    elseif n == 48 then horns_now()
    elseif n == 39 then roll_now()
    end
  elseif m.type == "cc" then
    if m.cc == 1 then params:set("dynamics", math.floor(m.val / 127 * 100))
    elseif m.cc == 2 then params:set("tempo", math.floor(20 + m.val / 127 * 100)) end
  end
end

-- ------------------------------------------------------------------------
-- controls

function enc(n, d)
  if skip_splash() then return end
  if k1 and n == 1 then
    page = util.clamp(page + d, 1, #PAGES)
    return
  end
  if n == 1 then
    set_section((want_sec or cur) + d)
  elseif n == 2 then
    params:delta("tempo", d)
  elseif n == 3 then
    params:delta("dynamics", d * 2)
  end
end

function key(n, z)
  if z == 1 and n > 1 and skip_splash() then return end
  if n == 1 then
    k1 = z == 1
    return
  end
  if z == 0 then return end
  if k1 then
    if n == 2 then
      params:set("voices", (params:get("voices") == 2) and 3 or 2)
      say(params:get("voices") == 2 and "the voices" or "no voices", 1.2)
    else
      if mode == "rest" then begin(true) else finish() end
    end
  else
    if n == 2 then horns_now() else roll_now() end
  end
end

-- ------------------------------------------------------------------------
-- params and init

local function data_path() return _path.data .. "cham/state.pset" end

local function add_params()
  params:add_separator("cham", "the rite")
  params:add_option("leads", "who leads", LEADS, 1)
  params:set_action("leads", function(v) if v == 2 then rite_i = nil end end)
  params:add_option("section", "part", { "the call", "the prayer", "the dance" }, 1)
  params:set_action("section", function(v) set_section(v) end)
  params:add_number("tempo", "tempo (strokes a minute)", 20, 120, 42)
  params:set_action("tempo", function(v) tempo_t = v; if mode == "rest" then tempo = v end end)
  params:add_number("dynamics", "soft / loud", 0, 100, 80, function(p) return p:get() .. "%" end)
  params:set_action("dynamics", function(v) dyn_t = v / 100; if mode == "rest" then dyn = dyn_t end end)
  params:add_option("voices", "the voices", AUTO3, 1)
  params:add_option("gyaling", "the gyaling", AUTO3, 1)

  params:add_separator("cham_sound", "the sound")
  params:add_control("horn_hz", "the horns' note", controlspec.new(50, 75, "lin", 0.1, 61.9, "Hz"))
  params:add_control("drum_hz", "the drum's note", controlspec.new(45, 90, "lin", 0.1, 62.5, "Hz"))
  params:set_action("drum_hz", function(v) engine.tune(v) end)
  params:add_control("voice_ratio", "the voices (x horns)", controlspec.new(0.9, 2.2, "lin", 0.01, 1.01))
  params:add_control("horn_lvl", "horns", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:add_control("gyaling_lvl", "gyaling", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:add_control("drum_lvl", "drum", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:add_control("cym_lvl", "cymbals", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:add_control("bell_lvl", "bell", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:add_control("voice_lvl", "voices", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:add_control("space", "the courtyard", controlspec.new(0, 1, "lin", 0.01, 0.3))
  params:set_action("space", function(v) engine.space(v) end)
  params:add_control("level", "level", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:set_action("level", function(v) engine.level(v) end)

  params:add_separator("cham_midi", "midi")
  params:add_number("midi_in", "midi in", 1, 16, 1)
  params:set_action("midi_in", function(v)
    m_in = midi.connect(v)
    m_in.event = midi_event
  end)
  params:add_option("midi_ch_in", "in channel", { "all", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16" }, 1)
  params:add_option("midi_out", "midi out", { "off", "drum, cymbals, horns" }, 1)
  params:add_number("midi_out_dev", "out device", 1, 16, 1)
  params:set_action("midi_out_dev", function(v) m_out = midi.connect(v) end)
  params:add_number("midi_ch", "out channel", 1, 16, 10)
end

function init()
  splash_t0 = util.time()
  add_params()
  if util.file_exists(data_path()) then params:read(data_path()) end
  params:set("section", 1, true)
  cur = 1
  lead_to(SECTIONS[1].tempo, SECTIONS[1].dyn)
  tempo, dyn = tempo_t, dyn_t
  engine.tune(params:get("drum_hz"))
  engine.space(params:get("space"))
  engine.level(params:get("level"))
  m_in = midi.connect(params:get("midi_in"))
  m_in.event = midi_event
  m_out = midi.connect(params:get("midi_out_dev"))
  g.key = grid_key
  for i = 1, 2 do
    dancers[i] = { phi = (i - 1) * math.pi + 0.4, side = (i == 1) and 1 or -1, move = "stand", move_t = 0 }
  end
  clock.run(dispatcher)
  clock.run(conductor)
  clock.run(function()
    while true do
      -- smooth for the splash, then at the usual pace
      clock.sleep(splashing() and (1 / 30) or (1 / 15))
      redraw()
      grid_redraw()
    end
  end)
  say("K3: the rite begins", Splash.DUR + 3)
end

function cleanup()
  util.make_dir(_path.data .. "cham")
  params:write(data_path())
end
