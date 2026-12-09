'use strict';

// OpenGolf dashboard. Plain JavaScript on purpose: no build step and
// nothing downloaded, so the page works offline and has no dependencies.
//
// All distances arrive from the server in yards, speeds in mph, apex in
// feet and angles in degrees. Distances are converted to meters here, at
// the point of display, only when the Yards/Meters switch says so.

// ---- state -----------------------------------------------------------------

const state = {
  sessions: [],
  clubs: [],
  session: 'all',            // a session id, or 'all'
  club: 'all',               // a club id, or 'all'
  chartClub: null,           // club shown by the two charts in the first row
  units: localStorage.getItem('opengolf.units') === 'm' ? 'm' : 'yd',
  data: null,                // the answer of /api/shots
  progress: [],
  sort: { key: 'at', dir: 1 },
};

const $ = (id) => document.getElementById(id);
const YARD_IN_METERS = 0.9144;
const FOOT_IN_METERS = 0.3048;

// ---- units and number formatting --------------------------------------------

/** A distance in yards, as the number to display (yards or meters). */
function shown(yards) {
  return state.units === 'm' ? yards * YARD_IN_METERS : yards;
}

function num(value, digits = 0) {
  if (value === null || value === undefined || Number.isNaN(value)) return '';
  return digits ? value.toFixed(digits) : Math.round(value).toLocaleString('en-US');
}

/** "<number> yd" or "<number> m". [digits] forces decimals. */
function dist(yards, digits = 0) {
  if (yards === null || yards === undefined) return '';
  return `${num(shown(yards), digits)} ${state.units}`;
}

/** Apex height: feet, or meters when meters are selected. */
function height(feet) {
  if (feet === null || feet === undefined) return '';
  return state.units === 'm' ? `${num(feet * FOOT_IN_METERS)} m` : `${num(feet)} ft`;
}

/** "3.2 yd R" / "1.0 yd L" / "0". */
function side(offlineYd) {
  if (offlineYd === null || offlineYd === undefined) return '';
  if (Math.abs(offlineYd) < 0.5) return '0';
  return `${dist(Math.abs(offlineYd), 1)} ${offlineYd > 0 ? 'R' : 'L'}`;
}

function dateLabel(iso) {
  return new Date(iso).toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
}

function escape(text) {
  return String(text).replace(/[&<>"']/g, (c) => (
    { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]
  ));
}

// ---- loading -------------------------------------------------------------------

async function get(url) {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`Could not load ${url} (${response.status})`);
  return response.json();
}

async function load() {
  [state.sessions, state.clubs] = await Promise.all([get('/api/sessions'), get('/api/clubs')]);
  const hasShots = state.sessions.some((s) => s.shots > 0);
  $('empty').hidden = hasShots;
  $('content').hidden = !hasShots;
  if (!hasShots) return;

  renderSessionPicker();
  renderClubChips();
  renderProgressClubPicker();
  await refresh();
}

async function refresh() {
  const query = new URLSearchParams();
  if (state.session !== 'all') query.set('session', state.session);
  if (state.club !== 'all') query.set('club', state.club);
  [state.data, state.progress] = await Promise.all([
    get(`/api/shots?${query}`),
    get(`/api/progress?club=${encodeURIComponent(progressClub())}`),
  ]);
  renderAll();
}

// ---- filters ----------------------------------------------------------------------

function option(value, text) {
  const node = document.createElement('option');
  node.value = value;
  node.textContent = text;
  return node;
}

function renderSessionPicker() {
  const select = $('session');
  select.innerHTML = '';
  select.appendChild(option('all', `All sessions (${state.sessions.length})`));
  for (const session of state.sessions) {
    const when = new Date(session.startedAt);
    const day = when.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
    const time = when.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit' });
    select.appendChild(option(session.id, `${day}, ${time} · ${session.shots} shots`));
  }
  if (state.session !== 'all' && !state.sessions.some((s) => s.id === state.session)) {
    state.session = 'all';
  }
  select.value = state.session;
}

