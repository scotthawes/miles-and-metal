// Throwaway prototype for #33: simplified programme entry, setup, preview and editor.
// No persistence, no real generator; fixtures are realistic but invented.

const FAMILIES = {
  gym: [
    { id: 'gym-fullbody', name: 'Full Body', days: '3 days/week', desc: 'Three balanced full-body sessions.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-ppl', name: 'Push Pull Legs', days: '6 days/week', desc: 'Push, pull and legs across the week.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-upperlower', name: 'Upper Lower', days: '4 days/week', desc: 'Alternating upper- and lower-body days.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-arnold', name: 'Arnold Split', days: '6 days/week', desc: 'Chest/back, shoulders/arms and legs.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-abcd', name: 'ABCD Split', days: '4 days/week', desc: 'Four focused lifting days.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-abcde', name: 'ABCDE Split', days: '5 days/week', desc: 'One body-part focus per session.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-stronglifts', name: 'StrongLifts 5×5', days: '3 days/week', desc: 'Squat, bench, deadlift and press.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-starting-strength', name: 'Starting Strength', days: '3 days/week', desc: 'Linear progression on the main lifts.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-recommended', name: 'Recommended Routine', days: '3 days/week', desc: 'Balanced calisthenics and strength work.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-no-kit', name: 'No Kit', days: '3 days/week', desc: 'Bodyweight sessions with no equipment.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-gzclp', name: 'GZCLP', days: '3 days/week', desc: 'Tiered progression for the main lifts.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-phul', name: 'PHUL', days: '4 days/week', desc: 'Power and hypertrophy across four days.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-reddit-ppl', name: 'Reddit PPL', days: '6 days/week', desc: 'High-volume push, pull and legs.', kind: 'lift', source: 'GymMane gym templates' },
    { id: 'gym-ivysaur', name: 'Ivysaur 4-4-8', days: '3 days/week', desc: 'Beginner progression on the big lifts.', kind: 'lift', source: 'GymMane gym templates' },
  ],
  running: [
    { id: 'research-80-20', name: '80/20 Distance + Lifts', days: '6 days/week', desc: 'Mostly easy running with two quality runs and maintenance lifts.', kind: 'run', source: '80/20 Endurance' },
    { id: 'research-3q2l', name: '3 Quality Runs + 2 Lifts', days: '5 days/week', desc: 'Three key runs plus two strength days.', kind: 'run', source: 'FIRST / Run Less, Run Faster' },
    { id: 'research-2q', name: '2Q-Style Performance', days: '5 days/week', desc: 'Two quality sessions with easy volume and optional lifts.', kind: 'run', source: 'Jack Daniels Running Formula' },
  ],
  both: [
    { id: 'research-80-20', name: '80/20 Distance + Lifts', days: '6 days/week', desc: 'Mostly easy running with two quality runs and maintenance lifts.', kind: 'run', source: '80/20 Endurance' },
    { id: 'research-3q2l', name: '3 Quality Runs + 2 Lifts', days: '5 days/week', desc: 'Three key runs plus two strength days.', kind: 'run', source: 'FIRST / Run Less, Run Faster' },
    { id: 'research-2q', name: '2Q-Style Performance', days: '5 days/week', desc: 'Two quality sessions with easy volume and optional lifts.', kind: 'run', source: 'Jack Daniels Running Formula' },
  ],
};

const COPY = '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>';
const TRASH = '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18"/><path d="M8 6V4h8v2"/><path d="M19 6l-1 14H6L5 6"/><path d="M10 11v6"/><path d="M14 11v6"/></svg>';

const state = {
  screen: 'plan',
  goalFilter: 'both',
  showAllFamilies: false,
  browseMode: 'start',
  browseFrom: 'plan',

  setupFamilyId: 'research-80-20',
  setupFamilyName: '80/20 Distance + Lifts',
  setupFamilyKind: 'run',
  setupGoal: 'hybrid',
  setupDistance: '10K',
  setupLevel: 'intermediate',
  setupDays: 6,
  moreOptions: false,
  form: {
    weeklyRunKm: '24',
    liftDays: '2',
    raceMin: '40',
    raceDist: '8',
    sessionMinutes: '60',
    equipment: 'Home weights',
    planName: '10K + Strength',
    planNotes: '',
  },

  showWeeks: false,
  firstWeekOpen: true,
  expandedWeek: null,

  planSettings: false,
  editorWeek: 4,
  sessionOverrides: {},
  removed: [],
  slotOpen: false,
  slotSession: null,
  slotPicker: false,
  addSheetOpen: false,
  addDay: 'Mon',

  moreMenu: false,
  toast: null,
};

let toastTimer = null;

