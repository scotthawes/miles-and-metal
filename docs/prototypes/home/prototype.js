// Prototype only. Throwaway: no tests, no persistence, fixture data.
//
// Question: what does a hybrid athlete need at a glance first thing, and does
// the current strength-first arrangement survive it? Three structurally
// different Todays, four day states, one shared week card.
// ?variant=A|B|C and ?day=strength|run|mixed|rest.

const NAMES = { A: 'Today-first', B: 'Peers', C: 'Agenda' };

const ENTRIES = {
  strength: {
    kind: 'strength', time: '18:40', name: 'Push A', durationSec: 3120,
    sets: 18, volumeKg: 4820, exercises: 5, avgHr: 132, maxHr: 158,
  },
  cardio: {
    kind: 'cardio', time: '07:12', name: 'Riverside base', durationSec: 2830,
    distanceM: 8420, paceSec: 336, type: 'base run', avgHr: 148, maxHr: 171,
  },
};

const DAY_ENTRIES = {
  strength: ['strength'],
  run: ['cardio'],
  mixed: ['strength', 'cardio'],
  rest: [],
};

const TOTALS = {
  strength: { activities: 4, seconds: 12600, distanceM: 14400, volumeKg: 9640, liftSec: 8400, runSec: 4200, lift: 2, run: 2, goal: 4 },
  run: { activities: 4, seconds: 12300, distanceM: 22800, volumeKg: 4820, liftSec: 4200, runSec: 8100, lift: 1, run: 3, goal: 4 },
  mixed: { activities: 5, seconds: 15510, distanceM: 22800, volumeKg: 9640, liftSec: 8400, runSec: 7110, lift: 2, run: 3, goal: 5 },
  rest: { activities: 3, seconds: 9600, distanceM: 14400, volumeKg: 4820, liftSec: 4200, runSec: 5400, lift: 1, run: 2, goal: 3 },
};

const state = { variant: 'A', day: 'mixed' };

function esc(s) {
  return String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
}

function human(sec) {
  const s = Math.max(0, Math.round(sec));
  const h = Math.floor(s / 3600);
  const m = Math.round((s % 3600) / 60);
  return h > 0 ? `${h}h ${String(m).padStart(2, '0')}m` : `${m}m`;
}

function clock(sec) {
  const s = Math.max(0, Math.round(sec));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const r = String(s % 60).padStart(2, '0');
  return h > 0 ? `${h}:${String(m).padStart(2, '0')}:${r}` : `${m}:${r}`;
}

function km(m) { return (m / 1000).toFixed(2); }
function tonnes(kg) { return (kg / 1000).toFixed(2); }
function pace(secPerKm) {
  return `${Math.floor(secPerKm / 60)}:${String(Math.round(secPerKm % 60)).padStart(2, '0')}`;
}

function entries() { return DAY_ENTRIES[state.day].map((k) => ENTRIES[k]); }
function totals() { return TOTALS[state.day]; }

function chip(kind) {
  return kind === 'strength' ? '<span class="kindchip s">Lift</span>' : '<span class="kindchip c">Run</span>';
}

function topBar() {
  return `
    <div class="top">
      <div><div class="eyebrow">Today</div><div class="date">Friday 6 November</div></div>
      <div class="streak"><i></i>12</div>
    </div>`;
}

function dayStrip() {
  const days = [
    { l: 'M', n: 2, cls: 'lift', done: true },
    { l: 'T', n: 3, cls: 'run', done: true },
    { l: 'W', n: 4, cls: 'rest', done: false },
    { l: 'T', n: 5, cls: 'run', done: true },
    { l: 'F', n: 6, today: true },
    { l: 'S', n: 7, cls: 'planned', soon: true },
    { l: 'S', n: 8, soon: true },
  ];
  const todayCls =
    state.day === 'mixed' ? 'both' : state.day === 'strength' ? 'lift' : state.day === 'run' ? 'run' : 'rest';
  return `
    <div class="card mt">
      <div class="weekstrip">
        ${days
          .map((d) => {
            const cls = d.today ? todayCls : d.cls || '';
            const glyph = d.done ? '\u2713' : d.today ? (state.day === 'rest' ? '\u2013' : '\u2713') : '';
            return `<div class="wd ${d.today ? 'today' : ''} ${d.soon ? 'soon' : ''}">
              <div class="l">${d.l}</div>
              <div class="c ${cls}">${glyph}</div>
            </div>`;
          })
          .join('')}
      </div>
    </div>`;
}

