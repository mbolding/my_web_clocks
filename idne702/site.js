/*
 * IDNE 702 Computational Neuroscience: renders every page part that comes
 * from course.js (the schedule, modules, contents, reading list, grading
 * weights, the overarching question, the term and draft note), and checks
 * course.js for slips. An assignment whose `due` is 'demo' is reported at
 * demo day, outside the regular classes.
 *
 * Nothing here needs editing when dates or assignments change: edit course.js.
 * Add ?today=2027-02-10 to any page's address to see it as of that date; the
 * links between pages keep it.
 */
(function () {
    'use strict';
    const C = window.COURSE;
    if (!C) return;
    // The folder site.js sits in, so links work from the background/ pages too.
    const ROOT = document.currentScript && document.currentScript.src ? document.currentScript.src.replace(/[^/]*$/, '') : '';

    const DAY = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const DAY_LONG = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const MON_LONG = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    const warnings = [];
    const warn = w => warnings.push(w);

    // ---- Dates, held as local midnight so arithmetic never crosses a time zone.
    function parseQuiet(s) {
        const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s || '');
        if (!m) return null;
        const d = new Date(+m[1], +m[2] - 1, +m[3]);
        return d.getMonth() === +m[2] - 1 && d.getDate() === +m[3] ? d : null;
    }
    function parse(s, where) {
        const d = parseQuiet(s);
        if (!d) warn(s === undefined || s === '' ? `${where} has no date.` : `${where}: "${s}" is not a real date written YYYY-MM-DD.`);
        return d;
    }
    const key = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
    const addDays = (d, n) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);
    const monday = d => addDays(d, -((d.getDay() + 6) % 7));
    const fmt = d => d ? `${DAY[d.getDay()]} ${MON[d.getMonth()]}\u00a0${d.getDate()}` : 'date to be set';
    const fmtShort = d => d ? `${MON[d.getMonth()]}\u00a0${d.getDate()}` : '?';
    const fmtLong = d => `${DAY_LONG[d.getDay()]}, ${MON_LONG[d.getMonth()]} ${d.getDate()}`;
    // When an assignment is reported: a class date, or demo day.
    const dueText = a => a.atDemo ? `at demo day${demo && demo.s ? ` (${fmtRange(demo.s, demo.e)})` : ''}` : fmt(a.D);
    const showDayOf = a => a.atDemo ? 'demo day' : a.D ? DAY_LONG[a.D.getDay()] : 'report day';
    function fmtRange(a, b) {
        if (!a) return '?';
        if (!b || key(a) === key(b)) return fmtShort(a);
        return a.getMonth() === b.getMonth() ? `${fmtShort(a)} to ${b.getDate()}` : `${fmtShort(a)} to ${fmtShort(b)}`;
    }
    const joinAnd = list => list.length < 2 ? list.join('') : `${list.slice(0, -1).join(', ')} and ${list[list.length - 1]}`;
    // Apostrophes and single quotes in course.js become typographic ones: an opening quote after a space or bracket, an apostrophe or closing quote anywhere else.
