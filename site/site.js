await Language.ready
const { t, digits } = Language
gsap.registerPlugin(ScrollTrigger, SplitText)
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)]
const moving = document.documentElement.classList.contains('motion')
const narrow = matchMedia('(max-width: 760px)')
const clamp01 = gsap.utils.clamp(0, 1)
/** Eased 0 to 1 while p goes from a to b. */
const ramp = (p, a, b) => { const t = clamp01((p - a) / (b - a)); return t * t * (3 - 2 * t) }
// The whole page moves with this one ease. Only the notch springs.
const EASE = 'power3.out'

/* ---------- Content ---------- */

// A third entry is the text for phones, where two buttons share the line with it.
const NUDGE = ['👀', 'Look at something ~6 m away for 20s', 'Look far away for 20s']
const WALK = ['🚶', 'Stand up and walk for 2 min', 'Walk for 2 min']
const THANKS = ['✨', 'Nicely rested']
const TIPS = [
  ['🌊', 'Pretend you keep a lighthouse. Gaze far for 20s', 'Gaze far for 20s'], ['🐱', 'Blink slowly, ten times, like a sleepy cat'], ['🦐', 'Sitting like a shrimp? Unfurl a little'], ['🧘', 'Shoulders down, away from your ears'], ['🦉', 'Be an owl for 20s: calm, still, gazing far away', 'Be an owl for 20s'], ['🫖', 'Up you get. The kettle could use some company'], ['💧', 'A sip of water would go down well'],
  ['🌅', 'Your eyes called. They want a horizon'], ['🐧', 'Waddle somewhere like a penguin. Nobody has to know'], ['🥨', 'Legs in a pretzel? Untangle them'], ['😬', 'Unclench your jaw. There it goes'], ['🪑', 'Give your chair 2 min alone. It needs space'], ['🎒', 'Set down the invisible backpack'], ['📞', 'Long-distance looking for 20s. No charges apply'],
  ['💤', 'Eyelids are a free screensaver. Try them for 20s'], ['📅', 'You have a meeting with the hallway. It lasts 2 min'], ['🍲', 'Breathe out as if you’re cooling soup'], ['🧽', 'That smudge isn’t part of the design. Wipe it'], ['🐢', 'Chin drifting toward the screen? Ease back'], ['🎹', 'Wiggle your fingers. Silent piano counts'], ['🚀', 'Lift off from the chair. Land again in 2 min'],
]
const GLOWS = { White: '255 255 255', Blue: '89 166 255', Purple: '173 122 255', Pink: '255 115 179', Orange: '255 158 64', Green: '89 217 140' }

/* ---------- The notch ---------- */

