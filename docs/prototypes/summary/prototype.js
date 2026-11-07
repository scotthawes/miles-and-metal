// Prototype only. Throwaway: no tests, no persistence, fixture data.
//
// Question: does one summary component with per-kind adapters fit both a
// strength activity and a cardio activity, or do they need different density
// and ordering? Three structurally different renderings, switchable with
// ?variant=A|B|C and a kind filter with ?kind=all|strength|cardio.

const NAMES = { A: 'Shared row', B: 'Stat grid', C: 'Ledger' };

const DATA = {
  month: {
    label: 'November 2026',
    before: 11,
    all: { activities: 14, days: 9, seconds: 40800, strength: 6, cardio: 8 },
    strength: { activities: 6, days: 6, seconds: 21900, sets: 214, volumeKg: 41200 },
    cardio: { activities: 8, days: 8, seconds: 18900, distanceM: 62400, paceSec: 336 },
  },
  day: { label: 'Thursday 6 November', short: 'Thu 6 Nov' },
  entries: [
    {
      kind: 'strength',
      time: '18:40',
      name: 'Push A',
      durationSec: 3120,
      hours: '18:40',
      exercises: 5,
      sets: 18,
      volumeKg: 4820,
      avgHr: 132,
      maxHr: 158,
      details: ['Bench 80 kg × 6', 'OHP 42.5 kg × 8', 'Incline DB 28 kg × 10'],
    },
    {
      kind: 'cardio',
      time: '07:12',
      name: 'Riverside base',
      durationSec: 2830,
      distanceM: 8420,
      paceSec: 336,
      avgHr: 148,
      maxHr: 171,
      details: ['Split 1 · 5:41', 'Split 2 · 5:34', 'Split 3 · 5:38'],
      type: 'base run',
    },
  ],
};

const state = {
  variant: 'A',
  kind: 'all',
};

function esc(s) {
  return String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
}

function clock(sec) {
  const s = Math.max(0, Math.round(sec));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const r = String(s % 60).padStart(2, '0');
  return h > 0 ? `${h}:${String(m).padStart(2, '0')}:${r}` : `${m}:${r}`;
}

function human(sec) {
  const s = Math.max(0, Math.round(sec));
  const h = Math.floor(s / 3600);
  const m = Math.round((s % 3600) / 60);
  return h > 0 ? `${h}h ${String(m).padStart(2, '0')}m` : `${m}m`;
}

function km(m) {
  return (m / 1000).toFixed(2);
}

function tonnes(kg) {
  return (kg / 1000).toFixed(2);
}

function pace(secPerKm) {
  const m = Math.floor(secPerKm / 60);
  const s = String(Math.round(secPerKm % 60)).padStart(2, '0');
  return `${m}:${s}`;
}

function visibleEntries() {
  return state.kind === 'all' ? DATA.entries : DATA.entries.filter((e) => e.kind === state.kind);
}

function dayStats(entries) {
  return {
    activities: entries.length,
    seconds: entries.reduce((n, e) => n + e.durationSec, 0),
  };
}

function monthStats() {
  return DATA.month[state.kind];
}

function kindBar() {
  const item = (key, label) =>
    `<button data-kind="${key}" class="${state.kind === key ? 'on' : ''}">${label}</button>`;
  return `<div class="kindbar">${item('all', 'All')}${item('strength', 'Strength')}${item('cardio', 'Cardio')}</div>`;
}

function header() {
  return `
    <div class="eyebrow">Profile</div>
    <div class="title-row">
      <div class="title">History</div>
      <div class="chev">&#8249;</div>
    </div>
    ${kindBar()}`;
}