function renderClubChips() {
  const wrap = $('clubs');
  wrap.innerHTML = '';
  const add = (id, text) => {
    const node = document.createElement('button');
    node.className = 'chip';
    node.textContent = text;
    node.setAttribute('aria-pressed', String(id === state.club));
    node.addEventListener('click', () => {
      state.club = id;
      renderClubChips();
      refresh();
    });
    wrap.appendChild(node);
  };
  add('all', 'All clubs');
  for (const club of state.clubs) add(club.id, club.label);
  if (state.club !== 'all' && !state.clubs.some((c) => c.id === state.club)) {
    state.club = 'all';
    renderClubChips();
  }
}

/** The two charts in the first row each show one club: a carry average
 *  across different clubs would mean nothing. They follow the club chosen
 *  in the filters, or their own picker when "All clubs" is selected. */
function progressClub() {
  return state.club !== 'all' ? state.club : state.chartClub;
}

function renderProgressClubPicker() {
  const select = $('chart-club');
  select.innerHTML = '';
  for (const club of state.clubs) select.appendChild(option(club.id, club.label));
  if (!state.clubs.some((c) => c.id === state.chartClub)) {
    state.chartClub = state.clubs[0] ? state.clubs[0].id : null;
  }
  select.value = state.chartClub;
  select.disabled = state.club !== 'all';
  select.title = state.club === 'all' ? '' : 'Following the club chosen above';
}

// ---- drawing helpers -----------------------------------------------------------------

const NS = 'http://www.w3.org/2000/svg';

function el(tag, attrs, parent) {
  const node = document.createElementNS(NS, tag);
  for (const key in attrs) node.setAttribute(key, attrs[key]);
  if (parent) parent.appendChild(node);
  return node;
}

function text(parent, x, y, str, attrs = {}) {
  const node = el('text', { x, y, ...attrs }, parent);
  node.textContent = str;
  return node;
}

function hover(node, str) {
  const title = document.createElementNS(NS, 'title');
  title.textContent = str;
  node.appendChild(title);
}

function css(name) {
  return getComputedStyle(document.documentElement).getPropertyValue(name).trim();
}

const MUTED = { fill: css('--muted'), 'font-size': 10.5 };

/** An empty plot with grid lines and labels on the left. Returns the
 *  <svg> plus x(unit 0..1) and y(value) pixel mappings. */
function plot(container, { width, height, min, max, ticks = 4 }) {
  const left = 50, right = 14, top = 14, bottom = 30;
  const svg = el('svg', { viewBox: `0 0 ${width} ${height}`, role: 'img' }, container);
  const x = (unit) => left + unit * (width - left - right);
  const y = (value) => top + ((max - value) / (max - min)) * (height - top - bottom);
  for (let i = 0; i <= ticks; i++) {
    const value = min + ((max - min) * i) / ticks;
    el('line', { x1: left, x2: width - right, y1: y(value), y2: y(value), stroke: css('--stroke') }, svg);
    text(svg, left - 8, y(value) + 3.5, num(shown(value)), { ...MUTED, 'text-anchor': 'end' });
  }
  return { svg, x, y, left, right, height };
}

/** How far a shot sat from the average: within one standard deviation is
 *  "good", within two "warn", beyond that "bad". Same idea as the app. */
function rating(value, mean, sd) {
  if (!(sd > 0)) return 'good';
  const z = Math.abs(value - mean) / sd;
  return z <= 1 ? 'good' : z <= 2 ? 'warn' : 'bad';
}

function noData(container, message) {
  container.innerHTML = `<p class="note">${escape(message)}</p>`;
}

// ---- charts -------------------------------------------------------------------------