const Notch = (() => {
  const surface = $('.surface'), clip = $('.clip'), glow = $('#notch .glow'), line = $('[data-view=line]'), eye = $('#eye-button')
  let key = 'closed', view = null
  const views = { line, home: $('[data-view=home]'), settings: $('[data-view=settings]') }
  const closed = () => ({ width: narrow.matches ? 120 : 190, height: 36 })

  function fill([emoji, long, short], kind) {
    const text = t(kind === 'nudge' && narrow.matches && short || long)
    line.replaceChildren()
    const add = (tag, cls, content) => { const e = document.createElement(tag); if (cls) e.className = cls; if (content) e.textContent = content; line.append(e); return e }
    add('span', '', emoji).setAttribute('aria-hidden', 'true'); add('span', 'text', text)
    if (kind === 'nudge') {
      for (const [label, act, light] of [['Start', 'start', true], ['Snooze', 'snooze', false]]) {
        const b = add('button', 'cap' + (light ? ' light' : ''), t(label)); b.type = 'button'; b.dataset.act = act
      }
    }
    if (kind === 'count') { add('span', 'meter').append(document.createElement('i')); add('span', 'sec') }
    // One line, always: on small screens a long message shrinks to fit.
    line.style.fontSize = ''
    line.hidden = false
    const room = innerWidth - 24
    for (let size = 13.5; line.scrollWidth > room && size > 9; size -= .5) line.style.fontSize = size + 'px'
  }

  /** Morphs to a state. Asking for the current one does nothing, so it is safe to call on every frame. */
  function show(next, { kind = next, message, page } = {}) {
    if (next === key) return
    key = next
    const before = view
    view = kind === 'closed' ? null : page ? views[page] : line
    let ghost = null
    if (before === line && view === line) { ghost = line.cloneNode(true); ghost.removeAttribute('data-view'); ghost.inert = true; clip.append(ghost) }
    if (view === line) fill(message, kind)
    if (view) view.hidden = false
    const size = view ? { width: view.offsetWidth, height: view.offsetHeight } : closed()
    const open = !!view, pace = moving ? 1 : 0
    gsap.to(surface, { ...size, duration: pace * (open ? .95 : .55), ease: open ? 'elastic.out(1, .82)' : EASE, overwrite: true })
    gsap.to(clip, { '--r': open ? (page ? '28px' : '20px') : '9px', duration: pace * .4, overwrite: true })
    gsap.to(glow, { opacity: open ? 1 : 0, duration: pace * .7, ease: EASE, overwrite: true })
    const out = ghost || (before !== view ? before : null)
    if (out) gsap.to(out, { opacity: 0, duration: pace * .18, overwrite: true, onComplete() { if (ghost) ghost.remove(); else if (view !== out) out.hidden = true } })
    if (view) gsap.fromTo(view, { opacity: 0 }, { opacity: 1, duration: pace * .35, delay: pace * .12, overwrite: true })
    const isMenu = !!page
    document.body.classList.toggle('notch-open', open)
    eye.setAttribute('aria-expanded', isMenu)
    eye.setAttribute('aria-label', t(isMenu ? 'Close the Notch Out menu' : 'Open the Notch Out menu'))
  }
  function count(left, total) {
    const bar = $('.meter i', line), sec = $('.sec', line); if (!bar) return
    bar.style.transform = `scaleX(${left / total})`
    sec.textContent = t('{seconds}s', { seconds: digits(Math.ceil(left)) })
  }
  return { show, count, get key() { return key }, get isMenu() { return view === views.home || view === views.settings } }
})()

const say = {
  closed: () => Notch.show('closed'),
  nudge: (m = NUDGE, id = 'nudge') => Notch.show(id, { kind: 'nudge', message: m }),
  count: (left, total = 20, text = 'Look far away…', id = 'count') => { Notch.show(id, { kind: 'count', message: ['👀', text] }); Notch.count(left, total) },
  done: (m = THANKS, id = 'done') => Notch.show(id, { kind: 'line', message: m }),
  menu: page => Notch.show('menu-' + page, { kind: 'menu', page }),
}

/* ---------- Scenes: what the world and the notch do at each point of the scroll ---------- */

// An hour on the clock, with a rest at every break.
const HOUR = [[.06, 0], [.24, 20], [.36, 20], [.5, 40], [.62, 40], [.78, 60], [1, 60]]
const minuteAt = p => { for (let i = 1; i < HOUR.length; i++) { const [a, x] = HOUR[i - 1], [b, y] = HOUR[i]; if (p <= b) return p <= a ? x : x + (y - x) * (p - a) / (b - a) } return 60 }
const inRest = p => p >= .24 && p < .36 ? 'small' : p >= .5 && p < .62 ? 'again' : p >= .78 ? 'long' : 'work'