function calendar() {
  const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  const trained = new Set([3, 5, 6, 9, 12, 16, 19, 23, 26]);
  const both = new Set([6]);
  const today = 7;
  let cells = '<div class="wd"></div>' + weekdays.map((d) => `<div class="wd">${d}</div>`).join('');
  // November 2026 starts on Sunday; a Monday-first grid has six leading blanks.
  for (let i = 0; i < 6; i++) cells += '<div class="dot dim"></div>';
  for (let d = 1; d <= 30; d++) {
    const classes = ['dot'];
    if (trained.has(d)) classes.push('on');
    if (both.has(d)) classes.push('both');
    if (d === today) classes.push('today');
    cells += `<div class="${classes.join(' ')}">${d}</div>`;
  }
  return `
    <div class="cal">${cells}</div>
    <div class="legend">
      <span><i style="background:rgba(255,255,255,.10)"></i>trained</span>
      <span><i style="background:var(--accent)"></i>both kinds</span>
    </div>`;
}

function splitBar() {
  const m = DATA.month.all;
  const s = (m.strength / m.activities) * 100;
  return `
    <div class="splitbar"><span class="s" style="width:${s}%"></span><span class="c" style="width:${100 - s}%"></span></div>
    <div class="split-legend"><span><b>${m.strength}</b> strength</span><span><b>${m.cardio}</b> cardio</span></div>`;
}

function stat4(k, v, unit, delta) {
  return `<div class="stat"><div class="k">${k}</div><div class="v">${v}${
    unit ? `<small>${unit}</small>` : ''
  }</div>${delta ? `<div class="d">${delta}</div>` : ''}</div>`;
}

function monthA() {
  const m = monthStats();
  const delta = state.kind === 'all' ? `+${m.activities - DATA.month.before}` : '';
  let stats;
  if (state.kind === 'all') {
    stats =
      stat4('Activities', m.activities, '', delta) +
      stat4('Days', m.days, '') +
      stat4('Time', human(m.seconds).replace(' ', ''), '') +
      stat4('Split', `${m.strength} · ${m.cardio}`, '');
  } else if (state.kind === 'strength') {
    stats =
      stat4('Activities', m.activities, '') +
      stat4('Time', human(m.seconds).replace(' ', ''), '') +
      stat4('Sets', m.sets, '') +
      stat4('Volume', tonnes(m.volumeKg), 't');
  } else {
    stats =
      stat4('Activities', m.activities, '') +
      stat4('Time', human(m.seconds).replace(' ', ''), '') +
      stat4('Distance', km(m.distanceM), 'km') +
      stat4('Pace', pace(m.paceSec), '/km');
  }
  return `
    <div class="card month">
      <div class="month-head"><div class="month-arrow">&#8249;</div><div class="month-name">${DATA.month.label}</div><div class="month-arrow">&#8250;</div></div>
      <div class="stats4">${stats}</div>
      <div class="hair"></div>
      ${calendar()}
    </div>`;
}

function tile(k, v, unit) {
  return `<div class="tile"><div class="k">${k}</div><div class="v">${v}${unit ? `<small>${unit}</small>` : ''}</div></div>`;
}

function monthB() {
  const m = monthStats();
  let tiles;
  if (state.kind === 'all') {
    tiles =
      tile('Activities', m.activities) +
      tile('Trained days', m.days) +
      tile('Training time', human(m.seconds).replace(' ', '')) +
      tile('Split', `${m.strength} / ${m.cardio}`);
  } else if (state.kind === 'strength') {
    tiles =
      tile('Activities', m.activities) +
      tile('Training time', human(m.seconds).replace(' ', '')) +
      tile('Sets', m.sets) +
      tile('Volume', tonnes(m.volumeKg), 't');
  } else {
    tiles =
      tile('Activities', m.activities) +
      tile('Training time', human(m.seconds).replace(' ', '')) +
      tile('Distance', km(m.distanceM), 'km') +
      tile('Average pace', pace(m.paceSec), '/km');
  }
  return `
    <div class="card month">
      <div class="month-head"><div class="month-arrow">&#8249;</div><div class="month-name">${DATA.month.label}</div><div class="month-arrow">&#8250;</div></div>
      <div class="grid2">${tiles}</div>
      ${state.kind === 'all' ? `<div style="margin-top:12px">${splitBar()}</div>` : ''}
      <div class="hair"></div>
      ${calendar()}
    </div>`;
}