function esc(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

function sessionsFor(goal) {
  if (goal === 'strength') {
    return [
      { day: 'Mon', title: 'Full Body', meta: '45 min · 3 sets each', kind: 'lift' },
      { day: 'Wed', title: 'Full Body', meta: '45 min · 3 sets each', kind: 'lift' },
      { day: 'Fri', title: 'Full Body', meta: '45 min · 3 sets each', kind: 'lift' },
    ];
  }
  if (goal === 'running') {
    return [
      { day: 'Mon', title: 'Easy run', meta: '30 min · 5 km', kind: 'run' },
      { day: 'Wed', title: 'Threshold intervals', meta: '3 × 8 min · 45 min', kind: 'run' },
      { day: 'Fri', title: 'Easy run', meta: '25 min · 4 km', kind: 'run' },
      { day: 'Sun', title: 'Long run', meta: '55 min · 9 km', kind: 'run' },
    ];
  }
  return [
    { day: 'Mon', title: 'Easy run', meta: '30 min · 5 km', kind: 'run' },
    { day: 'Tue', title: 'Strength A', meta: '45 min · full body', kind: 'lift' },
    { day: 'Wed', title: 'Easy run', meta: '25 min · 4 km', kind: 'run' },
    { day: 'Thu', title: 'Threshold intervals', meta: '3 × 8 min · 45 min', kind: 'run' },
    { day: 'Fri', title: 'Strength B', meta: '45 min · full body', kind: 'lift' },
    { day: 'Sat', title: 'Long run', meta: '50 min · 8 km', kind: 'run' },
  ];
}

function phasesFor(goal) {
  if (goal === 'strength') {
    return [
      { name: 'Accumulation', from: 1, to: 4 },
      { name: 'Intensification', from: 5, to: 6 },
      { name: 'Deload', from: 7, to: 8 },
    ];
  }
  return [
    { name: 'Base', from: 1, to: 3 },
    { name: 'Build', from: 4, to: 5 },
    { name: 'Peak', from: 6, to: 7 },
    { name: 'Taper', from: 8, to: 8 },
  ];
}

function weeksFor(goal) {
  const kms = goal === 'strength' ? [null, null, null, null, null, null, null, null] : [18, 20, 24, 20, 26, 30, 32, 18];
  const phases = phasesFor(goal);
  const sessions = sessionsFor(goal);
  return Array.from({ length: 8 }, (_, i) => {
    const n = i + 1;
    const phase = phases.find((p) => n >= p.from && n <= p.to)?.name || '';
    return { n, phase, km: kms[i], sessions };
  });
}

function perWeekSummary() {
  if (state.setupGoal === 'strength') return '3 lifts per week';
  if (state.setupGoal === 'running') return '4 runs per week';
  return '4 runs + 2 lifts per week';
}

function previewTitle() {
  if (state.setupGoal === 'hybrid' && state.setupFamilyId === 'research-80-20') return '10K + Strength';
  return state.setupFamilyName;
}

function previewSource() {
  if (state.setupGoal === 'strength') return 'GymMane gym templates';
  if (state.setupFamilyId === 'research-3q2l') return 'FIRST / Run Less, Run Faster';
  if (state.setupFamilyId === 'research-2q') return 'Jack Daniels Running Formula';
  return '80/20 Endurance';
}

function editorSessions() {
  return sessionsFor('hybrid')
    .map((s, i) => ({ ...s, ...(state.sessionOverrides[i] || {}), index: i }))
    .filter((s) => !state.removed.includes(s.index));
}

function groupedEditorSessions() {
  const order = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const map = {};
  for (const s of editorSessions()) (map[s.day] ||= []).push(s);
  return order.filter((d) => map[d]).map((d) => ({ day: d, sessions: map[d] }));
}

function goalLabels() {
  return [
    ['strength', 'Gym'],
    ['running', 'Running'],
    ['hybrid', 'Both'],
  ];
}

function levelLabel(level) {
  return { beginner: 'Beginner', intermediate: 'Intermediate', advanced: 'Advanced' }[level] || 'Intermediate';
}

function toastHtml() {
  return state.toast ? `<div class="toast">${esc(state.toast)}</div>` : '';
}

function showToast(msg) {
  state.toast = msg;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    state.toast = null;
    render();
  }, 2000);
  render();
}

function closeOverlays() {
  state.moreMenu = false;
  state.slotOpen = false;
  state.slotPicker = false;
  state.slotSession = null;
  state.addSheetOpen = false;
}

function renderPlan() {
  return `
    <div class="header">
      <button class="round" data-action="toast" data-msg="Back">‹</button>
      <div class="title">Programmes</div>
      <button class="round" data-action="more" aria-label="More options">···</button>
    </div>
    <div class="scroll flush">
      <div class="card">
        <div class="row-between">
          <span class="eyebrow">Active plan</span>
          <span class="badge">ACTIVE</span>
        </div>
        <div class="hero-title">10K + Strength</div>
        <div class="meta">80/20 Distance + Lifts · Week 4 of 8 · Build</div>
        <div class="week-progress">
          <div class="topline"><span class="small">This week</span><strong>13 / 26 km</strong></div>
          <div class="bar"><i style="width:50%"></i></div>
        </div>
        <div class="today-row" data-action="toast" data-msg="Opens Today">
          <div class="kind run">RUN</div>
          <div style="flex:1;min-width:0">
            <div class="eyebrow">Today · Thu</div>
            <div class="st">Threshold intervals</div>
            <div class="ss">3 × 8 min · 45 min</div>
          </div>
          <span class="chev">›</span>
        </div>
        <button class="schedule-link" data-action="open-editor">
          <span>View 8-week schedule</span>
          <span class="chev">›</span>
        </button>
      </div>
    </div>
    ${state.moreMenu ? moreMenuOverlay() : ''}
    ${toastHtml()}`;
}