const SCENES = {
  top: {
    world: p => ({ focus: .04, day: .17, zoom: 1.05 + p * .1, shade: .34 }),
    notch: p => intro.done && p < .5 ? say.nudge() : say.closed(),
  },
  look: {
    world: p => ({ focus: ramp(p, .4, .6), day: .17 + .08 * ramp(p, .35, .9), zoom: 1.15 + .4 * ramp(p, .36, .62), shade: .5 - .36 * ramp(p, .4, .58) }),
    notch: p => p < .3 ? say.closed() : p < .44 ? say.nudge() : p < .84 ? say.count(gsap.utils.mapRange(.44, .84, 20, 0, p)) : p < .97 ? say.done() : say.closed(),
  },
  hour: {
    world: p => { const m = minuteAt(p) / 60; return { focus: inRest(p) === 'work' ? .3 : 1, day: .26 + .27 * m, zoom: 1.5 - .2 * m, shade: inRest(p) === 'work' ? .4 : .3 } },
    notch: p => ({ work: say.closed, small: say.nudge, again: () => say.nudge(TIPS[0], 'again'), long: () => p < .96 ? say.nudge(WALK, 'walk') : say.closed() })[inRest(p)](),
  },
  manners: {
    world: p => ({ focus: p > .26 && p < .5 ? .75 : p > .78 ? 1 : .12, day: .55 + .15 * p, zoom: 1.3 + (p > .26 && p < .5 ? .25 : 0), shade: p > .26 && p < .5 ? .28 : .52 }),
    notch: p => p > .82 && p < .97 ? say.nudge(TIPS[4], 'owl') : say.closed(),
  },
  menu: {
    world: p => ({ focus: .35, day: .72 + .04 * p, zoom: 1.3, shade: .4 }),
    notch: p => p < .06 || p > .95 ? say.closed() : say.menu(p < .5 ? 'home' : 'settings'),
  },
  tips: { world: p => ({ focus: .2, day: .77 + .05 * p, zoom: 1.25, shade: .45 }), notch: say.closed },
  friends: { world: p => ({ focus: .2, day: .82 + .02 * p, zoom: 1.22, shade: .48 }), notch: say.closed },
  privacy: { world: p => ({ focus: .2 + .5 * p, day: .84 + .1 * p, zoom: 1.2, shade: .5 }), notch: say.closed },
  get: {
    world: p => ({ focus: 1, day: 1, zoom: 1.15, shade: .3 }),
    notch: p => p > .9 ? say.done(['😌', 'Close your eyes for 20s. The cursor will wait'], 'sleep') : say.closed(),
  },
}

const sections = Object.keys(SCENES).map(id => ({ id, el: document.getElementById(id), from: 0, length: 1 }))
function measure() {
  for (const s of sections) { const r = s.el.getBoundingClientRect(); s.from = r.top + scrollY; s.length = Math.max(1, r.height - innerHeight); s.height = r.height; s.flow = s.el.classList.contains('flow') }
}
function where() {
  const y = scrollY + innerHeight * .5
  const s = sections.findLast(s => s.from <= y) || sections[0]
  return [s, clamp01(s.flow ? (y - s.from) / s.height : (scrollY - s.from) / s.length)]
}

const intro = { done: false }
const world = { focus: 0, day: .14, zoom: 1, shade: 1, px: 0 }
let pointer = 0, drawn = null
/** Set while the visitor plays with the notch. Scrolling on hands it back to the story. */
let hold = null
const take = (mode, data = {}) => { hold = { mode, y: scrollY, ...data } }

function frame(time, delta) {
  const [scene, p] = where()
  if (hold && Math.abs(scrollY - hold.y) > innerHeight * .3) hold = null
  if (hold?.mode === 'break') {
    const left = hold.total - (time - hold.start)
    if (left > 0) say.count(left, hold.total, hold.text, 'mine'); else { say.done(); hold = { mode: 'note', y: scrollY, until: time + 3 } }
  }
  if (hold?.until && time > hold.until) hold = null
  if (!hold) {
    if (moving) SCENES[scene.id].notch(p)
    else if (scene.id === 'top') say.nudge(); else say.closed()
  }

  const resting = hold?.mode === 'break'
  const want = { ...SCENES[scene.id].world(p), px: pointer }
  if (resting) Object.assign(want, { focus: 1, shade: .04, zoom: want.zoom + .12 })
  const k = moving ? 1 - Math.exp(-delta / 1000 * 3.6) : 1
  for (const n in want) world[n] += (want[n] - world[n]) * k
  // Without motion, only draw when something has changed.
  const look = moving ? '' : JSON.stringify(world) + innerWidth + innerHeight
  if (moving || look !== drawn) World.draw(moving ? time : 8, world)
  drawn = look
  if (resting !== document.body.resting) { document.body.resting = resting; gsap.to('main', { opacity: resting ? .12 : 1, duration: moving ? 1.2 : 0, ease: EASE }) }
}

/* ---------- Playing with the notch ---------- */