function drawTrend() {
  const box = $('trend');
  const shots = state.data.shots.filter((s) => s.clubId === progressClub());
  const club = state.clubs.find((c) => c.id === progressClub());
  $('trend-note').textContent = shots.length === 0 ? '' : (
    `Every shot with the ${club ? club.label : 'selected club'} in time order. `
    + 'Green is within the usual spread of the average, amber is outside it.'
  );
  if (shots.length === 0) return noData(box, 'No shots with this club in this selection.');

  const carries = shots.map((s) => s.carryYd);
  const avgCarry = carries.reduce((a, b) => a + b, 0) / carries.length;
  const carrySd = carries.length > 1
    ? Math.sqrt(carries.reduce((n, c) => n + (c - avgCarry) ** 2, 0) / (carries.length - 1))
    : 0;
  const room = Math.max(Math.max(...carries) - Math.min(...carries), 4) * 0.4;
  const area = plot(box, {
    width: 540, height: 250,
    min: Math.min(...carries) - room,
    max: Math.max(...carries) + room,
  });
  const { svg, x, y, left, right, height } = area;
  const at = (i) => x(shots.length === 1 ? 0.5 : i / (shots.length - 1));

  // The average, as a dashed reference line.
  el('line', { x1: left, x2: 540 - right, y1: y(avgCarry), y2: y(avgCarry), stroke: css('--accent'), 'stroke-dasharray': '6 5', 'stroke-width': 1.4 }, svg);

  const points = shots.map((s, i) => `${i ? 'L' : 'M'}${at(i)},${y(s.carryYd)}`).join(' ');
  el('path', { d: points, fill: 'none', stroke: css('--muted'), 'stroke-width': 1.6, 'stroke-linejoin': 'round' }, svg);
  shots.forEach((shot, i) => {
    const dot = el('circle', {
      cx: at(i), cy: y(shot.carryYd), r: 4.5,
      fill: css(`--${rating(shot.carryYd, avgCarry, carrySd)}`),
      stroke: css('--surface'), 'stroke-width': 1.5,
    }, svg);
    hover(dot, `Shot ${i + 1}: ${dist(shot.carryYd, 1)}`);
  });
  text(svg, left, height - 9, 'Shot 1', MUTED);
  text(svg, 540 - right, height - 9, `Shot ${shots.length}`, { ...MUTED, 'text-anchor': 'end' });
}

function drawProgress() {
  const box = $('progress');
  const rows = state.progress;
  const club = state.clubs.find((c) => c.id === progressClub());
  $('progress-note').textContent = rows.length === 0 ? '' : (
    `Average carry per session with the ${club ? club.label : 'selected club'}. `
    + 'The bars show how spread out that session was.'
  );
  if (rows.length === 0) return noData(box, 'No sessions with this club yet.');

  const lows = rows.map((r) => r.avgCarry - (r.carrySd || 0));
  const highs = rows.map((r) => r.avgCarry + (r.carrySd || 0));
  const area = plot(box, {
    width: 540, height: 250,
    min: Math.min(...lows) - 6, max: Math.max(...highs) + 6,
  });
  const { svg, x, y, height } = area;
  const at = (i) => x(rows.length === 1 ? 0.5 : i / (rows.length - 1));

  if (rows.length > 1) {
    const points = rows.map((row, i) => `${i ? 'L' : 'M'}${at(i)},${y(row.avgCarry)}`).join(' ');
    el('path', { d: points, fill: 'none', stroke: css('--accent'), 'stroke-width': 2 }, svg);
  }
  rows.forEach((row, i) => {
    const group = el('g', {}, svg);
    if (row.carrySd > 0) {
      el('line', {
        x1: at(i), x2: at(i),
        y1: y(row.avgCarry - row.carrySd), y2: y(row.avgCarry + row.carrySd),
        stroke: css('--accent'), 'stroke-width': 6, 'stroke-opacity': 0.28, 'stroke-linecap': 'round',
      }, group);
    }
    el('circle', { cx: at(i), cy: y(row.avgCarry), r: 5, fill: css('--accent-fill'), stroke: css('--on-accent'), 'stroke-width': 1.5 }, group);
    hover(group, `${dateLabel(row.date)}: ${row.shots} shots, average ${dist(row.avgCarry, 1)}`);
  });
  rows.forEach((row, i) => {
    const anchor = rows.length === 1 ? 'middle' : i === 0 ? 'start' : i === rows.length - 1 ? 'end' : 'middle';
    text(svg, at(i), height - 9, dateLabel(row.date), { ...MUTED, 'text-anchor': anchor });
  });
}