function renderStart() {
  return `
    <div class="header">
      <button class="round" data-action="toast" data-msg="Back">‹</button>
      <div class="title">Programmes</div>
      <button class="round" data-action="more" aria-label="More options">···</button>
    </div>
    <div class="scroll flush">
      <div class="card">
        <div class="eyebrow">No active plan</div>
        <div class="hero-title">Start a plan</div>
        <div class="meta">Pick a plan, follow it week by week and finish it.</div>
        <button class="btn primary" style="margin-top:18px;width:100%" data-action="start-browse">Choose a plan</button>
      </div>
    </div>
    ${state.moreMenu ? moreMenuOverlay() : ''}
    ${toastHtml()}`;
}

function renderComplete() {
  return `
    <div class="header">
      <button class="round" data-action="toast" data-msg="Back">‹</button>
      <div class="title">Programmes</div>
    </div>
    <div class="scroll flush">
      <div class="card">
        <div class="eyebrow">Plan complete</div>
        <div class="hero-title">10K + Strength</div>
        <div class="meta">8 weeks finished · 4 runs + 2 lifts per week</div>
        <div class="complete-stats">
          <div class="mini-stat"><div class="k">Weeks</div><div class="v">8</div></div>
          <div class="mini-stat"><div class="k">Sessions</div><div class="v">42</div></div>
          <div class="mini-stat"><div class="k">Distance</div><div class="v">186 km</div></div>
        </div>
        <div class="small" style="margin-top:14px">Nice work. Start another plan when you're ready.</div>
      </div>
      <button class="btn primary" style="width:100%;margin-top:14px" data-action="next-plan">Start next plan</button>
      <div class="center-btn"><button class="textbtn" data-action="finish-done">Done</button></div>
    </div>
    ${toastHtml()}`;
}

function moreMenuOverlay() {
  const active = state.screen === 'plan';
  return `
    <div class="overlay">
      <div class="scrim" data-action="close-overlays"></div>
      <div class="sheet compact small">
        <div class="handle"></div>
        <div class="sheet-scroll" style="padding-top:12px">
          ${active ? '<button class="menu-row" data-action="switch-plan"><span>⇄</span><span>Switch plan</span></button>' : ''}
          <button class="menu-row" data-action="menu-new"><span>＋</span><span>New blank programme</span></button>
          <button class="menu-row" data-action="menu-import"><span>⇣</span><span>Import pack</span></button>
          ${active ? '<button class="menu-row" data-action="finish-plan"><span>✓</span><span>Finish plan</span></button>' : ''}
        </div>
      </div>
    </div>`;
}

function familyCard(f) {
  return `
    <button class="family" data-action="open-setup" data-family="${esc(f.id)}">
      <div class="icon ${f.kind === 'lift' ? 'lift' : ''}">${f.kind === 'lift' ? 'LIFT' : 'RUN'}</div>
      <div class="body">
        <div class="name">${esc(f.name)}</div>
        <div class="desc">${esc(f.desc)}</div>
        <div class="days">${esc(f.days)}</div>
      </div>
      <span class="chev">›</span>
    </button>`;
}

function renderBrowse() {
  const list = FAMILIES[state.goalFilter];
  const shown = state.showAllFamilies ? list : list.slice(0, 3);
  return `
    <div class="header">
      <button class="round" data-action="browse-back">‹</button>
      <div class="title">${state.browseMode === 'switch' ? 'Switch plan' : 'Choose a plan'}</div>
    </div>
    <div class="scroll flush">
      ${state.browseMode === 'switch' ? '<div class="small muted" style="margin:2px 2px 12px">Starting a plan replaces your current one.</div>' : ''}
      <div class="seg">
        ${[['gym', 'Gym'], ['running', 'Running'], ['both', 'Both']]
          .map(([k, l]) => `<button class="${state.goalFilter === k ? 'on' : ''}" data-action="goal-filter" data-goal="${k}">${l}</button>`)
          .join('')}
      </div>
      <div class="label section-label">Recommended for you</div>
      ${shown.map(familyCard).join('')}
      ${list.length > 3
        ? `<div class="center-btn"><button class="textbtn" data-action="toggle-all">${state.showAllFamilies ? 'Show fewer' : `Show all ${list.length} programmes`}</button></div>`
        : ''}
    </div>`;
}