function startBreak(text = 'Look far away…') { take('break', { start: gsap.ticker.time, total: 20, text }) }
const note = (m, seconds = 4) => { take('note', { until: gsap.ticker.time + seconds }); say.done(m, 'note-' + m[1]) }
const actions = {
  start: () => startBreak(),
  'start-long': () => startBreak('Stretch, or just wander…'),
  snooze: () => note(['💤', 'Snoozed. See you in 5 minutes'], 3),
  pause: b => note(['⏸️', t('Paused for {time}', { time: b.textContent })], 3),
  tip: () => note(gsap.utils.random(TIPS)),
  toggle: () => { if (Notch.isMenu) { take('shut'); say.closed() } else actions.home() },
  settings: () => { take('menu'); say.menu('settings') },
  home: () => { take('menu'); say.menu('home') },
  less: () => setMinutes(minutes - 5),
  more: () => setMinutes(minutes + 5),
  'start-timer': () => {
    readMinutes()
    own = { ends: Date.now() + minutes * 60000, minutes }
    showTimer(); $('[data-act=cancel-timer]').focus({ preventScroll: true })
  },
  'cancel-timer': () => { own = null; showTimer(); $('[data-act=start-timer]').focus({ preventScroll: true }) },
  async copy(button) {
    try { await navigator.clipboard.writeText($('.brew code').textContent); button.textContent = t('Copied') } catch { getSelection().selectAllChildren($('.brew code')); button.textContent = t('Press ⌘C') }
    gsap.delayedCall(2, () => { button.textContent = t('Copy') })
  },
}
// A timer for anything. It keeps running while you scroll on, like the one in the app.
let minutes = 25, own = null
const field = $('#minutes')
function setMinutes(value) { minutes = gsap.utils.clamp(1, 720, value); field.value = digits(minutes) }
/** Takes over what was typed, in any of the page's digits, or puts the last number back. */
function readMinutes() {
  const typed = parseInt(field.value.replace(/[٠-٩۰-۹]/g, d => d.charCodeAt(0) & 15), 10)
  setMinutes(typed > 0 ? typed : minutes)
}
const clock = seconds => {
  const two = n => String(n).padStart(2, '0'), h = Math.floor(seconds / 3600), m = Math.floor(seconds / 60) % 60
  return digits(h ? `${h}:${two(m)}:${two(seconds % 60)}` : `${two(m)}:${two(seconds % 60)}`)
}
function showTimer() {
  $('.timer .set').hidden = !!own; $('.timer .run').hidden = !own
  if (!own) return
  const left = Math.max(0, (own.ends - Date.now()) / 1000)
  $('[data-timer=own]').textContent = clock(Math.ceil(left))
  $('[data-bar=own]').style.transform = `scaleX(${1 - left / own.minutes / 60})`
  // A break that is going on finishes first.
  if (left > 0 || hold?.mode === 'break') return
  const duration = t('{minutes} min', { minutes: digits(own.minutes) })
  own = null; showTimer()
  note(['⏰', t('Your {duration} timer is done', { duration })], 6)
}
setMinutes(minutes)
for (const act of ['less', 'more']) { const b = $(`[data-act=${act}]`); b.ariaLabel = digits(b.ariaLabel) }
$('.timer .unit').textContent = t('{minutes} min', { minutes: '' }).trim()
$('[data-act=start-timer]').ariaLabel = `${t('Timer')}: ${t('Start')}`
field.addEventListener('focus', () => { take('menu'); field.select() })
field.addEventListener('input', () => take('menu'))
field.addEventListener('change', readMinutes)
field.addEventListener('keydown', e => { if (e.key === 'Enter') actions['start-timer']() })

document.addEventListener('click', e => {
  if (e.target.closest('.timer')) take('menu')
  const b = e.target.closest('[data-act]'); if (b) return actions[b.dataset.act](b)
  if (e.target.closest('#eye-button')) return actions.toggle()
  if (hold?.mode === 'menu' && !e.target.closest('#notch')) { take('shut'); say.closed() }
})
addEventListener('keydown', e => { if (e.key === 'Escape' && (hold || Notch.isMenu)) { take('shut'); say.closed() } })
addEventListener('pointermove', e => { if (moving && e.pointerType === 'mouse') pointer = e.clientX / innerWidth * 2 - 1 }, { passive: true })