function monthC() {
  const m = monthStats();
  let hero;
  let side;
  let foot;
  if (state.kind === 'all') {
    hero = `${human(m.seconds).replace(' ', '')}`;
    side = `<div class="k">Activities</div><div class="v">${m.activities}</div>`;
    foot = `${m.days} trained days · ${m.strength} strength / ${m.cardio} cardio`;
  } else if (state.kind === 'strength') {
    hero = `${tonnes(m.volumeKg)}<small> t</small>`;
    side = `<div class="k">Activities</div><div class="v">${m.activities}</div>`;
    foot = `${m.sets} sets · ${human(m.seconds)} training time`;
  } else {
    hero = `${km(m.distanceM)}<small> km</small>`;
    side = `<div class="k">Activities</div><div class="v">${m.activities}</div>`;
    foot = `${pace(m.paceSec)} /km average · ${human(m.seconds)} moving`;
  }
  return `
    <div class="card month monthC">
      <div class="month-head"><div class="month-arrow">&#8249;</div><div class="month-name">${DATA.month.label}</div><div class="month-arrow">&#8250;</div></div>
      <div class="hero">
        <div><div class="eyebrow">${state.kind === 'all' ? 'Training time' : state.kind === 'strength' ? 'Volume' : 'Distance'}</div><div class="big">${hero}</div></div>
        <div class="side">${side}</div>
      </div>
      ${state.kind === 'all' ? `<div style="margin-top:14px">${splitBar()}</div>` : `<div class="foot">${foot}</div>`}
      <div class="hair"></div>
      ${calendar()}
    </div>`;
}

function dayHeader() {
  const s = dayStats(visibleEntries());
  const time = human(s.seconds);
  return `
    <div class="day-head" id="day">
      <div class="d">${DATA.day.short}</div>
      <div class="t">${s.activities} ${s.activities === 1 ? 'activity' : 'activities'} · ${time}</div>
    </div>`;
}

function chip(kind) {
  return kind === 'strength' ? '<span class="kindchip s">Lift</span>' : '<span class="kindchip c">Run</span>';
}

function primary(e) {
  return e.kind === 'strength'
    ? { value: tonnes(e.volumeKg), unit: 't', label: 'Volume' }
    : { value: km(e.distanceM), unit: 'km', label: 'Distance' };
}

function entryA(e) {
  const p = primary(e);
  const meta =
    e.kind === 'strength'
      ? `${e.time} · ${human(e.durationSec)} · \u2665 ${e.avgHr} · max ${e.maxHr}`
      : `${e.time} · ${clock(e.durationSec)} · \u2665 ${e.avgHr} · max ${e.maxHr}`;
  const sub =
    e.kind === 'strength'
      ? `${e.exercises} exercises · ${e.sets} sets`
      : `${pace(e.paceSec)} /km · ${e.type}`;
  return `
    <div class="rowA">
      <div class="daytile"><div class="wd">Thu</div><div class="dd">6</div></div>
      <div class="mid">
        <div class="nm">${chip(e.kind)} ${esc(e.name)}</div>
        <div class="meta">${meta}</div>
        <div class="sub">${sub}</div>
      </div>
      <div class="right"><div class="big">${p.value}<small>${p.unit}</small></div><div class="rk">${p.label}</div></div>
    </div>`;
}