function weekCard() {
  const t = totals();
  const pct = Math.round((t.goal / 7) * 100);
  const liftPct = Math.round((t.liftSec / (t.liftSec + t.runSec)) * 100);
  return `
    <div class="card mt28" id="week">
      <div class="weekhead">
        <div class="eyebrow">This week</div>
        <div class="ring" style="background:conic-gradient(var(--text) 0 ${pct}%, var(--raised2) ${pct}% 100%)">
          <div class="hole">${t.goal}/7</div>
        </div>
      </div>
      <div class="wstats">
        <div class="s"><div class="k">Activities</div><div class="v">${t.activities}</div></div>
        <div class="s"><div class="k">Time</div><div class="v">${human(t.seconds).replace(' ', '')}</div></div>
        <div class="s"><div class="k">Distance</div><div class="v">${km(t.distanceM)}<small>km</small></div></div>
        <div class="s"><div class="k">Volume</div><div class="v">${tonnes(t.volumeKg)}<small>t</small></div></div>
      </div>
      <div class="stack"><span class="s" style="width:${liftPct}%"></span><span class="c" style="width:${100 - liftPct}%"></span></div>
      <div class="legend">
        <span><i style="background:var(--brass)"></i><b>${t.lift}</b> lift · ${human(t.liftSec)}</span>
        <span><i style="background:var(--accent)"></i><b>${t.run}</b> run · ${human(t.runSec)}</span>
      </div>
    </div>`;
}

function strip(e) {
  if (e.kind === 'strength') {
    return `<div class="strip">
      <div class="cell"><div class="k">Time</div><div class="v">52<small>min</small></div></div>
      <div class="cell"><div class="k">Sets</div><div class="v">${e.sets}</div></div>
      <div class="cell"><div class="k">Volume</div><div class="v">${tonnes(e.volumeKg)}<small>t</small></div></div>
    </div>`;
  }
  return `<div class="strip">
    <div class="cell"><div class="k">Moving</div><div class="v">${clock(e.durationSec)}</div></div>
    <div class="cell"><div class="k">Distance</div><div class="v">${km(e.distanceM)}<small>km</small></div></div>
    <div class="cell"><div class="k">Pace</div><div class="v">${pace(e.paceSec)}<small>/km</small></div></div>
  </div>`;
}

function heroA() {
  const es = entries();
  if (state.day === 'rest') {
    return `
      <div class="heroA">
        <div class="blob"></div><div class="blob2"></div>
        <div class="in">
          <div class="kicker"><span class="eyebrow">Rest day</span></div>
          <h1>Nothing planned</h1>
          <div class="sub">Recover. An easy run or a light lift is optional today.</div>
          <div class="actions">
            <button class="btn ghost">Light lift</button>
            <button class="btn ghost">Easy run</button>
          </div>
        </div>
      </div>`;
  }
  if (state.day === 'mixed') {
    return `
      <div class="heroA">
        <div class="blob"></div><div class="blob2"></div>
        <div class="in">
          <div class="kicker"><span class="eyebrow">Done today</span></div>
          <h1>Two sessions</h1>
          <div class="sub">52 min lift · 47:10 run · 1h 39m total</div>
          <div class="mixedrows">
            <div class="mr">${chip('strength')}<span class="nm">Push A</span><span class="v">4.82 t</span></div>
            <div class="mr">${chip('cardio')}<span class="nm">Riverside base</span><span class="v">8.42 km</span></div>
          </div>
          <div class="actions">
            <button class="btn primary">Log another</button>
            <button class="btn ghost">View day</button>
          </div>
        </div>
      </div>`;
  }
  const e = es[0];
  const isLift = e.kind === 'strength';
  return `
    <div class="heroA">
      <div class="blob"></div><div class="blob2"></div>
      <div class="in">
        <div class="kicker">${chip(e.kind)}<span class="eyebrow">Done today</span></div>
        <h1>${esc(e.name)}</h1>
        <div class="sub">${e.time} · ${human(e.durationSec)} · ${isLift ? `${tonnes(e.volumeKg)} t` : `${km(e.distanceM)} km`}</div>
        ${strip(e)}
        <div class="actions">
          <button class="btn ${isLift ? 'run' : 'lift'}">${isLift ? 'Start a run' : 'Start a lift'}</button>
          <button class="btn ghost">${isLift ? 'Log another lift' : 'Log another run'}</button>
        </div>
      </div>
    </div>`;
}