for (const [name, rgb] of Object.entries(GLOWS)) {
  const b = document.createElement('button'); b.type = 'button'; b.style.setProperty('--c', rgb); b.ariaLabel = t(name); b.setAttribute('aria-pressed', name === 'White')
  b.onclick = () => { take('menu'); $$('.swatches button').forEach(o => o.setAttribute('aria-pressed', o === b)); $('#notch').style.setProperty('--glow', rgb) }
  $('.swatches').append(b)
}
for (const id of ['strength', 'size']) {
  const slider = $('#' + id), write = () => { slider.nextElementSibling.textContent = +slider.value ? t('{percent}%', { percent: digits(slider.value) }) : t('Off') }
  slider.addEventListener('input', () => { take('menu'); $('#notch').style.setProperty('--' + id, slider.value / 100); write() })
  write()
}
// The timers in the menu really run.
const began = Date.now()
function timers() {
  const gone = (Date.now() - began) / 1000
  for (const [n, total, at] of [['small', 1200, 768], ['long', 3600, 1968]]) {
    const left = ((at - gone) % total + total) % total
    $(`[data-timer=${n}]`).textContent = digits(`${Math.floor(left / 60)}:${String(Math.floor(left % 60)).padStart(2, '0')}`)
    $(`[data-bar=${n}]`).style.transform = `scaleX(${left / total})`
  }
}
timers(); setInterval(() => { timers(); showTimer() }, 1000)

/* ---------- Tips ---------- */

const rows = $('.rows')
for (let r = 0; r < 3; r++) {
  const row = document.createElement('div')
  for (const copy of [0, 1]) for (const tip of TIPS.slice(r * 7, r * 7 + 7)) {
    const b = document.createElement('button'); b.type = 'button'; b.className = 'tip'
    b.innerHTML = '<span aria-hidden="true"></span><span></span>'; b.children[0].textContent = tip[0]; b.children[1].textContent = t(tip[1])
    if (copy) { b.tabIndex = -1; b.ariaHidden = 'true' }
    b.onclick = () => note(tip)
    row.append(b)
  }
  rows.append(row)
}

/* ---------- The big eye ---------- */

const eye = { open: 1 }
function drawEye() {
  const o = eye.open, d = `M8 120 Q200 ${140 - 192 * o} 392 120 Q200 ${140 + 150 * o} 8 120 Z`
  // Closed, both lids meet in one soft curve.
  const lift = (1 - o) * 46
  const path = d.replace(/Q200 ([\d.-]+) 392/, (_, v) => `Q200 ${+v + lift} 392`).replace(/Q200 ([\d.-]+) 8 120/, (_, v) => `Q200 ${+v + lift} 8 120`)
  $$('#lids path, #big-eye .white, #big-eye .lid').forEach(e => e.setAttribute('d', path))
  $('.lashes').style.opacity = clamp01(1 - o * 4)
}
drawEye()

/* ---------- Motion ---------- */