function drawPattern(shots) {
  const box = $('pattern');
  if (shots.length === 0) return noData(box, 'No shots in this selection.');
  const width = 540, height = 320, left = 54, right = 18, top = 14, bottom = 34;
  box.innerHTML = '';
  const svg = el('svg', { viewBox: `0 0 ${width} ${height}`, role: 'img' }, box);

  const carries = shots.map((s) => s.carryYd);
  const yMin = Math.min(...carries) - 12, yMax = Math.max(...carries) + 12;
  const half = Math.max(8, ...shots.map((s) => Math.abs(s.offlineYd || 0))) * 1.35;
  // One scale for both directions, so the pattern keeps its true shape.
  const scale = Math.min((width - left - right) / (2 * half), (height - top - bottom) / (yMax - yMin));
  const centre = left + (width - left - right) / 2;
  const px = (offline) => centre + offline * scale;
  const py = (carry) => height - bottom - (carry - yMin) * scale;

  // The target line down the middle.
  el('line', { x1: centre, x2: centre, y1: top, y2: height - bottom, stroke: css('--muted'), 'stroke-dasharray': '5 5' }, svg);
  for (let i = 0; i <= 2; i++) {
    const carry = yMin + 12 + ((yMax - yMin - 24) * i) / 2;
    el('line', { x1: left, x2: width - right, y1: py(carry), y2: py(carry), stroke: css('--stroke') }, svg);
    text(svg, left - 8, py(carry) + 3.5, num(shown(carry)), { ...MUTED, 'text-anchor': 'end' });
  }
  const off = Math.min(half, 15);
  [[-off, 'L'], [0, ''], [off, 'R']].forEach(([value, suffix]) => {
    const name = value === 0 ? '0' : `${num(shown(Math.abs(value)))} ${suffix}`;
    text(svg, px(value), height - 12, name, { ...MUTED, 'text-anchor': 'middle' });
  });

  // The usual spread: an oval one standard deviation each way.
  const stats = state.data.stats;
  if (stats.offlineSd !== null && stats.carrySd !== null) {
    const oval = {
      cx: px(stats.avgOffline), cy: py(stats.avgCarry),
      rx: Math.max(stats.offlineSd, 0.6) * scale, ry: Math.max(stats.carrySd, 1.5) * scale,
    };
    el('ellipse', { ...oval, fill: css('--accent'), 'fill-opacity': 0.12 }, svg);
    el('ellipse', { ...oval, fill: 'none', stroke: css('--accent'), 'stroke-dasharray': '6 5', 'stroke-width': 1.5 }, svg);
  }
  shots.forEach((shot) => {
    const dot = el('circle', {
      cx: px(shot.offlineYd || 0), cy: py(shot.carryYd), r: 4.5,
      fill: css(`--${rating(shot.carryYd, stats.avgCarry, stats.carrySd)}`),
      stroke: css('--surface'), 'stroke-width': 1.5,
    }, svg);
    hover(dot, `${shot.club}: ${dist(shot.carryYd, 1)}, ${side(shot.offlineYd)} offline`);
  });
}

// ---- tiles and tables ----------------------------------------------------------------

function drawTiles() {
  const s = state.data.stats;
  const tiles = [
    ['Shots', num(s.shots), '', ''],
    ['Avg carry', num(shown(s.avgCarry)), state.units, 'accent'],
    ['Best carry', num(shown(s.bestCarry)), state.units, ''],
    ['Avg total', num(shown(s.avgTotal)), state.units, ''],
    ['Dispersion', s.carrySd === null ? '' : `±${num(shown(s.carrySd), 1)}`, state.units, ''],
    ['Avg offline', side(s.avgOffline) === '0' ? '0' : side(s.avgOffline), '', ''],
    ['Ball speed', num(s.avgBall), 'mph', ''],
    ['Club speed', num(s.avgClub), 'mph', ''],
    ['Smash', num(s.avgSmash, 2), '', ''],
  ];
  $('tiles').innerHTML = tiles.map(([name, value, unit, extra]) => `
    <div class="tile ${extra}">
      <div class="label">${name}</div>
      <div class="value">${value}${unit ? `<small>${unit}</small>` : ''}</div>
    </div>`).join('');
}

