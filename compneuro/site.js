/*
 * BME 450/550 Computational Neuroscience: renders every page part that comes
 * from course.js (the schedule, modules, next class, TA rotation, grading
 * weights, the question shortlist), and checks course.js for slips.
 *
 * Nothing here needs editing when dates or assignments change: edit course.js.
 * Add ?today=2027-02-10 to any page's address to see it as of that date.
 */
(function () {
    'use strict';
    const C = window.COURSE;
    if (!C) return;

    const DAY = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const DAY_LONG = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const MON_LONG = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    const warnings = [];

    // ---- Dates, held as local midnight so arithmetic never crosses a time zone.
    function parse(s, where) {
        const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s || '');
        if (!m) { warnings.push(`${where}: "${s}" is not a date written YYYY-MM-DD.`); return null; }
        const d = new Date(+m[1], +m[2] - 1, +m[3]);
        if (d.getMonth() !== +m[2] - 1) { warnings.push(`${where}: "${s}" is not a real date.`); return null; }
        return d;
    }
    const key = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
    const addDays = (d, n) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);
    const monday = d => addDays(d, -((d.getDay() + 6) % 7));
    const fmt = d => `${DAY[d.getDay()]} ${MON[d.getMonth()]} ${d.getDate()}`;
    const fmtShort = d => `${MON[d.getMonth()]} ${d.getDate()}`;
    const fmtLong = d => `${DAY_LONG[d.getDay()]}, ${MON_LONG[d.getMonth()]} ${d.getDate()}`;
    function fmtRange(a, b) {
        if (!b || key(a) === key(b)) return fmtShort(a);
        return a.getMonth() === b.getMonth() ? `${fmtShort(a)} to ${b.getDate()}` : `${fmtShort(a)} to ${fmtShort(b)}`;
    }
    const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

    function today() {
        const q = new URLSearchParams(location.search).get('today');
        if (q) { const d = parse(q, 'The ?today= address'); if (d) return d; }
        const n = new Date();
        return new Date(n.getFullYear(), n.getMonth(), n.getDate());
    }
    const TODAY = today();

    // ---- Build the term from course.js.
    const first = parse(C.firstClass, 'firstClass');
    const last = parse(C.lastClass, 'lastClass');
    const breaks = (C.breaks || []).map((b, i) => ({ ...b, s: parse(b.start, `breaks[${i}].start`), e: parse(b.end, `breaks[${i}].end`) })).filter(b => b.s && b.e);
    const inBreak = d => breaks.find(b => d >= b.s && d <= b.e);
    const isMeetingDay = d => (C.meetingDays || []).includes(d.getDay());

    const assignments = [];
    const ids = new Set();
    (C.modules || []).forEach(mod => (mod.assignments || []).forEach(a => {
        if (ids.has(a.id)) warnings.push(`Assignment ${a.id} appears twice.`);
        ids.add(a.id);
        const L = parse(a.launch, `${a.id} launch`), D = parse(a.due, `${a.id} due`);
        assignments.push({ ...a, module: mod, L, D });
    }));
    const modFirst = new Map();
    for (const a of assignments) if (a.L && (!modFirst.has(a.module) || a.L < modFirst.get(a.module).L)) modFirst.set(a.module, a);

    const specials = new Map();
    (C.sessions || []).forEach((s, i) => { const d = parse(s.date, `sessions[${i}]`); if (d) specials.set(key(d), { ...s, d }); });

    // Every class from the first to the last, with what happens in it.
    const classes = [];
    const classByKey = new Map();
    if (first && last) {
        for (let d = first; d <= last; d = addDays(d, 1)) {
            if (!isMeetingDay(d)) continue;
            const k = key(d);
            const brk = inBreak(d);
            const c = { d, k, brk, launches: [], reports: [], special: specials.get(k) || null };
            classes.push(c);
            if (!brk) classByKey.set(k, c);
        }
    }
    for (const a of assignments) {
        for (const [d, field, list] of [[a.L, 'launch', 'launches'], [a.D, 'due', 'reports']]) {
            if (!d) continue;
            const c = classByKey.get(key(d));
            if (c) c[list].push(a);
            else if (inBreak(d)) warnings.push(`${a.id} ${field} date ${fmt(d)} falls in ${inBreak(d).title.toLowerCase()}.`);
            else warnings.push(`${a.id} ${field} date ${fmt(d)} is not a class day.`);
        }
        if (a.L && a.D && a.D <= a.L) warnings.push(`${a.id} is due (${fmt(a.D)}) on or before its launch (${fmt(a.L)}).`);
    }
    for (const s of specials.values()) {
        if (!classByKey.has(key(s.d))) warnings.push(`The session on ${fmt(s.d)} (${s.title || s.note}) is not on a class day.`);
    }
    if (C.grading) {
        const sum = C.grading.reduce((t, g) => t + (+g.weight || 0), 0);
        if (sum !== 100) warnings.push(`The grading weights add up to ${sum}%, not 100%.`);
    }
    const demo = C.demoDay ? { ...C.demoDay, s: parse(C.demoDay.start, 'demoDay.start'), e: parse(C.demoDay.end, 'demoDay.end') } : null;

    // ---- How one class is written.
    const link = a => `<a href="modules.html#${esc(a.id)}">${esc(a.id)}</a>`;
    function classHTML(c, opts = {}) {
        if (c.brk) return `<div class="session none"><span class="date">${fmt(c.d)}</span><span class="what">No class, ${esc(c.brk.title.toLowerCase())}</span></div>`;
        const s = c.special || {};
        const parts = [];
        const reports = s.noReport ? [] : c.reports;
        if (reports.length) parts.push(`Report ${reports.map(link).join(' and ')}`);
        if (c.launches.length) parts.push(`${parts.length ? 'then launch' : 'Launch'} ${c.launches.map(link).join(' and ')}`);
        const derived = parts.join(', ');
        let what = s.title ? esc(s.title) : derived;
        const sub = s.title && derived ? derived : '';
        if (!what) what = 'Class';
        const notes = [];
        if (sub) notes.push(sub);
        for (const a of c.launches) {
            notes.push(`<b>${esc(a.id)}</b>: ${esc(a.title)}. Due ${fmt(a.D)}.${a.light ? ' <span class="tag">light</span>' : ''}`);
            if (a.scheduleNote) notes.push(esc(a.scheduleNote));
        }
        if (s.note) notes.push(esc(s.note));
        const modLabel = opts.modules !== false ? c.launches.filter(a => modFirst.get(a.module) === a)
            .map(a => `<span class="module-label">Module ${a.module.number} begins: ${esc(a.module.title)}</span>`).join('') : '';
        const date = opts.date === false ? '' : `<span class="date">${fmt(c.d)}</span>`;
        return `<div class="session">${modLabel}${date}<span class="what">${what}</span>${notes.map(n => `<span class="note">${n}</span>`).join('')}</div>`;
    }

    // ---- Page parts.
    function renderWarnings() {
        if (!warnings.length) return;
        console.warn('course.js:', warnings);
        const box = document.createElement('div');
        box.className = 'warning no-print';
        box.setAttribute('role', 'alert');
        box.innerHTML = `<b>Check course.js.</b> Something in it does not line up:<ul>${warnings.map(w => `<li>${esc(w)}</li>`).join('')}</ul>`;
        const main = document.querySelector('main');
        if (main) main.prepend(box);
    }

    function nextClass() {
        return classes.find(c => !c.brk && c.d >= TODAY) || null;
    }

    function renderNextUp(el) {
        if (!classes.length) return;
        const n = nextClass();
        let html;
        if (TODAY < first) {
            html = `<p class="eyebrow">Before the term</p><p>The first class is <b>${fmtLong(first)}</b>, ${esc(C.meetingTime)}, ${esc(C.room)}: ${esc((specials.get(key(first)) || {}).title || 'the first class')}.</p>`;
        } else if (n) {
            const isToday = key(n.d) === key(TODAY);
            html = `<p class="eyebrow">${isToday ? 'Today' : 'Next class'}</p><p><b>${fmtLong(n.d)}</b>, ${esc(C.meetingTime)}</p>${classHTML(n, { modules: false, date: false })}`;
        } else if (demo && demo.e && TODAY <= demo.e) {
            html = `<p class="eyebrow">Next</p><p><b>${esc(demo.title)}</b>, ${fmtRange(demo.s, demo.e)}. ${esc(demo.note || '')}</p>`;
        } else {
            html = `<p class="eyebrow">The term is over</p><p>Thank you, everyone.</p>`;
        }
        el.innerHTML = html;
        el.hidden = false;
    }

    function renderSchedule(el) {
        // Group the classes by week (Monday to Sunday).
        const weeks = [];
        for (const c of classes) {
            const m = key(monday(c.d));
            let w = weeks[weeks.length - 1];
            if (!w || w.m !== m) { w = { m, mon: monday(c.d), classes: [] }; weeks.push(w); }
            w.classes.push(c);
        }
        const days = C.meetingDays.slice().sort();
        let n = 0, rows = '';
        const todayMon = key(monday(TODAY));
        for (const w of weeks) {
            const allBreak = w.classes.every(c => c.brk);
            const state = w.m === todayMon ? ' current' : (addDays(w.mon, 7) <= TODAY ? ' past' : '');
            if (allBreak) {
                const b = w.classes[0].brk;
                rows += `<tr class="break${state}"><td colspan="${days.length + 1}">${esc(b.title)}, ${fmtRange(b.s, b.e)}. ${esc(b.note || 'No class.')}</td></tr>`;
                continue;
            }
            n++;
            const starts = w.classes.some(c => c.launches.some(a => modFirst.get(a.module) === a));
            const cells = days.map(dow => {
                const c = w.classes.find(x => x.d.getDay() === dow);
                return `<td class="day">${c ? classHTML(c) : ''}</td>`;
            }).join('');
            rows += `<tr class="${(starts ? 'module-start' : '') + state}"><td class="week"><b>Week ${n}</b><span>${fmtShort(w.mon)}</span></td>${cells}</tr>`;
        }
        if (demo && demo.s) {
            const state = key(monday(demo.s)) === todayMon ? ' current' : '';
            rows += `<tr class="exam${state}"><td class="week"><b>Finals</b><span>${fmtShort(monday(demo.s))}</span></td><td colspan="${days.length}"><div class="session"><span class="date">${fmtRange(demo.s, demo.e)}</span><span class="what">${esc(demo.title)}</span><span class="note">${esc(demo.note || '')}</span></div></td></tr>`;
        }
        el.innerHTML = `<div class="table-wrap"><table class="schedule"><thead><tr><th class="week">Week</th>${days.map(d => `<th>${DAY_LONG[d]}</th>`).join('')}</tr></thead><tbody>${rows}</tbody></table></div>`;
    }

    function renderKeyDates(el) {
        el.innerHTML = (C.keyDates || []).map((k, i) => {
            const d = parse(k.date, `keyDates[${i}]`); if (!d) return '';
            const e = k.end ? parse(k.end, `keyDates[${i}].end`) : null;
            const when = e ? `${fmt(d)} to ${fmt(e)}` : fmt(d);
            return `<li><span class="d">${when}</span><span>${esc(k.title)}</span></li>`;
        }).join('');
    }

    function moduleSpan(mod) {
        const as = assignments.filter(a => a.module === mod && a.L && a.D);
        if (!as.length) return null;
        return { s: as.reduce((m, a) => a.L < m ? a.L : m, as[0].L), e: as.reduce((m, a) => a.D > m ? a.D : m, as[0].D) };
    }

    function assignmentHTML(a, headingLevel = 3) {
        const h = `h${headingLevel}`;
        return `<article class="card assignment" id="${esc(a.id)}">
            <${h}>${esc(a.id)}: ${esc(a.title)} <span class="tag draft">Draft</span>${a.light ? ' <span class="tag">Light</span>' : ''}</${h}>
            <p class="when">Launch ${a.L ? fmt(a.L) : '?'}, report ${a.D ? fmt(a.D) : '?'}${a.scheduleNote ? `. ${esc(a.scheduleNote)}` : ''}</p>
            <dl class="template">
                <dt>The question</dt><dd>${esc(a.question || 'To be written.')}</dd>
                <dt>Starting point</dt><dd>${esc(a.start || 'To be written.')}</dd>
                <dt>Minimum</dt><dd>${esc(a.minimum || 'To be written.')}</dd>
                <dt>Stretch goal</dt><dd>${esc(a.stretch || 'To be written.')}</dd>
                <dt>Show on Tuesday</dt><dd>${esc(a.show || 'To be written.')}</dd>
            </dl>
        </article>`;
    }

    function renderModules(el) {
        const nav = `<ul class="module-nav" aria-label="Modules">${C.modules.map(m => `<li><a href="#module-${m.number}">${m.number}. ${esc(m.title)}</a></li>`).join('')}</ul>`;
        el.innerHTML = nav + C.modules.map(mod => {
            const span = moduleSpan(mod);
            const as = assignments.filter(a => a.module === mod);
            return `<section class="module" id="module-${mod.number}">
                <p class="eyebrow">Module ${mod.number} &middot; ${esc(mod.layer)}</p>
                <div class="module-head"><h2>${esc(mod.title)}</h2>${span ? `<span class="dates">${fmtShort(span.s)} to ${fmtShort(span.e)}</span>` : ''}</div>
                <p class="prose">${esc(mod.summary || '')}</p>
                <p class="small muted">Launches: ${as.map(a => `${esc(a.id)} ${a.L ? fmtShort(a.L) : '?'}`).join(', ')}. Mentors and pairs change at the start of the module.</p>
                ${as.map(a => assignmentHTML(a)).join('')}
            </section>`;
        }).join('');
        // The page was drawn after load, so jump to #A4 and the like by hand.
        if (location.hash) { const t = document.getElementById(decodeURIComponent(location.hash.slice(1))); if (t) t.scrollIntoView(); }
    }

    function renderExample(el) {
        const a = assignments.find(x => x.id === el.dataset.assignment) || assignments[0];
        if (a) el.innerHTML = assignmentHTML(a, 3);
    }

    function renderQuestions(el) {
        el.innerHTML = (C.questions || []).map((q, i) =>
            `<li${i + 1 === C.assumedQuestion ? ' class="assumed"' : ''}>${esc(q)}${i + 1 === C.assumedQuestion ? ' <span class="tag">draft assumes this</span>' : ''}</li>`).join('');
    }
    function fill(sel, text) { document.querySelectorAll(sel).forEach(e => { e.textContent = text; }); }

    function renderRotation(el) {
        const rows = assignments.filter(a => a.L).sort((a, b) => a.L - b.L).map(a => {
            const wed = addDays(a.L, -1);
            const plan = wed.getDay() === 3 && !inBreak(wed) ? fmt(wed) : 'To be arranged';
            return `<tr><td>${plan}</td><td>${fmt(a.L)}: <a href="modules.html#${esc(a.id)}">${esc(a.id)}</a> ${esc(a.title)}</td><td class="muted">To be assigned</td></tr>`;
        }).join('');
        el.innerHTML = `<div class="table-wrap"><table><thead><tr><th>Wednesday planning</th><th>Thursday launch</th><th>Launch lead</th></tr></thead><tbody>${rows}</tbody></table></div>`;
    }

    function renderMentoring(el) {
        el.innerHTML = `<div class="table-wrap"><table><thead><tr><th>Module</th><th>Mentoring period</th><th>Mentor</th></tr></thead><tbody>${C.modules.map(m => {
            const span = moduleSpan(m);
            return `<tr><td>${m.number}. ${esc(m.title)}</td><td>${span ? `${fmtShort(span.s)} to ${fmtShort(span.e)}` : '?'}</td><td class="muted">New IDNE 702 TA, assigned in class</td></tr>`;
        }).join('')}</tbody></table></div>`;
    }

    function renderWeights(el) {
        el.innerHTML = (C.grading || []).map(g => `<div class="weight"><div class="label"><b>${esc(g.component)}</b><span>${esc(g.detail || '')}</span></div><div class="pct">${+g.weight}%</div><div class="bar" aria-hidden="true"><i style="width:${Math.max(0, Math.min(100, +g.weight))}%"></i></div></div>`).join('');
    }

    function run() {
        const on = (id, f) => { const el = document.getElementById(id); if (el) f(el); };
        on('next-up', renderNextUp);
        on('schedule', renderSchedule);
        on('key-dates', renderKeyDates);
        on('modules', renderModules);
        on('questions', renderQuestions);
        on('rotation', renderRotation);
        on('mentoring', renderMentoring);
        on('weights', renderWeights);
        document.querySelectorAll('[data-assignment]').forEach(renderExample);
        fill('[data-course="meeting"]', `${DAY_LONG[C.meetingDays[0]]} and ${DAY_LONG[C.meetingDays[1]]}, ${C.meetingTime}, ${C.room}`);
        fill('[data-course="first"]', first ? fmtLong(first) : '');
        fill('[data-course="thread"]', C.thread || '');
        fill('[data-course="assumed"]', String(C.assumedQuestion || ''));
        fill('[data-course="count"]', String(assignments.length));
        renderWarnings();
    }

    // Exposed for checking from the console or a test: the derived term.
    window.COURSE_SCHEDULE = { classes: classes.map(c => ({ date: c.k, break: !!c.brk, launches: c.launches.map(a => a.id), reports: c.reports.map(a => a.id), title: c.special && c.special.title || null })), warnings };

    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', run);
    else run();
})();