function entryB(e) {
  let cells;
  if (e.kind === 'strength') {
    cells =
      `<div class="cell"><div class="k">Time</div><div class="v">52<small>min</small></div></div>` +
      `<div class="cell"><div class="k">Sets</div><div class="v">${e.sets}</div></div>` +
      `<div class="cell"><div class="k">Volume</div><div class="v">${tonnes(e.volumeKg)}<small>t</small></div></div>`;
  } else {
    cells =
      `<div class="cell"><div class="k">Moving</div><div class="v">${clock(e.durationSec)}</div></div>` +
      `<div class="cell"><div class="k">Distance</div><div class="v">${km(e.distanceM)}<small>km</small></div></div>` +
      `<div class="cell"><div class="k">Pace</div><div class="v">${pace(e.paceSec)}<small>/km</small></div></div>`;
  }
  return `
    <div class="cardB">
      <div class="top">${chip(e.kind)}<div class="nm">${esc(e.name)}</div><div class="when">${e.time}</div></div>
      <div class="strip">${cells}</div>
      <div class="detailB">${e.details.map((d) => `<span>${esc(d)}</span>`).join('')}</div>
    </div>`;
}

function entryC(e) {
  const p = primary(e);
  const meta =
    e.kind === 'strength'
      ? `${e.time} · ${human(e.durationSec)} · ${e.sets} sets`
      : `${e.time} · ${clock(e.durationSec)} · ${pace(e.paceSec)} /km`;
  return `
    <div class="lrow">
      <div class="rail ${e.kind === 'strength' ? 's' : 'c'}"></div>
      <div class="mid">
        <div class="nm">${esc(e.name)}</div>
        <div class="meta">${meta}</div>
      </div>
      <div class="right"><div class="big">${p.value}<small> ${p.unit}</small></div><div class="rk">${p.label}</div></div>
    </div>`;
}

function render() {
  const entries = visibleEntries();
  const month = state.variant === 'A' ? monthA() : state.variant === 'B' ? monthB() : monthC();
  const list = entries.map(state.variant === 'A' ? entryA : state.variant === 'B' ? entryB : entryC).join('');
  const body =
    state.variant === 'C'
      ? `<div class="ledger">${list}</div>`
      : list;

  document.getElementById('screen').innerHTML = `
    ${header()}
    ${month}
    <div class="day">${dayHeader()}${body}</div>`;

  document.getElementById('protoName').innerHTML = `<b>${state.variant}</b> · ${NAMES[state.variant]}`;

  for (const button of document.querySelectorAll('[data-kind]')) {
    button.addEventListener('click', () => setKind(button.dataset.kind));
  }

  if (new URLSearchParams(location.search).get('at') === 'day') {
    requestAnimationFrame(() => document.getElementById('day')?.scrollIntoView({ block: 'start' }));
  }
}

function writeUrl() {
  try {
    history.replaceState(null, '', `?variant=${state.variant}&kind=${state.kind}`);
  } catch (_) {
    // file:// may reject replaceState; the variant still works in-session.
  }
}

function setKind(kind) {
  if (!['all', 'strength', 'cardio'].includes(kind)) return;
  state.kind = kind;
  writeUrl();
  render();
}

function setVariant(variant) {
  if (!NAMES[variant]) return;
  state.variant = variant;
  writeUrl();
  render();
}

function cycle(delta) {
  const keys = Object.keys(NAMES);
  const i = keys.indexOf(state.variant);
  setVariant(keys[(i + delta + keys.length) % keys.length]);
}

function boot() {
  const params = new URLSearchParams(location.search);
  const variant = (params.get('variant') || 'A').toUpperCase();
  if (NAMES[variant]) state.variant = variant;
  const kind = (params.get('kind') || 'all').toLowerCase();
  if (['all', 'strength', 'cardio'].includes(kind)) state.kind = kind;

  document.getElementById('prev').addEventListener('click', () => cycle(-1));
  document.getElementById('next').addEventListener('click', () => cycle(1));
  window.addEventListener('keydown', (event) => {
    const el = document.activeElement;
    if (el && /^(INPUT|TEXTAREA|SELECT)$/.test(el.tagName)) return;
    if (event.key === 'ArrowLeft') cycle(-1);
    if (event.key === 'ArrowRight') cycle(1);
  });
  render();
}

boot();
