/*
 * A7 task: a two-choice reaction-time task to run on yourself.
 *
 * The stimulus is the one in the background page's demo: 24 dots redrawn
 * about every 60 ms (every 3 or 4 frames at 60 Hz) on both sides of a vertical line, each landing on the correct
 * side with the level's probability (54% and 60% by default, with an optional
 * middle level). Levels are mixed at random within every block. The design is
 * either one "neutral" instruction (the minimum) or alternating speed and
 * accuracy blocks (the stretch), after a practice block saved as block 0.
 *
 * Timing: the onset of each trial is the time stamp of the animation frame in
 * which the dots are first drawn (requestAnimationFrame), and the response is
 * the key or pointer event's own time stamp, both on the performance.now()
 * clock. Keyboard: F or Left, J or Right, Space to go on, Escape to pause.
 * Phones: two big buttons, answered on pointerdown.
 *
 * The trials live in this closure only. Nothing is fetched, sent or stored;
 * Download hands a CSV to the browser's own download, on the visitor's
 * device. The CSV's columns are exactly what the starter's load_rt reads:
 * block,instruction,level,stim_side,response,correct,rt_ms
 */
(function () {
    'use strict';
    const $ = s => document.querySelector(s);
    if (!$('#task')) return;

    const N_DOTS = 24, DOT_MS = 60;          // dots per refresh and refresh interval, as in the demo
    const FIX_MIN = 400, FIX_JIT = 400;      // fixation 0.4 to 0.8 s
    const MAX_RT = 4000;                     // response window, ms
    const FB_MS = 450;                       // feedback, ms
    const TOO_FAST = 150, SPEED_SLOW = 650;  // feedback thresholds, ms
    const RT_MIN = 200, RT_MAX = 3000;       // the starter's default cutoffs (its RT_MIN and RT_MAX), for the done table
    const PRACTICE = { min: 12, sat: 8 };    // practice trials (per instruction with the stretch)
    const MS_PER_TRIAL = 2000;               // for the time estimate
    const COLUMNS = 'block,instruction,level,stim_side,response,correct,rt_ms';

    const setupSec = $('#setup'), runSec = $('#run'), doneSec = $('#done');
    const field = $('#field'), cv = $('#field-canvas'), msg = $('#msg'), progress = $('#progress'), modeEl = $('#mode');
    const statusEl = $('#status'), planEl = $('#plan'), pauseBtn = $('#pause');
    const btnL = $('#btn-left'), btnR = $('#btn-right');
    const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');

    // A small seeded generator (mulberry32), so a run's order and dots come from one seed.
    function rng(seed) {
        let a = seed >>> 0;
        return function () {
            a = (a + 0x6D2B79F5) >>> 0;
            let t = a;
            t = Math.imul(t ^ (t >>> 15), t | 1);
            t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
        };
    }
    function shuffle(list, rand) {
        for (let i = list.length - 1; i > 0; i--) {
            const j = Math.floor(rand() * (i + 1));
            [list[i], list[j]] = [list[j], list[i]];
        }
        return list;
    }
    const clampInt = (x, lo, hi, dflt) => {
        const v = Math.round(Number(x));
        return Number.isFinite(v) ? Math.min(hi, Math.max(lo, v)) : dflt;
    };
    const say = t => { statusEl.textContent = ''; setTimeout(() => { statusEl.textContent = t; }, 30); };

    // ---- Setup
    function readSetup() {
        const design = $('#design-sat').checked ? 'sat' : 'min';
        const lv = [clampInt($('#lv-0').value, 51, 90, 54), clampInt($('#lv-1').value, 51, 90, 60)];
        if ($('#lv-2-on').checked) lv.push(clampInt($('#lv-2').value, 51, 90, 57));
        const levels = Array.from(new Set(lv)).sort((a, b) => a - b);
        const perLevel = clampInt($('#n-level').value, 10, 300, 100);
        const blockSize = clampInt($('#block-size').value, 10, 120, 40);
        return { design, levels, perLevel, blockSize };
    }
    function describePlan() {
        const c = readSetup();
        const nIns = c.design === 'sat' ? 2 : 1;
        const nMain = c.levels.length * c.perLevel * nIns;
        const nPrac = c.design === 'sat' ? 2 * PRACTICE.sat : PRACTICE.min;
        const nBlocks = nIns * Math.ceil(c.levels.length * c.perLevel / c.blockSize);
        const min = Math.round((nMain + nPrac) * MS_PER_TRIAL / 60000);
        $('#n-level-sat').hidden = c.design !== 'sat';
        planEl.textContent = `${nMain} main trials at ${c.levels.length} levels (${c.levels.join('%, ')}% on the correct side)` +
            (c.design === 'sat' ? ', half under speed and half under accuracy instructions' : '') +
            `, in ${nBlocks} block${nBlocks === 1 ? '' : 's'}, plus ${nPrac} practice trials: about ${min} minute${min === 1 ? '' : 's'} with rests.` +
            (c.levels.length < 2 ? ' The model needs at least two different levels.' : '');
        $('#start-practice').disabled = $('#start-main').disabled = c.levels.length < 2;
    }
    $('#form').addEventListener('input', describePlan);
    $('#form').addEventListener('change', describePlan);
    describePlan();

    // Blocks with the levels dealt evenly into each, sides balanced within a level.
    function makeBlocks(instruction, levels, perLevel, blockSize, rand) {
        const total = levels.length * perLevel;
        const nb = Math.ceil(total / blockSize);
        const blocks = Array.from({ length: nb }, () => []);
        let k = 0;
        for (const level of levels) {
            const sides = [];
            for (let i = 0; i < perLevel; i++) sides.push(i % 2 ? 'left' : 'right');
            if (perLevel % 2) sides[perLevel - 1] = rand() < 0.5 ? 'left' : 'right';
            shuffle(sides, rand);
            for (const side of sides) { blocks[k % nb].push({ instruction, level, side }); k++; }
        }
        return blocks.map(b => shuffle(b, rand));
    }
    function makePractice(instruction, levels, n, rand) {
        const list = [];
        for (let i = 0; i < n; i++) list.push({ instruction, level: levels[i % levels.length], side: i % 2 ? 'left' : 'right' });
        return shuffle(list, rand);
    }

    // ---- State
    const S = {
        cfg: null, rand: null, blocks: [], bi: 0, ti: 0, rows: [], downloaded: true,
        phase: 'idle',      // idle, msg, fix, stim, fb, paused, done
        until: 0, onset: 0, nextDots: 0, dots: null, fb: '', fbKind: '', raf: 0,
        dotRand: null, blockStats: null, afterMsg: null
    };

    function start(withPractice) {
        const cfg = readSetup();
        if (cfg.levels.length < 2) return;
        const seed = (Math.floor(performance.now() * 1000) ^ Date.now() ^ 0x5bd1e995) >>> 0;
        const rand = rng(seed);
        const instr = cfg.design === 'sat' ? (rand() < 0.5 ? ['speed', 'accuracy'] : ['accuracy', 'speed']) : ['neutral'];
        const blocks = [];
        if (withPractice) {
            if (cfg.design === 'sat') for (const ins of instr) blocks.push({ n: 0, practice: true, trials: makePractice(ins, cfg.levels, PRACTICE.sat, rand) });
            else blocks.push({ n: 0, practice: true, trials: makePractice('neutral', cfg.levels, PRACTICE.min, rand) });
        }
        const per = instr.map(ins => makeBlocks(ins, cfg.levels, cfg.perLevel, cfg.blockSize, rand));
        let n = 1;
        for (let b = 0; b < per[0].length; b++) for (const list of per) blocks.push({ n: n++, practice: false, trials: list[b] });
        Object.assign(S, { cfg, rand, dotRand: rng(seed ^ 0x9e3779b9), blocks, bi: 0, ti: 0, rows: [], downloaded: true, phase: 'idle' });
        S.totalMain = blocks.filter(b => !b.practice).reduce((s, b) => s + b.trials.length, 0);
        setupSec.hidden = true; doneSec.hidden = true; runSec.hidden = false;
        document.addEventListener('keydown', onKey, true);
        document.addEventListener('visibilitychange', onVisibility);
        window.addEventListener('blur', pause);
        field.focus({ preventScroll: true });
        runSec.scrollIntoView({ block: 'start', behavior: reduceMotion.matches ? 'auto' : 'smooth' });
        resize();
        showBlockIntro();
    }
    $('#start-practice').addEventListener('click', () => start(true));
    $('#start-main').addEventListener('click', () => start(false));

    const INSTR = {
        neutral: { title: 'Fast and accurate', text: 'Answer as quickly and as accurately as you can.' },
        speed: { title: 'Speed', text: 'Answer as fast as you can. Some mistakes are fine; slow answers are not.' },
        accuracy: { title: 'Accuracy', text: 'Take the time you need to be right. Speed does not matter in this block.' }
    };

    // ---- Messages on the field
    function showMsg(html, buttons, then) {
        S.phase = 'msg';
        S.afterMsg = then;
        msg.innerHTML = html;
        if (buttons && buttons.length) {
            const row = document.createElement('div');
            row.className = 'task-actions';
            for (const [label, fn, primary] of buttons) {
                const b = document.createElement('button');
                b.type = 'button';
                b.className = 'btn' + (primary ? ' primary' : '');
                b.textContent = label;
                b.addEventListener('click', fn);
                row.appendChild(b);
            }
            msg.appendChild(row);
        }
        msg.hidden = false;
        say(msg.textContent);
    }
    function hideMsg() { msg.hidden = true; msg.innerHTML = ''; }
    function proceed() {
        if (S.phase !== 'msg' || !S.afterMsg) return;
        const fn = S.afterMsg;
        S.afterMsg = null;
        hideMsg();
        field.focus({ preventScroll: true });
        fn();
        kick();
    }

    function blockLabel(b) {
        const main = S.blocks.filter(x => !x.practice).length;
        return b.practice ? 'Practice' : `Block ${b.n} of ${main}`;
    }
    function showBlockIntro() {
        const b = S.blocks[S.bi];
        const ins = b.trials[0].instruction;
        const I = INSTR[ins];
        let html = `<p class="big ${ins}">${blockLabel(b)}: ${I.title}</p><p>${I.text}</p>`;
        if (S.bi === 0) html += '<p>F or the left button if more dots fall left of the line, J or the right button if more fall right.</p>';
        if (b.practice) html += '<p class="small muted">Practice trials are saved as block 0 and dropped by the starter code.</p>';
        showMsg(html, [['Start (Space)', proceed, true]], () => {
            S.ti = 0;
            S.blockStats = { n: 0, correct: 0, rt: [] };
            modeEl.textContent = I.title;   // the progress label on the right already says practice
            nextTrial(performance.now());
        });
    }
    function showBreak() {
        const b = S.blocks[S.bi];
        const st = S.blockStats;
        const pc = st.n ? Math.round(100 * st.correct / st.n) : 0;
        const med = st.rt.length ? Math.round(st.rt.slice().sort((x, y) => x - y)[Math.floor(st.rt.length / 2)]) : NaN;
        S.bi++;
        if (S.bi >= S.blocks.length) { finish(true); return; }
        const next = S.blocks[S.bi];
        const nextIns = next.trials[0].instruction;
        const html = `<p class="big">${blockLabel(b)} done</p>` +
            `<p>${pc}% correct${Number.isFinite(med) ? `, typical answer ${med} ms` : ''}.</p>` +
            `<p>Rest your eyes and hands. Next: <b>${blockLabel(next)}, ${INSTR[nextIns].title.toLowerCase()}</b>.</p>`;
        showMsg(html, [['Continue (Space)', proceed, true], ['Stop and save', () => finish(false)]], showBlockIntro);
    }

    // ---- Trials
    function nextTrial(now) {
        const b = S.blocks[S.bi];
        if (S.ti >= b.trials.length) { showBreak(); return; }
        S.phase = 'fix';
        S.until = now + FIX_MIN + FIX_JIT * S.rand();
        S.fb = '';
        S.onset = 0;
        S.dots = null;
        const done = S.rows.filter(r => r.block > 0).length;
        progress.textContent = b.practice ? `practice ${S.ti + 1}/${b.trials.length}` : `${done + 1}/${S.totalMain}`;
    }
    function record(response, rt) {
        const b = S.blocks[S.bi], tr = b.trials[S.ti];
        const correct = response === tr.side ? 1 : 0;
        S.rows.push({ block: b.n, instruction: tr.instruction, level: tr.level, stim_side: tr.side, response, correct, rt_ms: rt });
        S.downloaded = false;
        S.blockStats.n++;
        S.blockStats.correct += correct;
        if (Number.isFinite(rt)) S.blockStats.rt.push(rt);
        if (response === 'none') { S.fb = 'Too slow'; S.fbKind = 'slow'; }
        else if (rt < TOO_FAST) { S.fb = 'Too fast'; S.fbKind = 'slow'; }
        else {
            S.fb = correct ? 'Correct' : 'Wrong';
            S.fbKind = correct ? 'ok' : 'bad';
            if (tr.instruction === 'speed' && rt > SPEED_SLOW) S.fb += '. Faster!';
        }
        S.ti++;
        S.phase = 'fb';
        S.until = performance.now() + FB_MS;
    }
    function respond(side, stamp) {
        if (S.phase === 'msg') return;
        if (S.phase !== 'stim' || !S.onset) return;
        const rt = Math.max(0, stamp - S.onset);
        record(side, Math.round(rt * 10) / 10);
        const btn = side === 'left' ? btnL : btnR;
        btn.classList.add('flash');
        setTimeout(() => btn.classList.remove('flash'), 120);
        kick();
    }
    function onKey(e) {
        if (S.phase === 'idle' || S.phase === 'done') return;
        const k = e.key;
        if (k === 'Escape') { e.preventDefault(); if (S.phase === 'paused' || S.phase === 'msg') return; pause(); return; }
        if (k === ' ' || k === 'Spacebar') {
            // Space goes on from a message, and never answers or clicks a focused button.
            if (S.phase === 'msg' || S.phase === 'paused') {
                const t = document.activeElement;
                if (t && t.tagName === 'BUTTON' && msg.contains(t)) return;   // let a focused message button act
                e.preventDefault();
                if (S.phase === 'msg') proceed(); else resume();
            } else e.preventDefault();
            return;
        }
        if (e.repeat || e.ctrlKey || e.metaKey || e.altKey) return;
        if (k === 'f' || k === 'F' || k === 'ArrowLeft') { e.preventDefault(); respond('left', e.timeStamp); }
        else if (k === 'j' || k === 'J' || k === 'ArrowRight') { e.preventDefault(); respond('right', e.timeStamp); }
    }
    for (const [b, side] of [[btnL, 'left'], [btnR, 'right']]) {
        b.addEventListener('pointerdown', e => { if (e.button !== 0 && e.pointerType === 'mouse') return; e.preventDefault(); respond(side, e.timeStamp); });
        b.addEventListener('click', e => { if (e.detail === 0) respond(side, e.timeStamp); });   // Enter on the focused button
    }

    // ---- Pause, resume, visibility
    function pause() {
        if (S.phase === 'idle' || S.phase === 'done' || S.phase === 'paused' || S.phase === 'msg') return;
        // A trial in fixation or on screen is thrown away and repeated; in
        // feedback the answer is already saved and the run goes on to the next.
        const saved = S.phase === 'fb';
        S.phase = 'paused';
        S.dots = null;
        S.fb = '';
        draw();
        const note = saved ? 'Your last answer was saved. The next trial starts when you carry on.' : 'The trial in progress was not saved and will be repeated.';
        msg.innerHTML = `<p class="big">Paused</p><p>${note}</p>`;
        const row = document.createElement('div');
        row.className = 'task-actions';
        const go = document.createElement('button');
        go.type = 'button'; go.className = 'btn primary'; go.textContent = 'Carry on (Space)';
        go.addEventListener('click', resume);
        const stop = document.createElement('button');
        stop.type = 'button'; stop.className = 'btn'; stop.textContent = 'Stop and save';
        stop.addEventListener('click', () => finish(false));
        row.append(go, stop);
        msg.appendChild(row);
        msg.hidden = false;
        go.focus({ preventScroll: true });
        say('Paused. ' + note);
    }
    function resume() {
        if (S.phase !== 'paused') return;
        hideMsg();
        field.focus({ preventScroll: true });
        nextTrial(performance.now());
        kick();
    }
    pauseBtn.addEventListener('click', pause);
    function onVisibility() { if (document.hidden) pause(); }

    // ---- The frame loop: every phase change happens here, so the onset is a frame time stamp.
    function kick() { if (!S.raf && S.phase !== 'idle' && S.phase !== 'done') S.raf = requestAnimationFrame(frame); }
    function frame(now) {
        S.raf = 0;
        if (S.phase === 'idle' || S.phase === 'done') return;
        if (S.phase === 'fix' && now >= S.until) {
            S.phase = 'stim';
            S.onset = 0;
            S.nextDots = 0;
        } else if (S.phase === 'fb' && now >= S.until) {
            nextTrial(now);
        }
        if (S.phase === 'stim') {
            if (!S.onset) { S.onset = now; S.nextDots = now; }
            if (now - S.onset >= MAX_RT) record('none', NaN);
            else if (now >= S.nextDots) {
                const tr = S.blocks[S.bi].trials[S.ti], p = tr.level / 100, r = S.dotRand;
                S.dots = [];
                for (let i = 0; i < N_DOTS; i++) S.dots.push({ right: (r() < p) === (tr.side === 'right'), u: r(), y: r() });
                // Keep the 60 ms rhythm, but never fall behind by more than one refresh.
                S.nextDots = Math.max(S.nextDots + DOT_MS, now + DOT_MS / 2);
            }
        }
        draw();
        if (S.phase !== 'msg' && S.phase !== 'paused') kick();
    }

    // ---- Drawing
    let W = 0, H = 0;
    function color(name) { return getComputedStyle(document.documentElement).getPropertyValue(name).trim() || '#888'; }
    function resize() {
        const dpr = window.devicePixelRatio || 1;
        W = Math.max(1, field.clientWidth);
        H = Math.max(1, field.clientHeight);
        cv.width = Math.round(W * dpr);
        cv.height = Math.round(H * dpr);
        cv.getContext('2d').setTransform(dpr, 0, 0, dpr, 0, 0);
        draw();
    }
    window.addEventListener('resize', resize);
    function draw() {
        if (runSec.hidden) return;
        const g = cv.getContext('2d');
        const ink = color('--ink'), muted = color('--muted');
        g.clearRect(0, 0, W, H);
        const cx = Math.round(W / 2) + 0.5, top = 28, bot = H - 14;
        g.strokeStyle = muted;
        g.lineWidth = 1;
        g.beginPath(); g.moveTo(cx, top); g.lineTo(cx, bot); g.stroke();
        const r = Math.max(3, Math.min(6, H / 65));
        if (S.phase === 'stim' && S.dots) {
            g.fillStyle = ink;
            const half = W / 2, m = Math.max(12, W * 0.04);
            for (const d of S.dots) {
                const x = d.right ? cx + m + d.u * (half - 2 * m) : cx - m - d.u * (half - 2 * m);
                g.beginPath(); g.arc(x, top + r + d.y * (bot - top - 2 * r), r, 0, 2 * Math.PI); g.fill();
            }
        } else if (S.phase === 'fix') {
            g.strokeStyle = ink; g.lineWidth = 2.5;
            g.beginPath(); g.moveTo(cx - 12, H / 2); g.lineTo(cx + 12, H / 2); g.stroke();
        } else if (S.phase === 'fb' && S.fb) {
            g.font = `600 ${Math.round(Math.max(16, Math.min(22, H / 13)))}px ${color('--sans') || 'sans-serif'}`;
            g.textAlign = 'center'; g.textBaseline = 'middle';
            const tw = g.measureText(S.fb).width;
            g.fillStyle = color('--surface');
            g.fillRect(cx - tw / 2 - 12, H / 2 - 18, tw + 24, 36);
            g.fillStyle = S.fbKind === 'ok' ? color('--accent') : S.fbKind === 'bad' ? ink : color('--warn');
            g.fillText(S.fb, cx, H / 2);
        }
    }
    const darkMode = window.matchMedia('(prefers-color-scheme: dark)');
    (darkMode.addEventListener ? darkMode.addEventListener('change', draw) : darkMode.addListener(draw));

    // ---- Finish, summary and download
    function finish(complete) {
        if (S.phase === 'done' || S.phase === 'idle') return;
        S.phase = 'done';
        if (S.raf) { cancelAnimationFrame(S.raf); S.raf = 0; }
        document.removeEventListener('keydown', onKey, true);
        document.removeEventListener('visibilitychange', onVisibility);
        window.removeEventListener('blur', pause);
        hideMsg();
        runSec.hidden = true;
        doneSec.hidden = false;
        const main = S.rows.filter(r => r.block > 0);
        $('#done-text').textContent = (complete ? 'That is the whole run. ' : 'Run stopped early. ') +
            `You have ${main.length} main trials and ${S.rows.length - main.length} practice trials. ` +
            'Download the file now: it is not kept anywhere, and reloading or leaving the page loses it.';
        const tbl = $('#done-table');
        const ins = Array.from(new Set(main.map(r => r.instruction)));
        let html = '<caption>Your main trials with answers between 0.2 and 3 s, the starter&rsquo;s default cutoffs</caption><thead><tr><th>Instruction</th><th class="num">Level</th><th class="num">Trials</th><th class="num">Correct</th><th class="num">Median RT</th></tr></thead><tbody>';
        for (const i of ins) for (const lv of S.cfg.levels) {
            const rs = main.filter(r => r.instruction === i && r.level === lv && r.response !== 'none' && r.rt_ms >= RT_MIN && r.rt_ms <= RT_MAX);
            if (!rs.length) continue;
            const rts = rs.map(r => r.rt_ms).sort((a, b) => a - b);
            const pc = Math.round(100 * rs.filter(r => r.correct).length / rs.length);
            html += `<tr><td>${i}</td><td class="num">${lv}%</td><td class="num">${rs.length}</td><td class="num">${pc}%</td><td class="num">${Math.round(rts[Math.floor(rts.length / 2)])} ms</td></tr>`;
        }
        tbl.innerHTML = html + '</tbody>';
        $('#download').disabled = S.rows.length === 0;
        $('#download').focus({ preventScroll: true });
        doneSec.scrollIntoView({ block: 'start', behavior: reduceMotion.matches ? 'auto' : 'smooth' });
        say($('#done-text').textContent);
    }
    function csv() {
        const lines = [COLUMNS];
        for (const r of S.rows) {
            lines.push([r.block, r.instruction, r.level, r.stim_side, r.response, r.correct,
                Number.isFinite(r.rt_ms) ? r.rt_ms.toFixed(1) : 'NaN'].join(','));
        }
        return lines.join('\n') + '\n';
    }
    // The blob URL is kept until the next download, not revoked after a short
    // delay: iOS Safari asks "Download?" first and reads the blob only after
    // the tap, so revoking it early loses the file. The page frees it on unload.
    let blobUrl = '';
    $('#download').addEventListener('click', () => {
        if (blobUrl) URL.revokeObjectURL(blobUrl);
        const url = blobUrl = URL.createObjectURL(new Blob([csv()], { type: 'text/csv' }));
        const a = document.createElement('a');
        a.href = url;
        a.download = 'a7_rt.csv';
        document.body.appendChild(a);
        a.click();
        a.remove();
        S.downloaded = true;
    });
    $('#again').addEventListener('click', () => {
        if (S.rows.length && !S.downloaded && !window.confirm('Set up a new run? The trials you have not downloaded will be lost.')) return;
        Object.assign(S, { phase: 'idle', rows: [], blocks: [], downloaded: true });
        doneSec.hidden = true;
        setupSec.hidden = false;
        $('#start-practice').focus();
    });

    // A back swipe, pull to refresh or a link would lose every trial: ask first
    // while there are trials that have not been downloaded.
    window.addEventListener('beforeunload', e => {
        if (S.rows.length && !S.downloaded) { e.preventDefault(); e.returnValue = ''; }
    });

    // For checking from the console or a test.
    window.a7Task = { get state() { return S; }, csv, finish };
})();