function animate() {
  const lenis = new Lenis({ lerp: .11, anchors: true })
  lenis.on('scroll', ScrollTrigger.update)
  gsap.ticker.add(t => lenis.raf(t * 1000)); gsap.ticker.lagSmoothing(0)
  window.lenis = lenis

  const scene = (id, build, end = 'bottom bottom') => { const tl = gsap.timeline({ defaults: { ease: 'none' }, scrollTrigger: { trigger: '#' + id, start: 'top top', end, scrub: true } }); build(tl); tl.set({}, {}, 1); return tl }
  const enter = { autoAlpha: 0, y: 60, filter: 'blur(14px)' }, rest = { autoAlpha: 1, y: 0, filter: 'blur(0px)', ease: 'power2.out' }, leave = { autoAlpha: 0, y: -60, filter: 'blur(14px)', ease: 'power2.in' }
  const beat = (tl, el, a, b, d = .05) => { tl.fromTo(el, enter, { ...rest, duration: d }, a); if (b) tl.to(el, { ...leave, duration: d }, b - d) }

  // Hero: the headline comes into focus, then falls behind as you scroll.
  const h1 = SplitText.create('h1', { type: 'words', aria: 'auto' })
  gsap.timeline({ defaults: { ease: EASE }, onComplete: () => { intro.done = true } })
    .from('#notch', { yPercent: -110, duration: .9 }, .2)
    .from('.menubar', { autoAlpha: 0, duration: 1 }, .4)
    .from(h1.words, { autoAlpha: 0, y: 70, filter: 'blur(22px)', duration: 1.3, stagger: .1 }, .5)
    .from('.hero .lede, .hero .actions, .hero .hunt, .hero .hint', { autoAlpha: 0, y: 30, duration: 1, stagger: .12 }, 1.1)
  scene('top', tl => tl.fromTo('.hero', { scale: 1, opacity: 1 }, { scale: .86, opacity: 0, duration: .8 }, .1))

  // Look: fly through the windows on the desk to the view behind them.
  scene('look', tl => {
    const n = narrow.matches ? .45 : 1
    const wins = [['.mail', -560 * n, -170, -520, -13], ['.cal', 560 * n, -90, -330, 13], ['.code', 0, 130, -60, 0]]
    wins.forEach(([el, x, y, z, r], i) => {
      tl.fromTo(el, { xPercent: -50, yPercent: -50, x: x * 1.5, y: y + 620, z: z - 500, rotationY: r, autoAlpha: 0 }, { x, y, z, autoAlpha: 1, duration: .09, ease: 'power2.out' }, i * .02)
      tl.to(el, { z: z + 190, duration: .25 }, .13)
      tl.to(el, { x: x * 2.1 + (i === 2 ? 60 : 0), y: y * 2.4, z: 1040, duration: .17 - i * .02, ease: 'power2.in' }, .385 + (2 - i) * .012)
      tl.to(el, { autoAlpha: 0, duration: .035 }, .505 - i * .002)
    })
    // The windows come first, then step back for the words. Those only fade and move: a blur on top of the windows drops frames.
    tl.to('.win', { opacity: .14, duration: .04 }, .15); tl.to('.win', { opacity: .9, duration: .03 }, .365)
    for (const [el, a, b] of [['[data-say=a]', .18, .275], ['[data-say=b]', .28, .375]]) {
      tl.fromTo(el, { autoAlpha: 0, y: 40 }, { autoAlpha: 1, y: 0, duration: .025, ease: 'power2.out' }, a)
      tl.to(el, { autoAlpha: 0, y: -40, duration: .025, ease: 'power2.in' }, b - .025)
    }
    beat(tl, '[data-say=c]', .52, .66); beat(tl, '[data-say=d]', .67, .84); beat(tl, '[data-say=e]', .86, .99)
  })

  // Hour: the scroll is the clock.
  const clock = $('.clock'); clock.textContent = digits('9:00')
  scene('hour', tl => {
    tl.fromTo(clock, { scale: .8, autoAlpha: 0 }, { scale: 1, autoAlpha: 1, duration: .05, ease: 'power2.out' }, 0)
    tl.fromTo('.track i', { scaleX: 0 }, { scaleX: 0, duration: .001 }, 0)
    for (let i = 1; i < HOUR.length; i++) tl.to('.track i', { scaleX: HOUR[i][1] / 60, duration: HOUR[i][0] - HOUR[i - 1][0] }, HOUR[i - 1][0])
    ;[[.24, 1], [.5, 2], [.78, 3]].forEach(([at, i]) => tl.fromTo($$('.track span')[i - 1], { scale: .7, opacity: .45 }, { scale: 1.35, opacity: 1, duration: .02 }, at - .01))
    beat(tl, '[data-cap=work]', .03, .23, .03); beat(tl, '[data-cap=small]', .24, .42, .03); beat(tl, '[data-cap=again]', .5, .7, .03); beat(tl, '[data-cap=long]', .78, 0, .03)
    tl.eventCallback('onUpdate', () => { const m = Math.round(minuteAt(tl.progress())); const now = digits(m === 60 ? '10:00' : `9:${String(m).padStart(2, '0')}`); if (clock.textContent !== now) clock.textContent = now })
  })

  // Manners: three times it holds back, then one good moment.
  // Whole characters, so no accent or vowel sign is cut off from its letter.
  const typed = $('.typed'), letters = window.Intl?.Segmenter ? [...new Intl.Segmenter(Language.code).segment(typed.textContent)].map(s => s.segment) : [...typed.textContent]
  scene('manners', tl => {
    const n = { c: 0 }
    tl.fromTo('[data-m=type]', enter, { ...rest, duration: .04 }, .01)
    tl.to(n, { c: letters.length, duration: .19, onUpdate: () => { typed.textContent = letters.slice(0, Math.round(n.c)).join('') + '|' } }, .03)
    tl.to('[data-m=type]', { ...leave, duration: .035 }, .235)
    tl.fromTo('.bars', { '--bars': 0 }, { '--bars': 1, duration: .05, ease: 'power2.inOut' }, .26)
    beat(tl, '[data-m=film]', .28, .49, .04)
    tl.to('.bars', { '--bars': 0, duration: .05, ease: 'power2.inOut' }, .47)
    beat(tl, '[data-m=call]', .52, .76, .04); beat(tl, '[data-m=done]', .8, 0, .04)
    tl.fromTo('.due', { autoAlpha: 0 }, { autoAlpha: 1, duration: .02 }, .05); tl.to('.due', { autoAlpha: 0, duration: .02 }, .78)
  })
  gsap.to('.call i', { scaleY: .25, duration: .32, stagger: { each: .09, repeat: -1, yoyo: true }, ease: 'sine.inOut' })
  gsap.to('.due i', { opacity: .3, duration: .9, repeat: -1, yoyo: true, ease: 'sine.inOut' })

  scene('menu', tl => { beat(tl, '[data-u=home]', .05, .49); beat(tl, '[data-u=settings]', .51, .98) })

  // Tips drift on their own and hurry along with the scroll.
  const drift = $$('.rows > div').map((row, i) => ({ row, dir: i % 2 ? 1 : -1, x: i * -340 }))
  let over = false; rows.addEventListener('pointerenter', () => { over = true }); rows.addEventListener('pointerleave', () => { over = false })
  let speed = 1
  gsap.ticker.add((t, dt) => {
    speed += ((over ? .15 : 1) - speed) * .08
    for (const d of drift) { const half = (d.row.scrollWidth + 14) / 2; d.x += d.dir * (dt * .035 * speed + Math.abs(lenis.velocity) * .35); d.x = gsap.utils.wrap(-half, 0, d.x); d.row.style.transform = `translate3d(${d.x}px,0,0)` }
  })
  for (const el of ['#tips h2', '#tips .lede', '#friends h2', '#friends .lede', '#privacy .lede']) gsap.from(el, { y: 60, autoAlpha: 0, filter: 'blur(14px)', duration: 1, ease: EASE, scrollTrigger: { trigger: el, start: 'top 86%' } })
  $$('.nos li').forEach(li => gsap.timeline({ scrollTrigger: { trigger: li, start: 'top 78%', end: 'top 34%', scrub: true } }).fromTo(li, { opacity: .16, scale: .94 }, { opacity: 1, scale: 1, ease: 'none' }))

  // The end: the eye follows you, blinks, and finally rests.
  const look = { x: gsap.quickTo('.iris', 'x', { duration: .6, ease: EASE }), y: gsap.quickTo('.iris', 'y', { duration: .6, ease: EASE }) }
  addEventListener('pointermove', e => { const r = $('#big-eye').getBoundingClientRect(); const dx = e.clientX - r.left - r.width / 2, dy = e.clientY - r.top - r.height / 2, l = Math.hypot(dx, dy) || 1, f = Math.min(1, l / 420); look.x(dx / l * f * 58); look.y(dy / l * f * 26) }, { passive: true })
  let asleep = false
  const lids = (open, duration) => gsap.to(eye, { open, duration, ease: 'power2.inOut', onUpdate: drawEye, overwrite: true })
  ScrollTrigger.create({ trigger: '#get', start: 'top top', end: 'bottom bottom', onUpdate: s => { const now = s.progress > .9; if (now !== asleep) { asleep = now; lids(asleep ? 0 : 1, asleep ? 1.4 : .5) } } })
  const blink = () => { if (!asleep) gsap.timeline().to(eye, { open: .04, duration: .1, onUpdate: drawEye }).to(eye, { open: () => asleep ? 0 : 1, duration: .2, onUpdate: drawEye }); gsap.delayedCall(gsap.utils.random(2.5, 5.5), blink) }
  gsap.delayedCall(3, blink)
  gsap.from('.end > *', { y: 50, autoAlpha: 0, duration: 1, stagger: .08, ease: EASE, scrollTrigger: { trigger: '#get', start: 'top 45%' } })
}

if (moving) animate(); else intro.done = true
measure()
ScrollTrigger.addEventListener('refresh', measure); addEventListener('resize', measure); addEventListener('load', measure)
gsap.ticker.add(frame)
matchMedia('(prefers-reduced-motion: reduce)').addEventListener('change', () => location.reload())
window.started = true