function peer(kind) {
  const e = ENTRIES[kind];
  const isLift = kind === 'strength';
  const present = DAY_ENTRIES[state.day].includes(kind);
  const title = isLift ? 'Strength' : 'Cardio';
  const empty = isLift ? 'No lift today' : 'No run today';
  if (!present) {
    return `
      <div class="peer">
        <div class="head">${chip(kind)}<div class="nm">${title}</div><div class="state">${state.day === 'rest' ? 'Optional' : 'Open'}</div></div>
        <div class="empty">${state.day === 'rest' ? 'Rest day. Go easy or skip.' : empty}</div>
        <button class="btn ghost">${isLift ? 'Start a lift' : 'Start a run'}</button>
      </div>`;
  }
  return `
    <div class="peer">
      <div class="head">${chip(kind)}<div class="nm">${title}</div><div class="state">Done</div></div>
      ${strip(e)}
      <button class="btn ${isLift ? 'lift' : 'run'}">Log another</button>
    </div>`;
}

function peersB() {
  return `<div class="peers">${peer('strength')}${peer('cardio')}</div>`;
}

function agendaRow(e) {
  const isLift = e.kind === 'strength';
  const meta = isLift
    ? `${e.time} · ${human(e.durationSec)} · ${e.sets} sets`
    : `${e.time} · ${clock(e.durationSec)} · ${pace(e.paceSec)} /km`;
  return `
    <div class="arow">
      <div class="tick done">\u2713</div>
      <div class="mid"><div class="nm">${esc(e.name)}</div><div class="meta">${meta}</div></div>
      <div class="right"><div class="big">${isLift ? `${tonnes(e.volumeKg)} t` : `${km(e.distanceM)} km`}</div><div class="rk">${isLift ? 'Volume' : 'Distance'}</div></div>
    </div>`;
}

function addRow(kind) {
  const isLift = kind === 'strength';
  return `
    <div class="arow">
      <div class="tick add">+</div>
      <div class="mid"><div class="nm">${isLift ? 'Start a lift' : 'Start a run'}</div><div class="meta">${isLift ? 'Open a session' : 'Record a run'}</div></div>
      <div class="right"><div class="go">Start</div></div>
    </div>`;
}

function agendaC() {
  const missing = ['strength', 'cardio'].filter((k) => !DAY_ENTRIES[state.day].includes(k));
  const rows = entries().map(agendaRow).join('') + (state.day === 'rest' ? '' : missing.map(addRow).join(''));
  const restRows = state.day === 'rest' ? addRow('strength') + addRow('cardio') : '';
  return `
    <div class="agenda">
      ${rows}${restRows}
      <div class="arow">
        <div class="tick add">&#8594;</div>
        <div class="mid"><div class="nm">Long run</div><div class="meta">Tomorrow 09:00 · 12 km planned</div></div>
        <div class="right"><div class="go">Planned</div></div>
      </div>
    </div>`;
}

function render() {
  const today =
    state.variant === 'A' ? heroA() : state.variant === 'B' ? peersB() : agendaC();
  document.getElementById('screen').innerHTML = `
    ${topBar()}
    <div class="mt">${today}</div>
    ${dayStrip()}
    ${weekCard()}`;
  document.getElementById('protoName').innerHTML = `<b>${state.variant}</b> · ${NAMES[state.variant]}`;
  document.getElementById('daySel').value = state.day;
  if (new URLSearchParams(location.search).get('at') === 'week') {
    requestAnimationFrame(() => document.getElementById('week')?.scrollIntoView({ block: 'start' }));
  }
}

function writeUrl() {
  try {
    history.replaceState(null, '', `?variant=${state.variant}&day=${state.day}`);
  } catch (_) {}
}

function setVariant(v) {
  if (!NAMES[v]) return;
  state.variant = v;
  writeUrl();
  render();
}

function setDay(d) {
  if (!DAY_ENTRIES[d]) return;
  state.day = d;
  writeUrl();
  render();
}

function cycle(delta) {
  const keys = Object.keys(NAMES);
  setVariant(keys[(keys.indexOf(state.variant) + delta + keys.length) % keys.length]);
}

function boot() {
  const p = new URLSearchParams(location.search);
  const v = (p.get('variant') || 'A').toUpperCase();
  if (NAMES[v]) state.variant = v;
  const d = (p.get('day') || 'mixed').toLowerCase();
  if (DAY_ENTRIES[d]) state.day = d;

  document.getElementById('prev').addEventListener('click', () => cycle(-1));
  document.getElementById('next').addEventListener('click', () => cycle(1));
  document.getElementById('daySel').addEventListener('change', (e) => setDay(e.target.value));
  window.addEventListener('keydown', (e) => {
    const el = document.activeElement;
    if (el && /^(INPUT|TEXTAREA|SELECT)$/.test(el.tagName)) return;
    if (e.key === 'ArrowLeft') cycle(-1);
    if (e.key === 'ArrowRight') cycle(1);
  });
  render();
}

boot();
