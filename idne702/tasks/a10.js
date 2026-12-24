/*
 * A10 task: a metronome, a short countdown, then the phone's motion readings
 * (acceleration with and without gravity, with time stamps) for a set time,
 * once for each size of movement in a shuffled plan. Saves them as the CSV
 * the A10 starter code reads:
 *   t_ms,block,size_label,tempo_bpm,ax,ay,az,ax_g,ay_g,az_g
 *
 * The motion sensor is read only after a button press (on iPhones and iPads
 * the permission request comes from that press), and only while a check or a
 * recording runs. The clicks are made with WebAudio in the page. Readings are
 * kept in memory; nothing is fetched, uploaded or stored, and Download hands
 * the file to the browser's own download, on the visitor's device.
 */
(function () {
    'use strict';
    const $ = s => document.querySelector(s);
    const root = $('#a10-task');
    if (!root) return;

    const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
    const darkMode = window.matchMedia('(prefers-color-scheme: dark)');
    const COLUMNS = 't_ms,block,size_label,tempo_bpm,ax,ay,az,ax_g,ay_g,az_g';
    const FILE_NAME = 'a10_motion.csv';
    const SPANS = { 4: [5, 10, 20, 40], 5: [5, 10, 15, 25, 40], 6: [5, 8, 12, 18, 27, 40] };
    const COUNT_S = 3;        // countdown, about this many seconds of clicks
    const SHOW_MS = 5000;     // the live trace's window
    const NO_SENSOR_MS = 1500;

    const S = {
        tempo: 120, nSizes: 4, reps: 2, dur: 30,
        plan: [],             // size indices (0-based), in the order to record
        next: 0,              // index into plan
        blocks: [],           // saved: { block, label, tempo, rows: [] } ; row = [t, ax, ay, az, gx, gy, gz]
        blockNo: 0,
        run: null,            // while recording or checking
        ctx: null,            // one AudioContext, made on the first press
        metro: null,          // { timer, next, beat, beats: [{perf, n}] }
        permission: null,     // null (not asked), 'granted', 'denied'
        unsaved: false        // a recording has been kept since the last download
    };

    const els = {
        phoneNote: $('#a10-phone-note'), sizesBody: $('#a10-sizes-body'), sizesNote: $('#a10-sizes-note'),
        check: $('#a10-check'), preview: $('#a10-preview'), checkMsg: $('#a10-check-msg'),
        plan: $('#a10-plan'), shuffle: $('#a10-shuffle'), beat: $('#a10-beat'), big: $('#a10-big'), what: $('#a10-what'),
        start: $('#a10-start'), redo: $('#a10-redo'), msg: $('#a10-msg'), trace: $('#a10-trace'),
        summary: $('#a10-summary'), download: $('#a10-download'), clear: $('#a10-clear'), saveMsg: $('#a10-save-msg')
    };

    function say(el, text, warn) {
        el.textContent = text || '';
        el.classList.toggle('warn', !!warn);
    }
    const fmt = (v, d) => String(v.toFixed(d)).replace(/-/g, '−');

    // ---- Sizes and the plan
    const spans = () => SPANS[S.nSizes];
    const labelOf = i => `s${i + 1}_${spans()[i]}cm`;
    const peakOf = (span, tempo) => { const f = tempo / 120; return (2 * Math.PI * f) ** 2 * span / 200; };
    function sizeWords(i) {
        const n = S.nSizes, w = i === 0 ? 'smallest' : i === n - 1 ? 'largest' : '';
        return `size ${i + 1}${w ? ' (' + w + ')' : ''}, about ${spans()[i]} cm end to end`;
    }
    function renderSizes() {
        els.sizesBody.textContent = '';
        spans().forEach((sp, i) => {
            const tr = document.createElement('tr');
            for (const t of [labelOf(i), `${sp} cm`, `${fmt(peakOf(sp, S.tempo), 1)} m/s²`]) {
                const td = document.createElement('td'); td.textContent = t; tr.appendChild(td);
            }
            els.sizesBody.appendChild(tr);
        });
        const f = S.tempo / 120;
        els.sizesNote.textContent = `At ${S.tempo} clicks a minute each stroke takes ${fmt(60 / S.tempo, 2)} s and a full cycle, there and back, ${fmt(1 / f, 2)} s (${fmt(f, 2)} cycles a second). For a smooth movement the peak acceleration is (2πf)² times half the span, so it grows with the size and with the square of the tempo. A real stroke peaks somewhat higher than this smooth figure. Most phones measure up to 8 g (about 78 m/s²) or more, far above every row; an old phone whose sensor stops at 2 g (about 20 m/s²) would flatten the peaks of the largest size at 180 clicks a minute.`;
    }
    function shuffled(p) {
        p = p.slice();
        for (let i = p.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [p[i], p[j]] = [p[j], p[i]]; }
        return p;
    }
    // A shuffled plan, redrawn a few times to avoid the same size twice in a row.
    function makePlan() {
        const base = [];
        for (let r = 0; r < S.reps; r++) for (let i = 0; i < S.nSizes; i++) base.push(i);
        let p = shuffled(base);
        for (let tries = 0; tries < 200 && p.some((v, i) => i > 0 && v === p[i - 1]); tries++) p = shuffled(base);
        S.plan = p; S.next = 0;
    }
    function renderPlan() {
        els.plan.textContent = '';
        S.plan.forEach((sz, k) => {
            const li = document.createElement('li');
            li.textContent = sizeWords(sz);
            if (k < S.next) li.className = 'done';
            else if (k === S.next) li.className = 'current';
            els.plan.appendChild(li);
        });
        const left = S.plan.length - S.next;
        els.start.textContent = left > 0 ? `Start recording ${S.next + 1} of ${S.plan.length}` : 'Record one more of the last size';
        els.shuffle.disabled = !!S.run || S.next >= S.plan.length;
    }

    // ---- Segmented controls
    function seg(id, key, onChange) {
        const box = $(id), btns = Array.from(box.querySelectorAll('button'));
        btns.forEach(b => b.addEventListener('click', () => {
            if (S.run) return;
            btns.forEach(x => x.setAttribute('aria-pressed', String(x === b)));
            S[key] = +b.dataset.value;
            onChange();
        }));
        const on = btns.find(b => b.getAttribute('aria-pressed') === 'true');
        if (on) S[key] = +on.dataset.value;
        return btns;
    }
    const segBtns = [
        ...seg('#a10-tempo', 'tempo', () => { renderSizes(); if (S.metro && S.metro.preview) { stopMetro(); startPreview(); } }),
        ...seg('#a10-sizes', 'nSizes', () => { renderSizes(); replan(); }),
        ...seg('#a10-reps', 'reps', replan),
        ...seg('#a10-dur', 'dur', () => {})
    ];
    function replan() {
        makePlan(); renderPlan();
        if (S.blocks.length) say(els.msg, 'The plan was remade for the new settings. Recordings already made are kept and will be saved with the rest.');
    }

    // ---- Audio: a metronome scheduled ahead on the audio clock
    function audio() {
        if (!S.ctx) {
            const AC = window.AudioContext || window.webkitAudioContext;
            if (!AC) return null;
            // In Safari 16.4+ this lets the clicks play with the silent switch on.
            try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) { /* not supported */ }
            S.ctx = new AC();
        }
        if (S.ctx.state === 'suspended') S.ctx.resume();
        return S.ctx;
    }
    function click(time, high) {
        const ctx = S.ctx, o = ctx.createOscillator(), g = ctx.createGain();
        o.frequency.value = high ? 1760 : 1000;
        g.gain.setValueAtTime(0.0001, time);
        g.gain.exponentialRampToValueAtTime(high ? 0.6 : 0.4, time + 0.004);
        g.gain.exponentialRampToValueAtTime(0.0001, time + 0.05);
        o.connect(g); g.connect(ctx.destination);
        o.start(time); o.stop(time + 0.06);
    }
    // performance.now() of an audio-clock time.
    function perfOf(t) {
        const ctx = S.ctx;
        if (ctx.getOutputTimestamp) {
            const ts = ctx.getOutputTimestamp();
            if (ts && ts.performanceTime > 0) return ts.performanceTime + (t - ts.contextTime) * 1000;
        }
        // No output time stamp: add the output delay the context reports, as the click is heard that late.
        return performance.now() + (t - ctx.currentTime + (ctx.outputLatency || 0) + (ctx.baseLatency || 0)) * 1000;
    }
    // highBeats: beat numbers that get the high click. onBeat(n, perf) runs as each is scheduled.
    function startMetro(highBeats, onBeat) {
        const ctx = audio();
        const m = { beat: 0, beats: [], highBeats: highBeats || new Set(), onBeat, period: 60 / S.tempo, timer: 0, preview: false, silent: !ctx };
        m.t0 = performance.now() + 150;
        if (ctx) m.next = ctx.currentTime + 0.15;
        const tick = () => {
            const horizon = ctx ? ctx.currentTime + 0.15 : 0;
            const nowP = performance.now();
            while (ctx ? m.next < horizon : m.t0 + m.beat * m.period * 1000 < nowP + 150) {
                const perf = ctx ? perfOf(m.next) : m.t0 + m.beat * m.period * 1000;
                if (ctx) click(m.next, m.highBeats.has(m.beat));
                m.beats.push({ perf, n: m.beat });
                if (m.beats.length > 64) m.beats.shift();
                if (m.onBeat) m.onBeat(m.beat, perf);
                m.beat++;
                if (ctx) m.next += m.period;
            }
        };
        tick();
        m.timer = setInterval(tick, 25);
        S.metro = m;
        if (!ctx) say(els.msg, 'This browser cannot play sound here, so there are no clicks; follow the flashing dot.', true);
        return m;
    }
    // Stops the running metronome, or only the given one if it is still running.
    function stopMetro(only) {
        if (only && S.metro !== only) return;
        if (S.metro) clearInterval(S.metro.timer);
        S.metro = null;
        els.beat.classList.remove('on');
    }
    function startPreview() {
        const m = startMetro(null, null);
        m.preview = true;
        els.preview.textContent = 'Stop the metronome';
        els.preview.setAttribute('aria-pressed', 'true');
    }
    els.preview.addEventListener('click', () => {
        if (S.run) return;
        if (S.metro) { stopMetro(); els.preview.textContent = 'Try the metronome'; els.preview.setAttribute('aria-pressed', 'false'); }
        else startPreview();
    });

    // The beat dot, lit for a short time after each click.
    function beatLoop() {
        const m = S.metro;
        if (m) {
            const now = performance.now();
            let on = false;
            for (const b of m.beats) if (now >= b.perf && now - b.perf < 110) on = true;
            els.beat.classList.toggle('on', on);
        }
        requestAnimationFrame(beatLoop);
    }
    requestAnimationFrame(beatLoop);

    // ---- The motion sensor
    async function askPermission() {
        if (typeof window.DeviceMotionEvent === 'undefined') return 'none';
        if (typeof DeviceMotionEvent.requestPermission === 'function' && S.permission !== 'granted') {
            try {
                S.permission = await DeviceMotionEvent.requestPermission();
            } catch (e) {
                S.permission = 'denied';
            }
            // Only a plain no stops here; any other answer is tested by whether readings arrive.
            return S.permission === 'denied' ? 'denied' : 'granted';
        }
        S.permission = 'granted';
        return 'granted';
    }
    const num = v => (v === null || v === undefined || !Number.isFinite(+v)) ? NaN : +v;
    function stampOf(e) {
        const now = performance.now(), ts = e.timeStamp;
        return (Number.isFinite(ts) && ts > 0 && Math.abs(ts - now) < 5000) ? ts : now;
    }
    // iOS browsers remember a no until the browser itself is quit, so reopening the tab is not enough.
    const DENIED_TEXT = 'Permission for the motion sensor was not given. On an iPhone or iPad, quit the browser completely (swipe it away in the app switcher), open this page again and choose Allow.';
    const noSensorText = 'No motion readings arrived. This device seems to have no motion sensor (most laptops do not), or the browser keeps it from pages. This page needs a phone: open it in the phone’s browser.';

    els.check.addEventListener('click', async () => {
        if (S.run) return;
        audio();   // inside the tap, before any await, so iOS lets the clicks play
        const p = await askPermission();
        if (p === 'none') { say(els.checkMsg, noSensorText, true); return; }
        if (p !== 'granted') { say(els.checkMsg, DENIED_TEXT, true); return; }
        if (!window.isSecureContext) { say(els.checkMsg, 'The motion sensor needs a secure (https) page.', true); return; }
        const run = { kind: 'check', n: 0, nNoG: 0, first: 0, last: 0 };
        run.onMotion = e => {
            const g = e.accelerationIncludingGravity;
            if (!g || !Number.isFinite(num(g.x))) return;
            const t = stampOf(e);
            if (!run.n) run.first = t;
            run.last = t; run.n++;
            if (e.acceleration && Number.isFinite(num(e.acceleration.x))) run.nNoG++;
        };
        S.run = run; lockControls(true);
        window.addEventListener('devicemotion', run.onMotion);
        say(els.checkMsg, 'Listening to the motion sensor for 2 s...');
        setTimeout(() => {
            window.removeEventListener('devicemotion', run.onMotion);
            S.run = null; lockControls(false);
            if (run.n < 5) { say(els.checkMsg, noSensorText, true); return; }
            const rate = (run.n - 1) / ((run.last - run.first) / 1000);
            let t = `The motion sensor works: about ${Math.round(rate)} readings a second.`;
            t += run.nNoG ? ' It gives acceleration with and without gravity.' : ' It gives acceleration with gravity only; the starter will use that.';
            say(els.checkMsg, t);
            els.phoneNote.hidden = true;
        }, 2000);
    });

    // ---- Recording one block
    function lockControls(on) {
        segBtns.forEach(b => { b.disabled = on; });
        els.check.disabled = on; els.preview.disabled = on && !(S.metro && S.metro.preview);
        els.shuffle.disabled = on || S.next >= S.plan.length;
        els.redo.disabled = on || !S.blocks.length;
        els.download.disabled = on || !S.blocks.length;
        els.clear.disabled = on || !S.blocks.length;
    }

    // Keep the screen on while a recording runs, where the browser offers a wake lock
    // (Screen Wake Lock API). Resolves to the lock, or null if there is none.
    const NO_WAKE_TEXT = 'This browser cannot keep the screen on by itself, so set the phone\u2019s auto-lock to 2 minutes or Never while you record, or the screen may lock partway through.';
    function requestWake() {
        if (!navigator.wakeLock || typeof navigator.wakeLock.request !== 'function') return Promise.resolve(null);
        try {
            return navigator.wakeLock.request('screen').catch(() => null);
        } catch (e) {
            return Promise.resolve(null);
        }
    }
    function releaseWake(lock) {
        if (lock && !lock.released) lock.release().catch(() => {});
    }

    els.start.addEventListener('click', async () => {
        if (S.run && S.run.kind === 'block') { finishBlock(false, 'Recording stopped; nothing was kept from it.'); return; }
        if (S.run) return;
        audio();   // inside the tap, before any await, so iOS lets the clicks play
        const wake = requestWake();   // likewise inside the tap
        const fail = text => { wake.then(releaseWake); say(els.msg, text, true); };
        const p = await askPermission();
        if (p === 'none') { fail(noSensorText); return; }
        if (p !== 'granted') { fail(DENIED_TEXT); return; }
        if (!window.isSecureContext) { fail('The motion sensor needs a secure (https) page.'); return; }
        if (S.metro) { stopMetro(); els.preview.textContent = 'Try the metronome'; els.preview.setAttribute('aria-pressed', 'false'); }
        const sz = S.next < S.plan.length ? S.plan[S.next] : (S.blocks.length ? S.blocks[S.blocks.length - 1].sizeIdx : S.plan[0]);
        const nCount = Math.max(4, Math.round(COUNT_S * S.tempo / 60));
        const nRec = Math.round(S.dur * S.tempo / 60);
        const run = {
            kind: 'block', sizeIdx: sz, label: labelOf(sz), tempo: S.tempo, dur: S.dur, nCount, nRec,
            T0: NaN, rows: [], live: [], events: 0, valid: 0, started: performance.now(), done: false
        };
        run.onMotion = e => {
            run.events++;
            const g = e.accelerationIncludingGravity, a = e.acceleration;
            const gx = g ? num(g.x) : NaN, gy = g ? num(g.y) : NaN, gz = g ? num(g.z) : NaN;
            const ax = a ? num(a.x) : NaN, ay = a ? num(a.y) : NaN, az = a ? num(a.z) : NaN;
            if (!Number.isFinite(gx) && !Number.isFinite(ax)) return;
            run.valid++;
            const ts = stampOf(e);
            run.live.push([ts, ax, ay, az, gx, gy, gz]);
            while (run.live.length && run.live[0][0] < ts - SHOW_MS - 500) run.live.shift();
            if (Number.isFinite(run.T0)) {
                const t = ts - run.T0;
                if (t >= 0 && t < run.dur * 1000) run.rows.push([t, ax, ay, az, gx, gy, gz]);
            }
        };
        S.run = run;
        lockControls(true);
        els.start.textContent = 'Stop';
        window.addEventListener('devicemotion', run.onMotion);
        const highs = new Set([nCount, nCount + nRec]);
        startMetro(highs, (n, perf) => {
            if (n === nCount) run.T0 = perf;
            if (n === nCount + nRec) run.Tend = perf;
        });
        say(els.msg, `Recording ${S.next + 1}: ${sizeWords(sz)}, at ${S.tempo} clicks a minute. Start moving with the clicks; logging begins on the high click.`);
        wake.then(lock => {
            if (S.run !== run) { releaseWake(lock); return; }
            run.wake = lock;
            if (!lock) say(els.msg, els.msg.textContent + ' ' + NO_WAKE_TEXT, true);
        });
        run.timer = setInterval(() => statusTick(run), 100);
        statusTick(run);
        requestAnimationFrame(drawLoop);
    });

    function statusTick(run) {
        if (S.run !== run) return;
        const now = performance.now();
        if (now - run.started > NO_SENSOR_MS && run.valid === 0) { finishBlock(false, noSensorText, true); return; }
        if (!Number.isFinite(run.T0) || now < run.T0) {
            const left = Number.isFinite(run.T0) ? (run.T0 - now) / 1000 : COUNT_S;
            els.big.textContent = String(Math.max(1, Math.ceil(left)));
            els.what.textContent = `Get moving: ${sizeWords(run.sizeIdx)}. Logging starts in ${Math.max(1, Math.ceil(left))} s.`;
        } else {
            const left = run.dur - (now - run.T0) / 1000;
            if (left <= 0) { finishBlock(true); return; }
            els.big.textContent = String(Math.ceil(left));
            els.what.textContent = `Recording ${sizeWords(run.sizeIdx)}: ${Math.ceil(left)} s left. Keep moving with the clicks.`;
        }
    }

    function finishBlock(keep, message, warn) {
        const run = S.run;
        if (!run || run.kind !== 'block') return;
        clearInterval(run.timer);
        window.removeEventListener('devicemotion', run.onMotion);
        run.done = true;
        S.run = null;
        releaseWake(run.wake);
        run.wake = null;
        const m = S.metro;
        if (keep) setTimeout(() => stopMetro(m), 250); else stopMetro();
        els.big.textContent = '\u00b7';
        let text = message || '';
        if (keep) {
            if (run.rows.length < 20) {
                text = 'Too few readings arrived during the logging to keep this recording. Try again, with the screen on.';
                warn = true;
            } else {
                S.blockNo++;
                const rows = run.rows;
                const fromPlan = S.next < S.plan.length;
                const block = { block: S.blockNo, sizeIdx: run.sizeIdx, label: run.label, tempo: run.tempo, rows, fromPlan };
                S.blocks.push(block);
                S.unsaved = true;
                if (fromPlan) S.next++;
                const n = rows.length, span = (rows[n - 1][0] - rows[0][0]) / 1000, rate = (n - 1) / span;
                let gaps = 0;
                for (let i = 1; i < n; i++) if (rows[i][0] - rows[i - 1][0] > 2.5 * 1000 / rate) gaps++;
                const noG = rows.some(r => Number.isFinite(r[1]));
                const rms = rmsOf(rows, noG);
                block.rms = rms;
                text = `Recording ${block.block} kept: ${block.label} at ${block.tempo} clicks a minute, ${n} readings at about ${Math.round(rate)} a second, RMS acceleration ${fmt(rms, 2)} m/s² (a rough check that bigger movements read bigger).`;
                if (!noG) text += ' The phone gave acceleration with gravity only.';
                if (gaps > 0.02 * n) { text += ' Some readings were missing (did the screen dim?), so look at this one closely.'; warn = true; }
                text += S.next < S.plan.length ? ' Rest, then start the next one.' : ' That completes the plan. Download the file below.';
            }
        }
        say(els.msg, text, warn);
        els.what.textContent = keep && S.blocks.length ? `Last kept: recording ${S.blocks[S.blocks.length - 1].block}, ${S.blocks[S.blocks.length - 1].label}.` : 'Ready.';
        lockControls(false);
        renderPlan();
        renderSummary();
        drawTrace();
    }
    // RMS of the acceleration about its mean, summed over the three axes (no gravity if given).
    function rmsOf(rows, noG) {
        let v = 0;
        for (let ax = 0; ax < 3; ax++) {
            const c = noG ? 1 + ax : 4 + ax;
            let s = 0, q = 0, n = 0;
            for (const r of rows) if (Number.isFinite(r[c])) { s += r[c]; q += r[c] * r[c]; n++; }
            if (n > 1) v += (q - s * s / n) / (n - 1);
        }
        return Math.sqrt(v);
    }

    els.redo.addEventListener('click', () => {
        if (S.run || !S.blocks.length) return;
        const last = S.blocks.pop();
        S.blockNo--;
        if (last.fromPlan && S.next > 0) S.next--;   // the plan may have been remade since
        say(els.msg, `Recording ${last.block} (${last.label}) was removed. Press Start to record it again.`);
        lockControls(false); renderPlan(); renderSummary(); drawTrace();
        els.start.focus();
    });
    els.shuffle.addEventListener('click', () => {
        if (S.run) return;
        const done = S.plan.slice(0, S.next), rest = S.plan.slice(S.next);
        S.plan = done.concat(shuffled(rest));
        renderPlan();
        say(els.msg, 'The recordings still to make were shuffled again.');
    });

    // ---- Saving
    function renderSummary() {
        if (!S.blocks.length) { els.summary.textContent = 'No recordings yet.'; return; }
        const rows = S.blocks.reduce((t, b) => t + b.rows.length, 0);
        const by = {};
        for (const b of S.blocks) { const k = `${b.label} at ${b.tempo}`; by[k] = (by[k] || 0) + 1; }
        const parts = Object.keys(by).sort().map(k => `${k} (${by[k]})`);
        const nSizes = new Set(S.blocks.map(b => b.label + '@' + b.tempo)).size;
        els.summary.textContent = `${S.blocks.length} recording${S.blocks.length > 1 ? 's' : ''}, ${rows} rows: ${parts.join(', ')}.` + (nSizes < 4 ? ` The brief asks for at least four sizes; ${nSizes} so far.` : '');
    }
    const cell = (v, d) => Number.isFinite(v) ? v.toFixed(d) : 'NaN';
    function csvText() {
        const out = [COLUMNS];
        for (const b of S.blocks) for (const r of b.rows) {
            out.push([cell(r[0], 1), b.block, b.label, b.tempo, cell(r[1], 4), cell(r[2], 4), cell(r[3], 4), cell(r[4], 4), cell(r[5], 4), cell(r[6], 4)].join(','));
        }
        return out.join('\n') + '\n';
    }
    // The blob URL is kept until the next download, not revoked after a short
    // delay: iOS Safari asks "Download?" first and reads the blob only after
    // the tap, so revoking it early loses the file. The page frees it on unload.
    let blobUrl = '';
    els.download.addEventListener('click', () => {
        if (!S.blocks.length) return;
        const blob = new Blob([csvText()], { type: 'text/csv' });
        if (blobUrl) URL.revokeObjectURL(blobUrl);
        const url = blobUrl = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url; a.download = FILE_NAME;
        document.body.appendChild(a); a.click(); a.remove();
        S.unsaved = false;
        say(els.saveMsg, `Saved ${FILE_NAME} (${(blob.size / 1024).toFixed(0)} KB) to your device, in your browser’s downloads. Move it into the folder with the starter code.`);
    });
    els.clear.addEventListener('click', () => {
        if (S.run || !S.blocks.length) return;
        if (!window.confirm('Clear all recordings from this page? Anything not downloaded is lost.')) return;
        S.blocks = []; S.blockNo = 0; S.unsaved = false;
        makePlan();
        say(els.saveMsg, 'All recordings were cleared and the plan was shuffled again.');
        say(els.msg, '');
        els.what.textContent = 'Nothing recorded yet.';
        lockControls(false); renderPlan(); renderSummary(); drawTrace();
        els.start.focus();
    });

    // ---- The live trace
    function color(name) { return getComputedStyle(document.documentElement).getPropertyValue(name).trim() || '#888'; }
    function fit(cv) {
        const dpr = window.devicePixelRatio || 1;
        const w = Math.max(1, cv.clientWidth), h = Math.max(1, cv.clientHeight);
        if (cv.width !== Math.round(w * dpr) || cv.height !== Math.round(h * dpr)) { cv.width = Math.round(w * dpr); cv.height = Math.round(h * dpr); }
        const g = cv.getContext('2d');
        g.setTransform(dpr, 0, 0, dpr, 0, 0);
        return { g, w, h };
    }
    let lastDraw = 0;
    function drawLoop(now) {
        if (!S.run || S.run.kind !== 'block') return;
        // Under reduced motion the trace still updates, four times a second, without scrolling smoothly.
        if (!reduceMotion.matches || now - lastDraw > 250) { drawTrace(); lastDraw = now; }
        requestAnimationFrame(drawLoop);
    }
    function drawTrace() {
        const { g, w, h } = fit(els.trace);
        g.clearRect(0, 0, w, h);
        const ink = color('--ink'), muted = color('--muted'), line = color('--line'), accent = color('--accent');
        const cols = darkMode.matches ? ['#6cb6ff', '#f0a35e', '#9ad27a'] : ['#1f6fb5', '#c25e10', '#3d8a2a'];
        const font = '12px system-ui, -apple-system, "Segoe UI", Roboto, sans-serif';
        g.font = font;
        const run = S.run && S.run.kind === 'block' ? S.run : null;
        let pts, tEnd, label;
        if (run) {
            pts = run.live.map(r => r.slice()); tEnd = performance.now();
            label = 'Live';
        } else if (S.blocks.length) {
            const b = S.blocks[S.blocks.length - 1];
            pts = b.rows.map(r => r.slice()); tEnd = pts.length ? pts[pts.length - 1][0] : 0;
            label = `Recording ${b.block}, last 5 s`;
        } else {
            g.fillStyle = muted; g.textAlign = 'center'; g.textBaseline = 'middle';
            g.fillText('The acceleration appears here while you record.', w / 2, h / 2);
            els.trace.setAttribute('aria-label', 'The phone’s acceleration without gravity on its three axes over the last few seconds. Nothing recorded yet.');
            return;
        }
        // Use the columns without gravity, or the ones with it minus their mean.
        const noG = pts.some(r => Number.isFinite(r[1]));
        const tStart = tEnd - SHOW_MS;
        const win = pts.filter(r => r[0] >= tStart);
        const series = [0, 1, 2].map(ax => {
            const c = noG ? 1 + ax : 4 + ax;
            const vals = win.map(r => r[c]).filter(Number.isFinite);
            const m = noG ? 0 : (vals.length ? vals.reduce((s, v) => s + v, 0) / vals.length : 0);
            return win.map(r => [r[0], r[c] - m]);
        });
        let ymax = 1;
        for (const s of series) for (const p of s) if (Number.isFinite(p[1])) ymax = Math.max(ymax, Math.abs(p[1]));
        ymax = Math.ceil(ymax * 1.1);
        const x0 = 40, x1 = w - 8, y0 = 22, y1 = h - 20;
        const X = t => x0 + (x1 - x0) * (t - tStart) / SHOW_MS, Y = v => (y0 + y1) / 2 - v / ymax * (y1 - y0) / 2;
        g.strokeStyle = line; g.lineWidth = 1;
        g.beginPath(); g.moveTo(x0, Math.round(Y(0)) + 0.5); g.lineTo(x1, Math.round(Y(0)) + 0.5); g.stroke();
        g.fillStyle = muted; g.textAlign = 'right'; g.textBaseline = 'middle';
        for (const v of [-ymax, 0, ymax]) g.fillText(fmt(v, 0), x0 - 6, Y(v));
        g.textAlign = 'left'; g.textBaseline = 'top';
        g.fillStyle = ink;
        g.fillText(`${label}: m/s²${noG ? '' : ' (with gravity, mean removed)'}`, x0, 3);
        // clicks
        if (run && S.metro) {
            g.strokeStyle = accent; g.setLineDash([2, 3]);
            for (const b of S.metro.beats) if (b.perf >= tStart && b.perf <= tEnd) {
                const x = Math.round(X(b.perf)) + 0.5;
                g.beginPath(); g.moveTo(x, y0); g.lineTo(x, y1); g.stroke();
            }
            g.setLineDash([]);
        } else if (!run && S.blocks.length) {
            const b = S.blocks[S.blocks.length - 1], per = 60000 / b.tempo;
            g.strokeStyle = accent; g.setLineDash([2, 3]);
            for (let t = Math.ceil(tStart / per) * per; t <= tEnd; t += per) {
                const x = Math.round(X(t)) + 0.5;
                g.beginPath(); g.moveTo(x, y0); g.lineTo(x, y1); g.stroke();
            }
            g.setLineDash([]);
        }
        series.forEach((s, k) => {
            g.strokeStyle = cols[k]; g.lineWidth = 1.4; g.beginPath();
            let pen = false;
            for (const p of s) {
                if (!Number.isFinite(p[1])) { pen = false; continue; }
                const x = X(p[0]), y = Y(p[1]);
                if (pen) g.lineTo(x, y); else { g.moveTo(x, y); pen = true; }
            }
            g.stroke();
        });
        // legend
        g.textBaseline = 'bottom';
        let lx = x0;
        ['x', 'y', 'z', 'clicks'].forEach((name, k) => {
            const c = k < 3 ? cols[k] : accent;
            g.strokeStyle = c; g.lineWidth = 2;
            if (k === 3) g.setLineDash([2, 3]);
            g.beginPath(); g.moveTo(lx, h - 7); g.lineTo(lx + 14, h - 7); g.stroke(); g.setLineDash([]);
            g.fillStyle = muted; g.fillText(name, lx + 18, h - 1);
            lx += 18 + g.measureText(name).width + 14;
        });
        g.textAlign = 'right';
        g.fillText('last 5 s', x1, h - 1);
        els.trace.setAttribute('aria-label', `${label}: acceleration on the phone’s three axes over 5 seconds, scale ±${ymax} m/s².`);
    }
    window.addEventListener('resize', () => { if (!S.run) drawTrace(); });
    darkMode.addEventListener && darkMode.addEventListener('change', () => drawTrace());

    // A back swipe, pull to refresh or a link would lose every recording: ask
    // first while there are recordings that have not been downloaded.
    window.addEventListener('beforeunload', e => {
        if (S.unsaved && S.blocks.length) { e.preventDefault(); e.returnValue = ''; }
    });

    // Leaving the page mid-recording: stop cleanly.
    document.addEventListener('visibilitychange', () => {
        if (document.hidden && S.run && S.run.kind === 'block') finishBlock(false, 'The page was hidden, so the recording stopped and nothing was kept from it. Keep the screen on and the page open while it records.', true);
    });

    if (typeof window.DeviceMotionEvent === 'undefined') {
        els.phoneNote.textContent = 'This browser gives pages no motion sensor, so it cannot record here. Open this page on a phone. You can still read the steps and try the metronome, and the sample file that comes with the starter code stands in for your data until you record.';
    }

    makePlan();
    renderSizes();
    renderPlan();
    renderSummary();
    lockControls(false);
    drawTrace();

    // For checking from the console or a test.
    window.a10Task = { S, csvText, labelOf, peakOf };
})();