function drawBreakdown() {
  const card = $('breakdown-card');
  card.hidden = state.club !== 'all';   // one club chosen: nothing to compare
  if (card.hidden) return;
  const clubs = [...state.data.clubs].sort((a, b) => b.stats.avgCarry - a.stats.avgCarry);
  $('breakdown').innerHTML = `
    <thead><tr>
      <th>Club</th><th>Shots</th><th>Avg carry</th><th>Best</th><th>Spread</th>
      <th>Ball speed</th><th>Smash</th><th>Avg offline</th>
    </tr></thead>
    <tbody>
      ${clubs.map((c) => `
        <tr>
          <td>${escape(c.label)}</td>
          <td>${c.shots}</td>
          <td class="best">${num(shown(c.stats.avgCarry))}</td>
          <td>${num(shown(c.stats.bestCarry))}</td>
          <td>${c.stats.carrySd === null ? '' : `±${num(shown(c.stats.carrySd), 1)}`}</td>
          <td>${num(c.stats.avgBall)}</td>
          <td>${num(c.stats.avgSmash, 2)}</td>
          <td>${side(c.stats.avgOffline)}</td>
        </tr>`).join('')}
    </tbody>`;
}

const COLUMNS = [
  { key: 'at', name: 'Time', value: (s) => new Date(s.at).getTime(),
    cell: (s) => new Date(s.at).toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: false }) },
  { key: 'club', name: 'Club', left: true, cell: (s) => escape(s.club) },
  { key: 'ballMph', name: 'Ball', cell: (s) => num(s.ballMph, 1) },
  { key: 'clubMph', name: 'Club speed', cell: (s) => num(s.clubMph, 1) },
  { key: 'smash', name: 'Smash', cell: (s) => num(s.smash, 2) },
  { key: 'carryYd', name: 'Carry', best: true, cell: (s) => dist(s.carryYd, 1) },
  { key: 'totalYd', name: 'Total', cell: (s) => dist(s.totalYd, 1) },
  { key: 'offlineYd', name: 'Offline', cell: (s) => side(s.offlineYd) },
  { key: 'apexFt', name: 'Apex', cell: (s) => height(s.apexFt) },
];

function drawShots() {
  const shots = state.data.shots;
  const { key, dir } = state.sort;
  const column = COLUMNS.find((c) => c.key === key);
  const sorted = [...shots].sort((a, b) => {
    const av = column.value ? column.value(a) : a[key];
    const bv = column.value ? column.value(b) : b[key];
    if (av === bv) return 0;
    return (av > bv ? 1 : -1) * dir;      // missing values sort last either way
  });
  const best = shots.length ? Math.max(...shots.map((s) => s.carryYd)) : null;
  $('shots').innerHTML = `
    <thead><tr>
      <th>#</th>
      ${COLUMNS.map((c) => `
        <th data-key="${c.key}" class="${c.left ? 'left ' : ''}${c.key === key ? `sorted ${dir === 1 ? 'asc' : 'desc'}` : ''}">${c.name}</th>`).join('')}
    </tr></thead>
    <tbody>
      ${sorted.map((s, i) => `
        <tr>
          <td class="muted">${i + 1}</td>
          ${COLUMNS.map((c) => `<td class="${c.left ? 'left ' : ''}${c.best && s.carryYd === best ? 'best-chip' : ''}">${c.cell(s)}</td>`).join('')}
        </tr>`).join('')}
    </tbody>`;
  document.querySelectorAll('#shots th[data-key]').forEach((th) => {
    th.addEventListener('click', () => {
      const next = th.dataset.key;
      state.sort = { key: next, dir: state.sort.key === next ? -state.sort.dir : 1 };
      drawShots();
    });
  });
}