function moreOptionsBox() {
  const f = state.form;
  return `
    <div class="more-box">
      <div class="more-section">
        <div class="eyebrow">Weekly volume</div>
        <div class="field-row">
          <div class="field"><label>Run km / week</label><input data-form="weeklyRunKm" value="${esc(f.weeklyRunKm)}"></div>
          <div class="field"><label>Lift days / week</label><input data-form="liftDays" value="${esc(f.liftDays)}"></div>
        </div>
      </div>
      <div class="more-section">
        <div class="eyebrow">Recent race</div>
        <div class="field-row">
          <div class="field"><label>Time (min)</label><input data-form="raceMin" value="${esc(f.raceMin)}"></div>
          <div class="field"><label>Distance (km)</label><input data-form="raceDist" value="${esc(f.raceDist)}"></div>
        </div>
        <div class="pace">Pace: 5:00 /km</div>
      </div>
      <div class="more-section">
        <div class="eyebrow">Preferred days</div>
        <div class="chips">
          ${['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
            .map((d, i) => `<button class="chip ${[1, 2, 4, 6].includes(i + 1) ? 'on' : ''}" data-action="toast" data-msg="Preferred day">${d[0]}</button>`)
            .join('')}
        </div>
        <div class="sub-label">Long / key day</div>
        <div class="chips">
          ${['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
            .map((d, i) => `<button class="chip ${i === 6 ? 'on' : ''}" data-action="toast" data-msg="Long day">${d[0]}</button>`)
            .join('')}
        </div>
      </div>
      <div class="more-section">
        <div class="eyebrow">Session &amp; equipment</div>
        <div class="field-label">Max session</div>
        <div class="chips">
          ${['45', '60', '75', '90']
            .map((v) => `<button class="chip ${f.sessionMinutes === v ? 'on' : ''}" data-action="set-option" data-group="sessionMinutes" data-value="${v}">${v} min</button>`)
            .join('')}
        </div>
        <div class="field-label" style="margin-top:10px">Equipment</div>
        <div class="chips">
          ${['Full gym', 'Home weights', 'Bodyweight']
            .map((v) => `<button class="chip ${f.equipment === v ? 'on' : ''}" data-action="set-option" data-group="equipment" data-value="${esc(v)}">${v}</button>`)
            .join('')}
        </div>
      </div>
      <div class="more-section">
        <div class="eyebrow">Dates</div>
        <div class="date-row"><span>Start date</span><span>Mon 28 Dec</span><span class="chev">›</span></div>
        <div class="date-row"><span>Event date</span><span class="muted">None</span><span class="chev">›</span></div>
      </div>
    </div>`;
}

function renderSetup() {
  const goal = state.setupGoal;
  const distances = ['General', '5K', '10K', 'Half', 'Marathon'];
  return `
    <div class="sheet-wrap">
      <div class="sheet-screen">
        <div class="handle"></div>
        <div class="sheet-head">
          <button class="round" data-action="back-browse">‹</button>
          <div>
            <div class="eyebrow">Tailor plan</div>
            <div class="sheet-title">Setup</div>
          </div>
        </div>
        <div class="sheet-scroll">
          <div class="plan-source">${esc(state.setupFamilyName)}</div>
          <div class="hint"><span class="dot"></span><span>Prefilled from your training. Edit anything.</span></div>

          <div class="label">Goal</div>
          <div class="seg">
            ${goalLabels().map(([k, l]) => `<button class="${goal === k ? 'on' : ''}" data-action="setup-goal" data-goal="${k}">${l}</button>`).join('')}
          </div>
          ${goal !== 'strength' ? `
            <div class="sub-label">Distance</div>
            <div class="chips">
              ${distances.map((d) => `<button class="chip ${state.setupDistance === d ? 'on' : ''}" data-action="setup-distance" data-value="${d}">${d}</button>`).join('')}
            </div>` : ''}

          <div class="label">Experience</div>
          <div class="seg">
            ${[['beginner', 'Beginner'], ['intermediate', 'Intermediate'], ['advanced', 'Advanced']]
              .map(([k, l]) => `<button class="${state.setupLevel === k ? 'on' : ''}" data-action="setup-level" data-value="${k}">${l}</button>`)
              .join('')}
          </div>

          <div class="label">Days per week</div>
          <div class="chips">
            ${[2, 3, 4, 5, 6].map((d) => `<button class="chip ${state.setupDays === d ? 'on' : ''}" data-action="setup-days" data-value="${d}">${d}</button>`).join('')}
          </div>

          <button class="more-toggle" data-action="toggle-more">
            <span class="mt-title">More options</span>
            <span class="mt-sub">volume, race, days, equipment, dates</span>
            <span class="chev">${state.moreOptions ? '⌃' : '⌄'}</span>
          </button>
          ${state.moreOptions ? moreOptionsBox() : ''}
        </div>
        <div class="sticky" style="padding-top:12px">
          <button class="btn primary" data-action="open-preview">Preview plan</button>
        </div>
      </div>
    </div>`;
}