const esc = s => String(s).replace(/(^|[\s(\[“])'/g, '$1‘').replace(/'/g, '’').replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

    // The same, plus links written [text](page.html#place), relative to the site's folder.
    const rich = s => esc(s).replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (m, t, u) => `<a href="${/^https?:/.test(u) ? '' : ROOT}${u}">${t}</a>`);

    // ?today= previews another date. A typo there is the reader's, not course.js's.
    let PREVIEW = null;
    function today() {
        const q = new URLSearchParams(location.search).get('today');
        if (q) {
            const d = parseQuiet(q);
            if (d) { PREVIEW = q; return d; }
            console.warn(`Ignoring ?today=${q}: write it as YYYY-MM-DD.`);
        }
        const n = new Date();
        return new Date(n.getFullYear(), n.getMonth(), n.getDate());
    }
    const TODAY = today();

    // ---- Build the term from course.js.
    let meetingDays = Array.isArray(C.meetingDays) ? [...new Set(C.meetingDays)].filter(d => Number.isInteger(d) && d >= 0 && d <= 6) : [];
    if (!meetingDays.length) { warn('meetingDays should list the class days, 0 = Sunday to 6 = Saturday. Using Wednesday.'); meetingDays = [3]; }
    meetingDays.sort((a, b) => (a + 6) % 7 - (b + 6) % 7);   // Monday first, like the weeks
    const isMeetingDay = d => meetingDays.includes(d.getDay());

    const first = parse(C.firstClass, 'firstClass');
    const last = parse(C.lastClass, 'lastClass');
    if (first && !isMeetingDay(first)) warn(`firstClass (${fmt(first)}) is not a class day.`);
    if (last && !isMeetingDay(last)) warn(`lastClass (${fmt(last)}) is not a class day.`);
    if (first && last && last < first) warn('lastClass comes before firstClass.');

    const breaks = (C.breaks || []).map((b, i) => {
        if (!b.title) warn(`breaks[${i}] has no title.`);
        const out = { ...b, title: b.title || 'Break', s: parse(b.start, `breaks[${i}].start`), e: parse(b.end, `breaks[${i}].end`) };
        if (out.s && out.e && out.e < out.s) warn(`${out.title} ends before it starts.`);
        return out;
    }).filter(b => b.s && b.e);
    const inBreak = d => breaks.find(b => d >= b.s && d <= b.e);

    const demo = C.demoDay ? { ...C.demoDay, s: parse(C.demoDay.start, 'demoDay.start'), e: parse(C.demoDay.end, 'demoDay.end') } : null;
    if (demo && demo.s && demo.e && demo.e < demo.s) warn('demoDay ends before it starts.');

    const modules = C.modules || [];
    const assignments = [];
    const ids = new Set();
    modules.forEach((mod, mi) => {
        if (!mod.assignments || !mod.assignments.length) warn(`Module ${mod.number || mi + 1} has no assignments yet.`);
        (mod.assignments || []).forEach((a, ai) => {
            const id = a.id || `Module ${mod.number || mi + 1}, assignment ${ai + 1}`;
            if (!a.id) warn(`${id} has no id.`);
            if (ids.has(id)) warn(`Assignment ${id} appears twice.`);
            ids.add(id);
            // due: 'demo' means reported at demo day; it sorts and spans as demo day's first date.
            const atDemo = a.due === 'demo';
            if (atDemo && !(demo && demo.s)) warn(`${id} is due at demo day, but course.js has no demoDay with a start date.`);
            const D = atDemo ? (demo && demo.s) || null : parse(a.due, `${id} due`);
            assignments.push({ ...a, id, module: mod, atDemo, L: parse(a.launch, `${id} launch`), D });
        });
    });
    const modFirst = new Map();
    for (const a of assignments) if (a.L && (!modFirst.has(a.module) || a.L < modFirst.get(a.module).L)) modFirst.set(a.module, a);

    const specials = new Map();
    (C.sessions || []).forEach((s, i) => {
        const d = parse(s.date, `sessions[${i}]`);
        if (!d) return;
        if (specials.has(key(d))) warn(`Two entries in sessions are on ${fmt(d)}; only the last one is used. Put both notes in one entry.`);
        specials.set(key(d), { ...s, d });
    });

    // Every class from the first to the last, with what happens in it.
    const classes = [];
    const classByKey = new Map();
    if (first && last) {
        for (let d = first; d <= last; d = addDays(d, 1)) {
            if (!isMeetingDay(d)) continue;
            const k = key(d), brk = inBreak(d);
            const c = { d, k, brk, launches: [], reports: [], special: specials.get(k) || null };
            classes.push(c);
            if (!brk) classByKey.set(k, c);
        }
    }
    const demoReports = [];
    for (const a of assignments) {
        if (a.atDemo) demoReports.push(a);
        for (const [d, field, list] of [[a.L, 'launch', 'launches'], [a.atDemo ? null : a.D, 'due', 'reports']]) {
            if (!d) continue;
            const c = classByKey.get(key(d));
            if (c) {
                c[list].push(a);
                if (list === 'reports' && c.special && (c.special.noReport || c.special.noClass))
                    warn(`${a.id} is due ${fmt(d)}, but that class (${c.special.title || 'a special session'}) has no report-outs.`);
                if (list === 'launches' && c.special && c.special.noClass)
                    warn(`${a.id} launches ${fmt(d)}, but the class does not meet that day (${c.special.title || 'no class meeting'}).`);
            }
            else if (inBreak(d)) warn(`${a.id} ${field} date ${fmt(d)} falls in ${inBreak(d).title.toLowerCase()}.`);
            else warn(`${a.id} ${field} date ${fmt(d)} is not a class day.`);
        }
        if (a.L && a.D && a.D <= a.L) warn(`${a.id} is due (${dueText(a)}) on or before its launch (${fmt(a.L)}).`);
        const rs = a.readings || [];
        const nReq = rs.filter(r => r.required).length, nGrad = rs.filter(r => r.grad).length;
        if (rs.length && nReq !== 1) warn(`${a.id} has ${nReq} readings marked required: true; mark exactly one.`);
        if (nGrad > 1) warn(`${a.id} has ${nGrad} readings marked grad: true; mark at most one.`);
        if (C.gradForAll && rs.length && !nGrad) warn(`${a.id} has no reading marked grad: true, but gradForAll says everyone reads one.`);
        if (rs.some(r => r.required && r.grad)) warn(`${a.id} has a reading marked both required and grad; choose one.`);
    }
    for (const s of specials.values()) {
        if (!classByKey.has(key(s.d))) warn(`The session on ${fmt(s.d)} (${s.title || s.note || 'no title'}) is not on a class day.`);
    }
    // The weekly critique is of the second required paper (grad: true) of the
    // assignment reported that day, from course.js's critiquesFrom on.
    const critiquesFrom = C.critiquesFrom ? parse(C.critiquesFrom, 'critiquesFrom') : null;
    if (critiquesFrom && !classByKey.has(key(critiquesFrom))) warn(`critiquesFrom (${fmt(critiquesFrom)}) is not a class day.`);
    const critiquePaper = a => (a.readings || []).find(r => r.grad);
    // "Schneidman E, Freedman B, Segev I" (1998) as "Schneidman and colleagues (1998)".
    function shortCite(r) {
        const names = String(r.authors).split(', ').map(n => n.replace(/ [A-Z-]+$/, ''));
        const who = names.length === 1 ? names[0] : names.length === 2 && !/^et al/.test(names[1]) ? names.join(' and ') : `${names[0]} and colleagues`;
        return `${who} (${r.year})`;
    }

    if (C.grading) {
        const sum = C.grading.reduce((t, g) => t + (+g.weight || 0), 0);
        if (sum !== 100) warn(`The grading weights add up to ${sum}%, not 100%.`);
    }

    // A module's span: first launch to last report. The first module starts at
    // the first class (the kickoff) and the last runs to demo day (or the last
    // class).
    function moduleSpan(mod) {
        const as = assignments.filter(a => a.module === mod && a.L && a.D);
        if (!as.length) return null;
        let s = as.reduce((m, a) => a.L < m ? a.L : m, as[0].L);
        let e = as.reduce((m, a) => a.D > m ? a.D : m, as[0].D);
        const i = modules.indexOf(mod);
        if (i === 0 && first && first < s) s = first;
        if (i === modules.length - 1) {
            const end = demo && demo.e ? demo.e : last;
            if (end && end > e) e = end;
        }
        return { s, e };
    }

    // ---- How one class is written.
    const link = a => `<a href="${ROOT}modules.html#${encodeURIComponent(a.id)}">${esc(a.id)}</a>`;
    // Every assignment has a background page at background/a1.html and so on.
    const bgHref = a => `${ROOT}background/${encodeURIComponent(a.id.toLowerCase())}.html`;
    // Modules are the book's parts (Part I, II, ...) and assignments its chapters, numbered in order.
    const roman = n => { let r = '', x = +n || 0; for (const [v, s] of [[10, 'X'], [9, 'IX'], [5, 'V'], [4, 'IV'], [1, 'I']]) while (x >= v) { r += s; x -= v; } return r; };
    const chapterNo = a => assignments.indexOf(a) + 1;
    function classHTML(c, opts = {}) {
        const date = opts.date === false ? '' : `<span class="date">${fmt(c.d)}</span>`;
        if (c.brk) return `<div class="session none">${date}<span class="what">No class, ${esc(c.brk.title.toLowerCase())}</span></div>`;
        const s = c.special || {};
        const cls = s.noClass ? 'session none' : 'session';
        const parts = [];
        const reports = s.noReport || s.noClass ? [] : c.reports;
        if (reports.length) parts.push(`Report ${reports.map(link).join(' and ')}`);
        if (c.launches.length) parts.push(`${parts.length ? 'then launch' : 'Launch'} ${c.launches.map(link).join(' and ')}`);
        const derived = parts.join(', ');
        const what = s.title ? esc(s.title) : (derived || 'Class');
        const notes = [];
        if (s.title && derived) notes.push(derived);
        if (critiquesFrom && c.d >= critiquesFrom) for (const a of reports) {
            const r = critiquePaper(a);
            if (r) notes.push(`Critique: <a href="${bgHref(a)}#readings">${esc(shortCite(r))}</a>, the second required paper for ${esc(a.id)}`);
        }
        for (const a of c.launches) {
            notes.push(`<b>${esc(a.id)}</b>: ${esc(a.title || 'Title to come')}. Due ${dueText(a)}.${a.light ? ' <span class="tag">light</span>' : ''}`);
            if (a.scheduleNote) notes.push(rich(a.scheduleNote));
        }
        if (s.note) notes.push(rich(s.note));
        const modLabel = opts.modules !== false ? c.launches.filter(a => modFirst.get(a.module) === a)
            .map(a => `<span class="module-label">Module ${esc(a.module.number)} begins: ${esc(a.module.title)}</span>`).join('') : '';
        return `<div class="${cls}">${modLabel}${date}<span class="what">${what}</span>${notes.map(n => `<span class="note">${n}</span>`).join('')}</div>`;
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

    function renderSchedule(el) {
        const weeks = [];
        for (const c of classes) {
            const m = key(monday(c.d));
            let w = weeks[weeks.length - 1];
            if (!w || w.m !== m) { w = { m, mon: monday(c.d), classes: [] }; weeks.push(w); }
            w.classes.push(c);
        }
        const todayMon = key(monday(TODAY));
        const stateOf = (mon, end) => key(mon) === todayMon ? ' current' : (end < TODAY ? ' past' : '');
        let n = 0, rows = '';
        for (const w of weeks) {
            const state = stateOf(w.mon, addDays(w.mon, 6));
            if (w.classes.every(c => c.brk)) {
                const b = w.classes[0].brk;
                rows += `<tr class="break${state}"><td class="week"><b>Break</b><span>${fmtShort(w.mon)}</span></td><td colspan="${meetingDays.length}">${esc(b.title)}, ${fmtRange(b.s, b.e)}. ${esc(b.note || 'No class.')}</td></tr>`;
                continue;
            }
            n++;
            const starts = w.classes.some(c => c.launches.some(a => modFirst.get(a.module) === a));
            const cells = meetingDays.map(dow => {
                const c = w.classes.find(x => x.d.getDay() === dow);
                return `<td class="day">${c ? classHTML(c) : ''}</td>`;
            }).join('');
            rows += `<tr class="${((starts ? 'module-start' : '') + state).trim()}"><td class="week"><b>Week ${n}</b><span>${fmtShort(w.mon)}</span></td>${cells}</tr>`;
        }
        if (demo && demo.s) {
            const state = stateOf(monday(demo.s), demo.e || demo.s);
            const notes = [];
            if (demoReports.length) notes.push(`Report ${demoReports.map(link).join(' and ')}`);
            if (demo.note) notes.push(esc(demo.note));
            rows += `<tr class="exam${state}"><td class="week"><b>Finals</b><span>${fmtShort(monday(demo.s))}</span></td><td colspan="${meetingDays.length}"><div class="session"><span class="date">${fmtRange(demo.s, demo.e)}</span><span class="what">${esc(demo.title || 'Demo day')}</span>${notes.map(n => `<span class="note">${n}</span>`).join('')}</div></td></tr>`;
        }
        el.innerHTML = `<div class="table-wrap"><table class="schedule"><thead><tr><th class="week">Week</th>${meetingDays.map(d => `<th>${DAY_LONG[d]}</th>`).join('')}</tr></thead><tbody>${rows}</tbody></table></div>`;
    }

    function renderKeyDates(el) {
        el.innerHTML = (C.keyDates || []).map((k, i) => {
            const d = parse(k.date, `keyDates[${i}]`); if (!d) return '';
            const e = k.end ? parse(k.end, `keyDates[${i}].end`) : null;
            return `<li><span class="d">${e ? `${fmt(d)} to ${fmt(e)}` : fmt(d)}</span><span>${esc(k.title || '')}</span></li>`;
        }).join('');
    }

    // The starter code, the browser task and any open data for an assignment,
    // as one line of links. `starter.files` are paths under the site root.
    function materialsHTML(a) {
        const bits = [];
        const st = a.starter || {};
        const files = st.files || [];
        if (files.length) {
            const py = files.filter(f => /\.py$/.test(f)), m = files.filter(f => /\.m$/.test(f)), other = files.filter(f => !/\.(py|m)$/.test(f));
            const ln = f => `<a href="${ROOT}${esc(f)}" download><code>${esc(f.split('/').pop())}</code></a>`;
            const groups = [];
            if (py.length) groups.push(`Python ${py.map(ln).join(', ')}`);
            if (m.length) groups.push(`MATLAB ${st.zip ? `${ln(st.zip)} (all ${m.length} MATLAB files${other.length ? ' and the sample data' : ''} in a folder named <code>${esc(a.id.toLowerCase())}</code>), or one at a time: ` : ''}${m.map(ln).join(', ')}`);
            if (other.length) groups.push(`sample data ${other.map(ln).join(', ')}`);
            bits.push(`<span class="mat">Starter code: ${groups.join('; ')}.${st.note ? ` ${fileNames(esc(st.note))}` : ''}</span>`);
        }
        if (a.task) bits.push(`<span class="mat">Task: <a href="${ROOT}${esc(a.task.href)}">${esc(a.task.label)}</a>${a.task.note ? `. ${esc(a.task.note)}` : ''}</span>`);
        if (a.data) bits.push(`<span class="mat">Data: <a href="${esc(a.data.href)}">${esc(a.data.label)}</a>${a.data.note ? `. ${fileNames(esc(a.data.note))}` : ''}</span>`);
        // File names in a note are set in monospace, like the linked ones.
        function fileNames(t) { return t.replace(/\b[\w-]+\.(?:m|py|csv|wav|mat|md)\b/g, '<code>$&</code>'); }
        return bits.length ? `<dt>Materials</dt><dd class="materials">${bits.join('')}</dd>` : '';
    }
    // Optional challenges: harder, open-ended extensions for anyone who wants
    // more. They are not part of the minimum or the stretch goal, and not graded.
    // A title that already ends in . ? or ! gets no extra period.
    const stop = t => /[.?!]$/.test(String(t).trim()) ? '' : '.';
    function challengeItems(a) {
        return (a.challenges || []).map(c => `<li><b>${esc(c.title)}${stop(c.title)}</b> ${esc(c.text)}</li>`).join('');
    }
    function challengesHTML(a) {
        const n = (a.challenges || []).length;
        return n ? `<details class="challenges"><summary>Optional challenges (${n})</summary><p class="muted">For anyone who wants more. Not required and not graded.</p><ol>${challengeItems(a)}</ol></details>` : '';
    }

    function assignmentHTML(a, headingLevel = 3) {
        const h = `h${headingLevel}`;
        const showDay = showDayOf(a);
        return `<article class="card assignment" id="${esc(a.id)}">
            <${h}>${esc(a.id)}: ${esc(a.title || 'Title to come')} <span class="tag draft">Draft</span>${a.light ? ' <span class="tag">Light</span>' : ''}</${h}>
            <p class="when">Launch ${fmt(a.L)}, report ${dueText(a)}${a.scheduleNote ? `. ${rich(a.scheduleNote)}` : ''}</p>
            <dl class="template">
                <dt>The question</dt><dd>${esc(a.question || 'To be written.')}</dd>
                <dt>Starting point</dt><dd>${esc(a.start || 'To be written.')}</dd>
                <dt>Minimum</dt><dd>${esc(a.minimum || 'To be written.')}</dd>
                <dt>Stretch goal</dt><dd>${esc(a.stretch || 'To be written.')}</dd>
                <dt>Show on ${showDay}</dt><dd>${esc(a.show || 'To be written.')}</dd>
                ${materialsHTML(a)}
            </dl>
            ${challengesHTML(a)}
            ${a.primer ? `<p class="small">${rich(a.primer.note)}</p>` : ''}
            <p class="more"><a href="${bgHref(a)}">Background, the model and ${C.gradForAll ? 'the two required readings' : 'the required reading'} for ${esc(a.id)}</a></p>
        </article>`;
    }

    // ---- Background pages: background/a1.html and so on. The heading, dates,
    // brief, readings and the links to the next and previous assignments all
    // come from course.js; only the explanation itself is written in the page.
    function findAssignment(el, attr) {
        const id = el.getAttribute(attr);
        const a = assignments.find(x => x.id === id);
        if (!a) warn(`A page asks for assignment "${id}", which is not in course.js.`);
        return a;
    }
    // The contents page: one part per module, one chapter per assignment.
    // "The parts: Biophysics of axon and synapse", but just "The whole system" where the title only repeats the layer.
    function partName(m) {
        if (!m.layer) return m.title;
        const stem = String(m.title).toLowerCase().replace(/s$/, '');
        return m.layer.toLowerCase().includes(stem) ? m.layer : `${m.layer}: ${m.title}`;
    }
    function renderContents(el) {
        el.innerHTML = modules.map(m => {
            const as = assignments.filter(a => a.module === m);
            return `<li class="toc-part"><h3 class="toc-part-title"><a href="${ROOT}modules.html#module-${esc(m.number)}"><span class="toc-label">Part ${roman(m.number)}</span> <span class="toc-part-name">${esc(partName(m))}</span></a></h3>
                <ol class="toc-chapters">${as.map(a => `${a.primer ? `<li class="toc-primer"><a href="${ROOT}${esc(a.primer.href)}"><span class="toc-num"></span><span class="toc-title">${esc(a.primer.title)}</span><span class="toc-leader" aria-hidden="true"></span><span class="toc-date"></span></a></li>` : ''}<li><a href="${bgHref(a)}"><span class="toc-num">${chapterNo(a)}</span><span class="toc-title">${esc(a.title || a.id)}&nbsp;<span class="toc-id">${esc(a.id)}</span></span><span class="toc-leader" aria-hidden="true"></span><span class="toc-date">${a.L ? fmtShort(a.L) : ''}</span></a></li>`).join('')}</ol></li>`;
        }).join('');
    }
    function renderBackgroundHead(el) {
        const a = findAssignment(el, 'data-background');
        if (!a) return;
        const m = a.module;
        el.innerHTML = `<p class="eyebrow"><a href="${ROOT}modules.html#module-${esc(m.number)}">Part ${roman(m.number)} &middot; ${esc(m.layer && partName(m) === m.layer ? m.layer : m.title)}</a></p>
            <p class="chapter-no"><span>Chapter</span> ${chapterNo(a)}</p>
            <h1>${esc(a.id)}: ${esc(a.title || 'Title to come')}</h1>
            <p class="when">Launch ${fmt(a.L)}, report ${dueText(a)}${a.light ? '. A light assignment' : ''}. <a href="${ROOT}github.html#weekly">How to hand in</a> <span class="tag draft">Draft</span> <a class="chapter-symbols" href="${ROOT}glossary.html#notation-${esc(a.id.toLowerCase())}">Symbols used in this chapter</a></p>`;
        document.title = `${a.id}: ${a.title} · IDNE 702 Computational Neuroscience (draft)`;
    }
    function renderBrief(el) {
        const a = findAssignment(el, 'data-brief');
        if (!a) return;
        const showDay = showDayOf(a);
        el.innerHTML = `<dl class="template">
                <dt>The question</dt><dd>${esc(a.question || 'To be written.')}</dd>
                <dt>Starting point</dt><dd>${esc(a.start || 'To be written.')}</dd>
                <dt>Minimum</dt><dd>${esc(a.minimum || 'To be written.')}</dd>
                <dt>Stretch goal</dt><dd>${esc(a.stretch || 'To be written.')}</dd>
                <dt>Show on ${showDay}</dt><dd>${esc(a.show || 'To be written.')}</dd>
                ${materialsHTML(a)}
                <dt>To read</dt><dd>${a.primer ? `${rich(a.primer.note)} ` : ''}<a href="#readings">The two required readings</a>, at the end of this page.</dd>
            </dl>`;
    }
    // "Read this first" on a background page: the sections to read before
    // building and the ones to keep open while building, from the assignment's
    // `path` in course.js, with reading times counted from the page itself.
    // Every other section gets an "Optional" tag. In `path`, `at` is a heading's
    // id; with `intro: true` only the text before the next heading counts.
    const ALWAYS = ['what-to-watch-for', 'questions-for-the-report-out'];
    const PATH_EXEMPT = ['the-assignment', 'read-first', 'going-deeper', 'optional-challenges', 'readings', ...ALWAYS];
    function renderPath(el) {
        const a = findAssignment(el, 'data-path');
        if (!a) return;
        const box = el.closest('section') || el;
        if (!a.path || !(a.path.read || []).length) { box.hidden = true; warn(`${a.id} has no path in course.js, so its page has no "Read this first".`); return; }
        const heads = [...document.querySelectorAll('main h2[id], main h3[id]')].filter(h => !h.closest('details'));
        const covered = new Set();
        const endOf = (i, intro) => { for (let j = i + 1; j < heads.length; j++) if (intro || heads[i].tagName === 'H3' || heads[j].tagName === 'H2') return j; return heads.length; };
        function minutes(i, j) {
            const r = document.createRange();
            r.setStartAfter(heads[i]);
            if (j < heads.length) r.setEndBefore(heads[j]); else r.setEndAfter(heads[i].closest('section') || heads[i]);
            const f = r.cloneContents();
            f.querySelectorAll('.toolbar, .controls, .readout, .sr-only, script, style').forEach(x => x.remove());
            f.querySelectorAll('math').forEach(m => m.replaceWith(m.getAttribute('display') === 'block' ? ' x x x x x x x x ' : ' x '));
            return (f.textContent.match(/\S+/g) || []).length / 150;
        }
        let total = 0;
        const items = (list, sum) => (list || []).map(p => {
            const i = heads.findIndex(h => h.id === p.at);
            if (i < 0) { warn(`${a.id}'s path names "${p.at}", which is not a heading on its page.`); return ''; }
            const j = endOf(i, p.intro), m = minutes(i, j);
            for (let k = i; k < j; k++) covered.add(k);
            const mins = Math.max(1, Math.round(m));
            if (sum) total += mins;
            const name = heads[i].textContent.trim();
            return `<li><a href="#${esc(p.at)}">${esc(name)}</a>${p.intro ? ' (the first part)' : ''}${p.why ? `. ${rich(p.why[0].toUpperCase() + p.why.slice(1))}` : ''} <span class="mins">${mins}&nbsp;min</span></li>`;
        }).join('');
        const read = items(a.path.read, true), build = items((a.path.build || []).concat({ at: ALWAYS[0], why: 'the traps. Look through it once before you start.' }), false);
        const link = id => { const h = document.getElementById(id); return h ? `<a href="#${id}">${esc(h.textContent.trim())}</a>` : ''; };
        el.innerHTML = `${a.primer ? `<p>${rich(a.primer.note)}</p>` : ''}<p>Before you open the starter, read these in order, about ${total} minutes in all:</p>
            <ol>${read}</ol>
            ${build ? `<p>Keep these open while you build:</p><ul>${build}</ul>` : ''}
            <p>Before you report, go through the ${link(ALWAYS[1]).replace('>Questions', '>questions')}. Everything marked <span class="tag optional">Optional</span> can wait, or be skipped.</p>`;
        // Tag what the path leaves out: a whole section, or the parts of one that is partly on it.
        heads.forEach((h, i) => {
            if (covered.has(i) || PATH_EXEMPT.includes(h.id)) return;
            const tag = () => h.insertAdjacentHTML('beforeend', ' <span class="tag optional">Optional</span>');
            if (h.tagName === 'H2') { if (![...Array(endOf(i) - i).keys()].some(k => covered.has(i + k))) tag(); return; }
            let p = i; while (p >= 0 && heads[p].tagName !== 'H2') p--;
            if (p >= 0 && !PATH_EXEMPT.includes(heads[p].id) && [...Array(endOf(p) - p).keys()].some(k => covered.has(p + k))) tag();
        });
    }
    function renderChallenges(el) {
        const a = findAssignment(el, 'data-challenges');
        if (!a) return;
        el.innerHTML = (a.challenges || []).length ? challengeItems(a) : '<li class="muted">Challenges to come.</li>';
    }
    // Every assignment's starter code in one list, for the computing page.
    function renderStarterList(el) {
        el.innerHTML = assignments.map(a => {
            const mat = materialsHTML(a).replace(/^<dt>Materials<\/dt><dd class="materials">|<\/dd>$/g, '');
            return `<li><a href="${bgHref(a)}"><b>${esc(a.id)}</b>: ${esc(a.title || 'Title to come')}</a><span class="note">${mat || 'Starter code to come.'}</span></li>`;
        }).join('');
    }
    function readingHTML(r) {
        const title = r.url ? `<a href="${esc(r.url)}">${esc(r.title)}</a>` : esc(r.title);
        return `<li><span class="cite">${esc(r.authors)} (${esc(r.year)}). ${title}${stop(r.title)} <i>${esc(r.source)}</i>.</span>${r.free ? ' <span class="tag">Free to read</span>' : ''}${r.note ? `<span class="note">${esc(r.note)}</span>` : ''}</li>`;
    }
    // One assignment's readings in three groups: the required one, the one
    // marked grad (also required for everyone when course.js sets gradForAll),
    // and the optional rest.
    function readingGroups(rs, h) {
        const list = (xs) => `<ol class="readings">${xs.map(r => readingHTML(r).replace('<li>', `<li${r.free ? ' data-free' : ''}>`)).join('')}</ol>`;
        const group = (xs, title, cls) => xs.length ? `<div class="reading-group ${cls}"><${h} class="reading-group-title">${title}</${h}>${list(xs)}</div>` : '';
        return group(rs.filter(r => r.required), 'Required', 'required')
            + group(rs.filter(r => r.grad && !r.required), C.gradForAll ? 'Also required' : 'Also required for graduate students', C.gradForAll ? 'grad required' : 'grad')
            + group(rs.filter(r => !r.required && !r.grad), 'Going further (optional)', 'optional');
    }
    function renderReadings(el) {
        const a = findAssignment(el, 'data-readings');
        if (!a) return;
        const rs = a.readings || [];
        if (!rs.length) { el.innerHTML = '<li class="muted">Readings to come.</li>'; return; }
        const div = document.createElement('div');
        div.className = 'reading-groups';
        div.innerHTML = readingGroups(rs, 'h3') + (rs.some(r => (r.required || r.grad) && !r.free) ? `<p class="small muted">No “Free to read” tag? <a href="${ROOT}readings.html#library">How to get the paper</a>.</p>` : '');
        el.replaceWith(div);
    }
    // The reading list: the course-wide books, then every assignment's
    // readings by module, grouped as required, also required and optional,
    // with switches to show only the required ones (both groups) and only the
    // free ones.
    function renderReadingList(el) {
        const general = C.generalReadings || [];
        const all = general.concat(...assignments.map(a => a.readings || []));
        // Count each work once, even where two assignments share it.
        const unique = [...new Map(all.map(r => [r.url || r.title, r])).values()];
        const freeCount = unique.filter(r => r.free).length;
        const nReq = assignments.filter(a => (a.readings || []).some(r => r.required)).length;
        const nGrad = assignments.filter(a => (a.readings || []).some(r => r.grad)).length;
        const reqText = C.gradForAll ? `${nReq + nGrad} are required, two for each assignment` : `${nReq} are required, one for each assignment, and graduate students read one more for each`;
        const block = (rs) => rs.length ? `<ol class="readings">${rs.map(r => readingHTML(r).replace('<li>', `<li${r.free ? ' data-free' : ''}>`)).join('')}</ol>` : '<p class="muted small">Readings to come.</p>';
        el.innerHTML = `<p class="small muted">${unique.length} readings, ${freeCount} of them free to read. ${reqText}; the rest are optional.
                <label class="free-only"><input type="checkbox" id="required-only"> Show only the required readings</label>
                <label class="free-only"><input type="checkbox" id="free-only"> Show only the ones that are free to read</label></p>
            <section class="optional"><h2 id="general">For the whole course (optional)</h2>${block(general)}</section>
            ${modules.map(m => {
                const as = assignments.filter(a => a.module === m);
                return `<section class="reading-module"><h2 id="module-${esc(m.number)}">Module ${esc(m.number)}: ${esc(m.title)}</h2>
                    ${as.map(a => `<h3><a href="${bgHref(a)}">${esc(a.id)}: ${esc(a.title || '')}</a></h3>${(a.readings || []).length ? readingGroups(a.readings, 'h4') : block([])}`).join('')}
                </section>`;
            }).join('')}`;
        const box = el.querySelector('#free-only');
        box.addEventListener('change', () => el.classList.toggle('only-free', box.checked));
        const req = el.querySelector('#required-only');
        req.addEventListener('change', () => el.classList.toggle('only-required', req.checked));
    }

    function renderPager(el) {
        const a = findAssignment(el, 'data-pager');
        if (!a) return;
        const i = assignments.indexOf(a), prev = assignments[i - 1], next = assignments[i + 1];
        el.innerHTML = `${prev ? `<a rel="prev" href="${bgHref(prev)}"><span>Previous</span>${esc(prev.id)}: ${esc(prev.title || "")}</a>` : '<span></span>'}
            ${next ? `<a rel="next" href="${bgHref(next)}"><span>Next</span>${esc(next.id)}: ${esc(next.title || "")}</a>` : ''}`;
    }

    function renderModules(el) {
        const nav = `<ul class="module-nav" aria-label="Modules">${modules.map(m => `<li><a href="#module-${esc(m.number)}">${esc(m.number)}. ${esc(m.title)}</a></li>`).join('')}</ul>`;
        el.innerHTML = nav + modules.map(mod => {
            const span = moduleSpan(mod);
            const as = assignments.filter(a => a.module === mod);
            const launches = as.length ? `Launches: ${as.map(a => `${esc(a.id)} ${fmtShort(a.L)}`).join(', ')}.` : 'No assignments yet.';
            return `<section class="module" id="module-${esc(mod.number)}">
                <p class="eyebrow">Module ${esc(mod.number)} &middot; ${esc(mod.layer || '')}</p>
                <div class="module-head"><h2>${esc(mod.title)}</h2>${span ? `<span class="dates">${fmtShort(span.s)} to ${fmtShort(span.e)}</span>` : ''}</div>
                <p class="prose">${esc(mod.summary || '')}</p>
                <p class="small muted">${launches}</p>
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

    function renderWeights(el) {
        el.innerHTML = (C.grading || []).map(g => `<div class="weight"><div class="label"><b>${esc(g.component)}</b><span>${esc(g.detail || '')}</span></div><div class="pct">${+g.weight}%</div><div class="bar" aria-hidden="true"><i style="width:${Math.max(0, Math.min(100, +g.weight || 0))}%"></i></div></div>`).join('');
    }

    function fill(sel, text) { if (text) document.querySelectorAll(sel).forEach(e => { e.textContent = text; }); }

    // Keep a ?today= preview when moving between the course pages.
    function carryPreview() {
        if (!PREVIEW) return;
        for (const a of document.querySelectorAll('a[href]')) {
            const raw = a.getAttribute('href');
            if (/^[a-z]+:/i.test(raw) && !raw.startsWith(ROOT)) continue;
            if (raw.startsWith('#')) continue;
            const u = new URL(raw, location.href);
            // Only the course pages carry the preview, not the way back to the gallery.
            if (!ROOT || !u.href.startsWith(ROOT)) continue;
            u.searchParams.set('today', PREVIEW);
            a.setAttribute('href', u.pathname + u.search + u.hash);
        }
    }

    // Start here: the first weeks' checklist, from C.start.
    function renderStart(el) {
        const stages = (C.start || []).map((s, i) => {
            const where = `start[${i}]`;
            const by = !!s.by, dates = [].concat(s.by || s.on || []).map(d => parse(d, where)).filter(Boolean);
            if (!dates.length) warn(`${where} needs a date, as by or on.`);
            if (!by) dates.forEach(d => { if (!classByKey.has(key(d))) warn(`${where} (${fmt(d)}) is not a class day.`); });
            return { ...s, dates, last: dates[dates.length - 1], label: `${by ? 'By ' : ''}${s.time ? `${s.time} on ` : ''}${joinAnd(dates.map(fmtLong))}` };
        });
        const now = stages.find(s => s.last && s.last >= TODAY);
        const started = first && TODAY >= addDays(first, -7);
        el.innerHTML = stages.map(s => `<section class="stage${started && s === now ? ' now' : ''}">
            <p class="when">${esc(s.label)}${started && s === now ? ' <span class="tag">Now</span>' : ''}</p>
            <h3>${esc(s.title)}</h3>
            ${s.note ? `<p>${rich(s.note)}</p>` : ''}
            <ol>${(s.steps || []).map(t => `<li>${rich(t)}</li>`).join('')}</ol></section>`).join('');
    }

    function run() {
        const parts = {
            'start-list': renderStart, schedule: renderSchedule, 'key-dates': renderKeyDates, modules: renderModules,
            contents: renderContents, 'reading-list': renderReadingList, 'starter-list': renderStarterList, weights: renderWeights,
        };
        // One bad entry must never stop the rest of the page, or the warning bar, from drawing.
        const safely = (name, f) => { try { f(); } catch (e) { console.error(e); warn(`The ${name} could not be drawn (${e.message}).`); } };
        for (const [id, f] of Object.entries(parts)) {
            const el = document.getElementById(id);
            if (el) safely(id.replace('-', ' '), () => f(el));
        }
        safely('example assignment', () => document.querySelectorAll('[data-assignment]').forEach(renderExample));
        safely('assignment heading', () => document.querySelectorAll('[data-background]').forEach(renderBackgroundHead));
        safely('assignment brief', () => document.querySelectorAll('[data-brief]').forEach(renderBrief));
        safely('reading path', () => document.querySelectorAll('[data-path]').forEach(renderPath));
        safely('readings', () => document.querySelectorAll('[data-readings]').forEach(renderReadings));
        safely('challenges', () => document.querySelectorAll('[data-challenges]').forEach(renderChallenges));
        safely('next and previous links', () => document.querySelectorAll('[data-pager]').forEach(renderPager));
        safely('course details', () => {
            fill('[data-course="meeting"]', `${joinAnd(meetingDays.map(d => DAY_LONG[d]))}, ${C.meetingTime}, ${C.room}`);
            fill('[data-course="thread"]', C.thread);
            fill('[data-course="question"]', C.question);
            fill('[data-course="count"]', String(assignments.length));
            fill('[data-course="status"]', C.status);
            fill('[data-course="term"]', C.term);
            for (const [k, s] of Object.entries(C.reviewPaper || {})) {
                const d = parse(s, `reviewPaper.${k}`);
                if (!d) continue;
                if (!classByKey.has(key(d))) warn(`reviewPaper.${k} (${fmt(d)}) is not a class day.`);
                fill(`[data-course="paper-${k}"]`, fmtLong(d));
            }
        });
        safely('links', carryPreview);
        // A link to a folded box (such as #joined-late) opens it.
        const openTarget = () => { const t = location.hash && document.getElementById(decodeURIComponent(location.hash.slice(1))); if (!t) return; if (t.tagName === 'DETAILS') t.open = true; const d = t.closest('details:not([open])'); if (d) { d.open = true; t.scrollIntoView(); } };
        openTarget();
        window.addEventListener('hashchange', openTarget);
        // Closed <details> do not print: open the optional sections for printing.
        window.addEventListener('beforeprint', () => document.querySelectorAll('details.deeper, details.challenges, details.late, details.notation-chapter').forEach(d => { if (!d.open) { d.open = true; d.dataset.printOpened = '1'; } }));
        window.addEventListener('afterprint', () => document.querySelectorAll('details[data-print-opened]').forEach(d => { d.open = false; delete d.dataset.printOpened; }));
        // A minus sign after =, a comma or an opening bracket is a sign, not a subtraction, so it sits tight against what follows.
        document.querySelectorAll('math mo').forEach(o => { const p = o.previousElementSibling; if (o.textContent === '−' && p && p.localName === 'mo' && /^[=≈≤≥<>∝,([]$/.test(p.textContent)) o.setAttribute('form', 'prefix'); });
        // Never break a line between a number and its unit, after "Dr." or inside a date such as January 12.
        safely('line ties', () => {
            const units = 'ms|s|µs|Hz|kHz|mV|µm²|µm|nA|pA|dB|cm|mm|m|kg|g|min|minutes|seconds|hours|degrees|percent|am|pm';
            const months = 'January|February|March|April|May|June|July|August|September|October|November|December|Jan|Feb|Mar|Apr|Jun|Jul|Aug|Sep|Oct|Nov|Dec';
            const re = new RegExp(`(\\d) (?=(?:${units})(?![\\w²]))|\\b(Dr\\.|${months}) (?=\\d|Bolding)`, 'g');
            const skip = 'script, style, code, pre, math, textarea, title';
            const tw = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, { acceptNode: n => n.parentElement && n.parentElement.closest(skip) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT });
            for (let n; (n = tw.nextNode());) { const t = n.data.replace(re, (m, a, b) => (a || b) + '\u00a0'); if (t !== n.data) n.data = t; }
        });
        // Keep a bracket or a full stop on the same line as the formula or marker it touches.
        safely('punctuation ties', () => document.querySelectorAll('main math:not([display]), main .tbc').forEach(m => {
            const pv = m.previousSibling, nx = m.nextSibling;
            const open = pv && pv.nodeType === 3 && pv.data.match(/[(\[“]+$/), shut = nx && nx.nodeType === 3 && nx.data.match(/^[),.;:?!’”\]]+/);
            if (!open && !shut) return;
            const s = document.createElement('span'); s.style.whiteSpace = 'nowrap'; m.before(s);
            if (open) { pv.data = pv.data.slice(0, -open[0].length); s.append(open[0]); }
            s.append(m);
            if (shut) { nx.data = nx.data.slice(shut[0].length); s.append(shut[0]); }
        }));
        renderWarnings();
    }

    // Exposed for checking from the console or a test: the derived term.
    window.COURSE_SCHEDULE = { classes: classes.map(c => ({ date: c.k, break: !!c.brk, launches: c.launches.map(a => a.id), reports: c.reports.map(a => a.id), title: c.special && c.special.title || null, noClass: !!(c.special && c.special.noClass) })), demoDay: demo ? { start: demo.s ? key(demo.s) : null, reports: demoReports.map(a => a.id) } : null, warnings };

    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', run);
    else run();
})();