function drawContext() {
  const sessions = state.session === 'all'
    ? state.sessions
    : state.sessions.filter((s) => s.id === state.session);
  const mock = sessions.length > 0 && sessions.every((s) => s.source === 'mock');
  $('context').innerHTML = `${sessions.length} session${sessions.length === 1 ? '' : 's'}`
    + ` · ${num(state.data.shots.length)} shots`
    + (mock ? ' <span class="mock">Mock data</span>' : '');
}

function renderAll() {
  if (!state.data) return;
  drawContext();
  drawTiles();
  drawTrend();
  drawProgress();
  drawPattern(state.data.shots);
  drawBreakdown();
  drawShots();
}

// ---- export -----------------------------------------------------------------------------

function exportCsv() {
  const unit = state.units;
  const d = (yards, digits = 1) => (yards === null ? '' : shown(yards).toFixed(digits));
  const header = [
    'shot_number', 'timestamp', 'club', 'ball_speed_mph', 'club_speed_mph', 'smash_factor',
    `carry_${unit}`, `total_${unit}`, `offline_${unit}`, 'launch_angle_deg', 'apex_ft',
  ];
  const rows = state.data.shots.map((s, i) => [
    i + 1, new Date(s.at).toISOString(), s.club,
    s.ballMph.toFixed(1), s.clubMph.toFixed(1), s.smash.toFixed(3),
    d(s.carryYd), d(s.totalYd), d(s.offlineYd),
    s.launch === null ? '' : s.launch.toFixed(1), s.apexFt === null ? '' : s.apexFt.toFixed(1),
  ]);
  const lines = [
    `# distances in ${unit === 'm' ? 'meters' : 'yards'}; speeds mph; launch degrees; apex feet`,
    header.join(','),
    ...rows.map((row) => row.map(csvCell).join(',')),
  ];
  const blob = new Blob([`${lines.join('\n')}\n`], { type: 'text/csv' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = `opengolf-shots-${new Date().toISOString().slice(0, 10)}.csv`;
  link.click();
  URL.revokeObjectURL(url);
}

function csvCell(value) {
  const str = String(value);
  return /[",\n]/.test(str) ? `"${str.replace(/"/g, '""')}"` : str;
}

// ---- controls -----------------------------------------------------------------------------

function renderUnits() {
  document.querySelectorAll('#units button').forEach((b) => {
    b.setAttribute('aria-pressed', String(b.dataset.units === state.units));
  });
}

function renderTheme() {
  const dark = document.documentElement.dataset.theme === 'dark';
  // Sun and moon shapes in the style of the app's Lucide icons.
  $('theme').innerHTML = dark
    ? '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/></svg>'
    : '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z"/></svg>';
}

function wire() {
  document.querySelectorAll('#units button').forEach((b) => {
    b.addEventListener('click', () => {
      state.units = b.dataset.units;
      localStorage.setItem('opengolf.units', state.units);
      renderUnits();
      renderAll();
    });
  });
  $('theme').addEventListener('click', () => {
    const dark = document.documentElement.dataset.theme === 'dark';
    const next = dark ? 'light' : 'dark';
    document.documentElement.dataset.theme = next;
    localStorage.setItem('opengolf.theme', next);
    renderTheme();
    renderAll();   // charts read their colors from the theme
  });
  $('session').addEventListener('change', (event) => {
    state.session = event.target.value;
    refresh();
  });
  $('chart-club').addEventListener('change', (event) => {
    state.chartClub = event.target.value;
    refresh();
  });
  $('csv').addEventListener('click', exportCsv);
}

wire();
renderUnits();
renderTheme();
load().catch((error) => {
  console.error(error);
  $('empty').hidden = false;
  $('content').hidden = true;
  $('empty').querySelector('h1').textContent = 'The dashboard could not load its data';
  $('empty').querySelector('p').textContent = 'Is the server still running? Start it with the command below, then refresh.';
});