function previewWeekCard(w, expanded) {
  const meta = `${w.km != null ? `${w.km} km · ` : ''}${w.sessions.length} sessions`;
  return `
    <div class="week">
      <button class="week-head" data-action="toggle-week" data-week="${w.n}">
        <span class="wn">Week ${w.n} · ${w.phase}</span>
        <span class="wm">${meta}</span>
        <span class="chev">${expanded ? '⌃' : '›'}</span>
      </button>
      ${expanded ? `
        <div class="week-body">
          ${w.sessions.map((s) => `
            <div class="session-line">
              <span class="day-tag ${s.kind === 'lift' ? 'lift' : ''}">${s.day}</span>
              <span class="st">${esc(s.title)}</span>
              <span class="sm">${esc(s.meta)}</span>
            </div>`).join('')}
        </div>` : ''}
    </div>`;
}

function renderPreview() {
  const goal = state.setupGoal;
  const phases = phasesFor(goal);
  const weeks = weeksFor(goal);
  const first = weeks[0];
  return `
    <div class="sheet-wrap">
      <div class="sheet-screen">
        <div class="handle"></div>
        <div class="sheet-head">
          <button class="round" data-action="edit-setup">‹</button>
          <div>
            <div class="eyebrow">Preview</div>
            <div class="sheet-title">Your plan</div>
          </div>
        </div>
        <div class="sheet-scroll">
          <div class="card">
            <div class="eyebrow">8-week plan</div>
            <div class="preview-title">${esc(previewTitle())}</div>
            <div class="meta">${esc(perWeekSummary())}${goal === 'strength' ? '' : ` · ${esc(state.setupDistance)}`}</div>
            <div class="phases">
              ${phases.map((p) => `
                <div class="phase" style="flex:${p.to - p.from + 1}">
                  <div class="pbar"><i></i></div>
                  <div class="pl">${p.name}</div>
                  <div class="pw">${p.from === p.to ? `Week ${p.from}` : `Weeks ${p.from}–${p.to}`}</div>
                </div>`).join('')}
            </div>
            <div class="disclaimer">Training suggestion — adjust to how you feel.</div>
          </div>
          <div style="height:12px"></div>
          ${previewWeekCard(first, state.firstWeekOpen)}
          ${state.showWeeks ? weeks.slice(1).map((w) => previewWeekCard(w, state.expandedWeek === w.n)).join('') : ''}
          <div class="center-btn">
            <button class="textbtn" data-action="show-weeks">${state.showWeeks ? 'Hide extra weeks' : `Show all ${weeks.length} weeks`}</button>
          </div>
          <div class="small muted" style="text-align:center;margin-top:0">Based on ${esc(previewSource())}</div>
        </div>
        <div class="sticky" style="padding-top:12px">
          <button class="btn quiet" data-action="edit-setup">Edit setup</button>
          <button class="btn primary" data-action="start-plan">Start plan</button>
        </div>
      </div>
    </div>`;
}

function planSettingsPanel() {
  return `
    <div class="settings-panel">
      <div class="field"><label>Name</label><input data-form="planName" value="${esc(state.form.planName)}"></div>
      <div class="field"><label>Notes</label><input data-form="planNotes" placeholder="Optional" value="${esc(state.form.planNotes)}"></div>
      <div class="date-row"><span>Start date</span><span>Mon 28 Dec</span><span class="chev">›</span></div>
      <div class="settings-actions">
        <button class="action" data-action="toast" data-msg="Share plan">Share</button>
        <button class="action danger" data-action="toast" data-msg="Delete plan">Delete</button>
      </div>
    </div>`;
}

function renderEditor() {
  const week = state.editorWeek;
  const phases = phasesFor('hybrid');
  const phaseName = phases.find((p) => week >= p.from && week <= p.to)?.name || 'Build';
  const grouped = groupedEditorSessions();
  return `
    <div class="header">
      <button class="round" data-action="back-plan">‹</button>
      <div class="title">Schedule</div>
    </div>
    <div class="scroll flush">
      <button class="settings-collapse" data-action="toggle-plan-settings">
        <div class="body">
          <div class="sc-title">Plan settings</div>
          <div class="sc-sub">10K + Strength · starts Mon 28 Dec</div>
        </div>
        <span class="chev">${state.planSettings ? '⌃' : '›'}</span>
      </button>
      ${state.planSettings ? planSettingsPanel() : ''}

      <div class="weeknav">
        <button class="round ${week <= 1 ? 'disabled' : ''}" data-action="week-prev">‹</button>
        <div class="center">
          <div class="wn">Week ${week} of 8</div>
          <div class="wp">${phaseName}</div>
        </div>
        <button class="round ${week >= 8 ? 'disabled' : ''}" data-action="week-next">›</button>
      </div>

      <div class="weekcard">
        <div class="weekcard-head">
          <div class="field"><label>Phase</label><input data-form="phase" value="${phaseName}"></div>
          <button class="round sm" data-action="toast" data-msg="Duplicate week">${COPY}</button>
          <button class="round sm" style="color:var(--danger)" data-action="toast" data-msg="Delete week">${TRASH}</button>
        </div>
        ${grouped.length ? grouped.map((g) => `
          <div class="day-group">
            <div class="day-name">${g.day}</div>
            ${g.sessions.map((s) => `
              <button class="slot" data-action="open-slot" data-index="${s.index}">
                <div class="kind ${s.kind === 'lift' ? 'lift' : 'run'}">${s.kind === 'lift' ? 'LIFT' : 'RUN'}</div>
                <div class="slot-body">
                  <div class="slot-title">${esc(s.title)}</div>
                  <div class="slot-meta">${esc(s.meta)}</div>
                </div>
                <span class="chev">›</span>
              </button>`).join('')}
          </div>`).join('') : '<div class="small muted" style="margin:8px 2px">No sessions this week.</div>'}
        <button class="ghost" data-action="add-session">+ Add session</button>
      </div>
    </div>
    ${state.slotOpen ? renderSlotSheet() : ''}
    ${state.addSheetOpen ? renderAddSheet() : ''}
    ${toastHtml()}`;
}

function targetRow(name, summary) {
  return `
    <div class="target-row">
      <div style="flex:1;min-width:0">
        <div class="t-name">${esc(name)}</div>
        <div class="t-meta">${esc(summary)}</div>
      </div>
      <button class="edit-pill" data-action="toast" data-msg="Target editor stays as is">Edit</button>
    </div>`;
}

function renderSlotSheet() {
  const s = state.slotSession;
  if (!s) return '';
  if (state.slotPicker) {
    const options = s.kind === 'lift'
      ? [
          { title: 'Strength A', meta: '45 min · full body' },
          { title: 'Strength B', meta: '45 min · full body' },
          { title: 'Full Body', meta: '45 min · 3 sets each' },
        ]
      : [
          { title: 'Easy run', meta: '30 min · 5 km' },
          { title: 'Threshold intervals', meta: '3 × 8 min · 45 min' },
          { title: 'Long run', meta: '55 min · 9 km' },
        ];
    return `
      <div class="overlay">
        <div class="scrim" data-action="close-slot"></div>
        <div class="sheet compact">
          <div class="handle"></div>
          <div class="sheet-head">
            <button class="round" data-action="slot-picker-back">‹</button>
            <div>
              <div class="eyebrow">Change session</div>
              <div class="sheet-title">Choose</div>
            </div>
          </div>
          <div class="sheet-scroll" style="padding-top:12px">
            ${options.map((o) => `
              <button class="option-row" data-action="choose-session" data-title="${esc(o.title)}" data-meta="${esc(o.meta)}">
                <div class="kind ${s.kind === 'lift' ? 'lift' : 'run'}">${s.kind === 'lift' ? 'LIFT' : 'RUN'}</div>
                <span style="flex:1">${esc(o.title)}</span>
                <span class="small muted">${esc(o.meta)}</span>
              </button>`).join('')}
          </div>
        </div>
      </div>`;
  }
  const daySessions = editorSessions().filter((x) => x.day === s.day);
  const pos = daySessions.findIndex((x) => x.index === s.index);
  const actions = [];
  if (daySessions.length > 1 && pos > 0) actions.push('<button class="action" data-action="toast" data-msg="Move earlier">↑ Move up</button>');
  if (daySessions.length > 1 && pos < daySessions.length - 1) actions.push('<button class="action" data-action="toast" data-msg="Move later">↓ Move down</button>');
  actions.push('<button class="action danger" data-action="remove-session">Remove session</button>');

  const targets = s.kind === 'lift'
    ? `<div class="label" style="margin-top:16px">Targets</div>${targetRow('Bench Press', '3 × 8 · 60 kg · 1 warm-up')}`
    : '';

  return `
    <div class="overlay">
      <div class="scrim" data-action="close-slot"></div>
      <div class="sheet compact">
        <div class="handle"></div>
        <div class="sheet-head">
          <div>
            <div class="eyebrow">Edit session</div>
            <div class="sheet-title">${esc(s.title)}</div>
          </div>
        </div>
        <div class="sheet-scroll" style="padding-top:12px">
          <div class="small muted" style="margin-bottom:12px">${s.day} · ${esc(s.meta)}</div>
          <div class="field"><label>Label (optional)</label><input placeholder="e.g. AM or PM"></div>
          <div class="action-row">${actions.join('')}</div>
          ${targets}
          <div class="label" style="margin-top:16px">Session</div>
          <button class="option-row" data-action="slot-picker">
            <span style="flex:1">${s.kind === 'lift' ? 'Strength routine' : 'Run session'}</span>
            <span class="chev">›</span>
          </button>
        </div>
      </div>
    </div>`;
}

function renderAddSheet() {
  return `
    <div class="overlay">
      <div class="scrim" data-action="close-add"></div>
      <div class="sheet compact small">
        <div class="handle"></div>
        <div class="sheet-head">
          <div>
            <div class="eyebrow">New session</div>
            <div class="sheet-title">Add session</div>
          </div>
        </div>
        <div class="sheet-scroll" style="padding-top:12px">
          <div class="field-label">Day</div>
          <div class="chips" style="margin-bottom:14px">
            ${['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
              .map((d) => `<button class="chip ${state.addDay === d ? 'on' : ''}" data-action="add-day" data-day="${d}">${d}</button>`)
              .join('')}
          </div>
          <button class="option-row" data-action="add-kind" data-kind="run">
            <div class="kind run">RUN</div><span style="flex:1">Run session</span><span class="chev">›</span>
          </button>
          <button class="option-row" data-action="add-kind" data-kind="lift">
            <div class="kind lift">LIFT</div><span style="flex:1">Strength routine</span><span class="chev">›</span>
          </button>
        </div>
      </div>
    </div>`;
}

function renderApp() {
  if (state.screen === 'start') return renderStart();
  if (state.screen === 'complete') return renderComplete();
  if (state.screen === 'browse') return renderBrowse();
  if (state.screen === 'setup') return renderSetup();
  if (state.screen === 'preview') return renderPreview();
  if (state.screen === 'editor') return renderEditor();
  return renderPlan();
}

function renderJump() {
  const items = [
    ['start', 'No plan'],
    ['plan', 'My plan'],
    ['complete', 'Complete'],
    ['browse', 'Choose plan'],
    ['setup', 'Setup'],
    ['preview', 'Preview'],
    ['editor', 'Schedule'],
    ['slot', 'Session sheet'],
  ];
  const active = state.slotOpen ? 'slot' : state.screen;
  document.getElementById('jump').innerHTML = items
    .map(([k, l]) => `<button class="${active === k ? 'on' : ''}" data-jump="${k}">${l}</button>`)
    .join('');
}

function render() {
  document.getElementById('app').innerHTML = renderApp();
  renderJump();
}

function jumpTo(key) {
  closeOverlays();
  state.toast = null;
  if (key === 'browse' || key === 'start' || key === 'complete') {
    state.browseMode = 'start';
    state.browseFrom = key === 'complete' ? 'complete' : 'start';
  }
  if (key === 'slot') {
    state.screen = 'editor';
    state.planSettings = false;
    const sessions = editorSessions();
    const chosen = sessions.find((s) => s.kind === 'lift') || sessions[0] || null;
    state.slotSession = chosen;
    state.slotOpen = !!chosen;
    state.slotPicker = false;
  } else {
    state.screen = key;
    if (key === 'browse') {
      state.goalFilter = state.goalFilter || 'both';
      state.showAllFamilies = false;
    }
    if (key === 'setup') {
      if (!state.setupFamilyId) {
        state.setupFamilyId = 'research-80-20';
        state.setupFamilyName = '80/20 Distance + Lifts';
        state.setupFamilyKind = 'run';
        state.setupGoal = 'hybrid';
      }
    }
    if (key === 'preview') {
      state.showWeeks = false;
      state.expandedWeek = null;
      state.firstWeekOpen = true;
    }
    if (key === 'editor') {
      state.planSettings = false;
      state.slotOpen = false;
    }
    if (key === 'plan' || key === 'start' || key === 'complete') {
      state.moreMenu = false;
    }
  }
  render();
}

function openSetupFor(familyId) {
  const list = FAMILIES[state.goalFilter] || [];
  const f = list.find((x) => x.id === familyId) || FAMILIES.both[0];
  state.setupFamilyId = f.id;
  state.setupFamilyName = f.name;
  state.setupFamilyKind = f.kind;
  state.setupGoal = state.goalFilter === 'gym' ? 'strength' : state.goalFilter === 'running' ? 'running' : 'hybrid';
  state.setupDays = state.goalFilter === 'gym' ? 3 : state.goalFilter === 'running' ? 4 : 6;
  state.moreOptions = false;
  state.screen = 'setup';
  render();
}

function handleAction(action, el) {
  switch (action) {
    case 'back-plan':
      state.screen = 'plan';
      render();
      break;
    case 'browse-back':
      state.screen = state.browseFrom || 'plan';
      render();
      break;
    case 'back-browse':
      state.screen = 'browse';
      render();
      break;
    case 'start-browse':
      state.browseMode = 'start';
      state.browseFrom = 'start';
      state.screen = 'browse';
      state.showAllFamilies = false;
      render();
      break;
    case 'switch-plan':
      closeOverlays();
      state.browseMode = 'switch';
      state.browseFrom = 'plan';
      state.screen = 'browse';
      state.showAllFamilies = false;
      render();
      break;
    case 'finish-plan':
      closeOverlays();
      state.screen = 'complete';
      render();
      break;
    case 'next-plan':
      state.browseMode = 'start';
      state.browseFrom = 'complete';
      state.screen = 'browse';
      state.showAllFamilies = false;
      render();
      break;
    case 'finish-done':
      state.screen = 'start';
      render();
      break;
    case 'open-editor':
      state.screen = 'editor';
      state.planSettings = false;
      state.slotOpen = false;
      render();
      break;
    case 'more':
      state.moreMenu = true;
      render();
      break;
    case 'close-overlays':
      closeOverlays();
      render();
      break;
    case 'menu-new':
      closeOverlays();
      showToast('New blank programme');
      break;
    case 'menu-import':
      closeOverlays();
      showToast('Import pack');
      break;
    case 'goal-filter':
      state.goalFilter = el.dataset.goal;
      state.showAllFamilies = false;
      render();
      break;
    case 'toggle-all':
      state.showAllFamilies = !state.showAllFamilies;
      render();
      break;
    case 'open-setup':
      openSetupFor(el.dataset.family);
      break;
    case 'setup-goal': {
      const g = el.dataset.goal;
      state.setupGoal = g;
      if (g === 'strength' && state.setupFamilyKind !== 'lift') {
        state.setupFamilyId = 'gym-fullbody';
        state.setupFamilyName = 'Full Body';
        state.setupFamilyKind = 'lift';
        state.setupDays = 3;
      } else if (g !== 'strength' && state.setupFamilyKind === 'lift') {
        state.setupFamilyId = 'research-80-20';
        state.setupFamilyName = '80/20 Distance + Lifts';
        state.setupFamilyKind = 'run';
        state.setupDays = g === 'running' ? 4 : 6;
      }
      render();
      break;
    }
    case 'setup-distance':
      state.setupDistance = el.dataset.value;
      render();
      break;
    case 'setup-level':
      state.setupLevel = el.dataset.value;
      render();
      break;
    case 'setup-days':
      state.setupDays = Number(el.dataset.value);
      render();
      break;
    case 'toggle-more':
      state.moreOptions = !state.moreOptions;
      render();
      break;
    case 'set-option':
      state.form[el.dataset.group] = el.dataset.value;
      render();
      break;
    case 'open-preview':
      state.screen = 'preview';
      state.showWeeks = false;
      state.expandedWeek = null;
      state.firstWeekOpen = true;
      render();
      break;
    case 'edit-setup':
      state.screen = 'setup';
      render();
      break;
    case 'toggle-week': {
      const n = Number(el.dataset.week);
      if (n === 1) {
        state.firstWeekOpen = !state.firstWeekOpen;
      } else {
        state.expandedWeek = state.expandedWeek === n ? null : n;
      }
      render();
      break;
    }
    case 'show-weeks':
      state.showWeeks = !state.showWeeks;
      if (!state.showWeeks) state.expandedWeek = null;
      render();
      break;
    case 'start-plan':
      state.screen = 'plan';
      showToast('Plan saved and started');
      break;
    case 'toggle-plan-settings':
      state.planSettings = !state.planSettings;
      render();
      break;
    case 'week-prev':
      state.editorWeek = Math.max(1, state.editorWeek - 1);
      render();
      break;
    case 'week-next':
      state.editorWeek = Math.min(8, state.editorWeek + 1);
      render();
      break;
    case 'open-slot': {
      const i = Number(el.dataset.index);
      const s = editorSessions().find((x) => x.index === i);
      if (s) {
        state.slotSession = s;
        state.slotOpen = true;
        state.slotPicker = false;
        render();
      }
      break;
    }
    case 'close-slot':
      state.slotOpen = false;
      state.slotPicker = false;
      state.slotSession = null;
      render();
      break;
    case 'slot-picker':
      state.slotPicker = true;
      render();
      break;
    case 'slot-picker-back':
      state.slotPicker = false;
      render();
      break;
    case 'choose-session': {
      const title = el.dataset.title;
      const meta = el.dataset.meta;
      if (state.slotSession) {
        state.sessionOverrides[state.slotSession.index] = { title, meta };
        state.slotSession = { ...state.slotSession, title, meta };
      }
      state.slotPicker = false;
      render();
      break;
    }
    case 'remove-session':
      if (state.slotSession) {
        state.removed.push(state.slotSession.index);
        state.slotOpen = false;
        state.slotPicker = false;
        state.slotSession = null;
        showToast('Session removed');
      }
      break;
    case 'add-session':
      state.addSheetOpen = true;
      render();
      break;
    case 'close-add':
      state.addSheetOpen = false;
      render();
      break;
    case 'add-day':
      state.addDay = el.dataset.day;
      render();
      break;
    case 'add-kind':
      state.addSheetOpen = false;
      showToast(el.dataset.kind === 'lift' ? 'Pick a strength routine' : 'Pick a run session');
      break;
    case 'toast':
      showToast(el.dataset.msg || 'Prototype action');
      break;
    default:
      break;
  }
}

document.getElementById('app').addEventListener('click', (e) => {
  const el = e.target.closest('[data-action]');
  if (!el) return;
  handleAction(el.dataset.action, el);
});

document.getElementById('app').addEventListener('input', (e) => {
  const el = e.target.closest('[data-form]');
  if (el) state.form[el.dataset.form] = el.value;
});

document.getElementById('jump').addEventListener('click', (e) => {
  const el = e.target.closest('[data-jump]');
  if (el) jumpTo(el.dataset.jump);
});

render();
