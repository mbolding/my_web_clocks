/*
 * A8 task: where were the flash and the click?
 *
 * Three conditions, shuffled together: a light alone (V), a sound alone (A),
 * and both (VA), the light and the sound half a conflict either side of a
 * random center. The light is a Gaussian blob (blur = its standard deviation
 * in degrees) shown for FLASH_MS; the sound is a burst of white noise sent to
 * the two ears through a ChannelMerger with a DelayNode and a GainNode per
 * ear, carrying Woodworth's interaural time difference and a rough level
 * difference for its angle. The student clicks where the event was.
 *
 * Degrees: x cm from the center of the field is atan(x / D) at viewing
 * distance D, with cm per CSS pixel from the screen width the student enters.
 * Positive is to the right.
 *
 * Timing: the sound is scheduled on the audio clock, and the flash is drawn
 * in the frames expected on screen nearest the moment getOutputTimestamp says
 * the sound leaves the device. A frame drawn in the requestAnimationFrame
 * callback stamped t reaches the screen at about t + one frame, so that is the
 * time compared with the sound. The display's own lag is not seen, so the
 * light may still trail the sound by a few to a few tens of ms. Reaction time
 * runs from the sound's moment to the click's timeStamp.
 *
 * Output: one CSV row per trial, practice as block 0, with the columns the
 * A8 starter code reads: block, condition, blur, visual_deg, audio_deg,
 * response_deg, rt_ms (NaN where there was no light or no sound).
 *
 * Nothing is fetched, sent or stored; the file is made only on Download.
 */
(function () {
    'use strict';
    const $ = id => document.getElementById(id);

    const FLASH_MS = 50, SOUND_MS = 40, RAMP_MS = 2;
    const FIX_MIN = 500, FIX_RANGE = 300, RESPOND_AFTER = 100;
    const HEAD_A = 0.0875, SOUND_C = 343, ILD_MAX_DB = 10;
    const BLOCK = 60, PEAK = 0.85, CARD_CM = 8.56;
    const FEEDBACK_MS = 1600, SHARP_BLUR = 0.3;
    const COLUMNS = ['block', 'condition', 'blur', 'visual_deg', 'audio_deg', 'response_deg', 'rt_ms'];
    const COL = { bg: '#1e2124', line: '#40474c', cross: '#c9ced2', light: '#f2d25c', sound: '#ef8a7a', you: '#5cc8ad', text: '#aab2b7' };

    const field = $('field'), canvas = $('field-canvas'), ctx2 = canvas.getContext('2d');
    const msg = $('msg'), progress = $('progress'), status = $('status');

    // ---- Settings
    const landscape = () => window.innerWidth >= window.innerHeight;
    const screenPx = () => landscape() ? Math.max(screen.width, screen.height) : Math.min(screen.width, screen.height);
    const smallScreen = Math.min(screen.width, screen.height) < 600;
    // Phones: about 7 cm across held upright and 14 cm turned sideways, until the student enters a width.
    let widthEdited = false;
    const phoneWidth = () => { if (smallScreen && !widthEdited) $('screen-cm').value = landscape() ? '14' : '7'; };
    if (smallScreen) { phoneWidth(); $('dist-cm').value = '35'; }
    $('screen-cm').addEventListener('input', () => { widthEdited = true; });
    $('blur-0').nextElementSibling.querySelector('[data-blur]').textContent = String(SHARP_BLUR);

    const num = (id, lo, hi, def) => { const v = parseFloat($(id).value); return isFinite(v) ? Math.min(hi, Math.max(lo, v)) : def; };
    function settings() {
        const blurs = [SHARP_BLUR];
        if ($('blur-1').checked) blurs.push(num('blur-1-deg', 0.5, 20, 3));
        if ($('blur-2').checked) blurs.push(num('blur-2-deg', 0.5, 20, 6));
        const step = +$('conflicts').value;
        return {
            screenCm: num('screen-cm', 4, 300, 30), distCm: num('dist-cm', 15, 300, 57),
            volume: num('volume', 0, 1, 0.35),
            blurs: [...new Set(blurs)],
            nSingle: Math.round(num('n-single', 2, 200, 60)), nConf: Math.round(num('n-conflict', 2, 100, 20)),
            conflicts: [-2 * step, -step, 0, step, 2 * step],
            fullscreen: $('fullscreen').checked,
        };
    }
    let S = settings();

    // ---- Geometry: degrees <-> CSS pixels across the field
    const cmPerPx = () => S.screenCm / screenPx();
    const fieldW = () => field.clientWidth || $('task').clientWidth;
    const fieldH = () => field.clientHeight || 300;
    const degToX = d => fieldW() / 2 + S.distCm * Math.tan(d * Math.PI / 180) / cmPerPx();
    const xToDeg = x => Math.atan((x - fieldW() / 2) * cmPerPx() / S.distCm) * 180 / Math.PI;
    const pxPerDegAt = d => S.distCm * (Math.PI / 180) / Math.cos(d * Math.PI / 180) ** 2 / cmPerPx();
    const halfDeg = w => Math.atan((w / 2) * cmPerPx() / S.distCm) * 180 / Math.PI;
    // Events are centered within +-R deg, so the light and the sound fit with room to spare.
    const rangeFor = h => Math.max(1, Math.min(10, 0.6 * h - Math.max(...S.conflicts) / 2));

    // ---- Setup text
    function updateSetup() {
        S = settings();
        const card = CARD_CM / cmPerPx();
        $('card-box').style.width = card.toFixed(1) + 'px';
        const full = halfDeg(screenPx());
        $('geom-text').textContent = `At this width and distance 1° is about ${pxPerDegAt(0).toFixed(0)} pixels at the center, and the whole screen spans about ±${full.toFixed(0)}°.`;
        const counts = { V: S.nSingle * S.blurs.length, A: S.nSingle, VA: S.nConf * S.conflicts.length * S.blurs.length };
        const total = counts.V + counts.A + counts.VA;
        const blocks = Math.max(1, Math.round(total / BLOCK));
        const w = S.fullscreen && field.requestFullscreen ? screenPx() : Math.min(window.innerWidth - 32, 1024);
        const h = halfDeg(w), R = rangeFor(h);
        const minutes = Math.round(total * 2.7 / 60);
        const rests = blocks === 1 ? 'no rests' : blocks === 2 ? 'one rest' : `${blocks - 1} rests`;
        let text = `The main run: ${total} trials (${counts.V} light alone, ${counts.A} sound alone, ${counts.VA} both), about ${minutes < 2 ? 'a minute' : minutes + ' minutes'}, with ${rests}. `;
        text += `The field spans about ±${h.toFixed(1)}°, and events are centered within ±${R.toFixed(1)}°.`;
        if (h < 8) text += ' That is narrow: use a wider screen, run full screen, or turn a phone sideways.';
        $('plan').textContent = text;
    }
    $('form').addEventListener('input', updateSetup);
    $('form').addEventListener('change', updateSetup);
    window.addEventListener('resize', () => { phoneWidth(); updateSetup(); sizeCanvas(); });

    // ---- Audio
    let actx = null, master = null, latencyMs = null;
    async function ensureAudio() {
        if (!actx) {
            // In Safari 16.4+ this lets the clicks play with the silent switch on.
            try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) { /* not supported */ }
            const AC = window.AudioContext || window.webkitAudioContext;
            actx = new AC({ latencyHint: 'interactive' });
            master = actx.createGain();
            master.connect(actx.destination);
        }
        if (actx.state === 'suspended') await actx.resume();
        master.gain.value = S.volume;
        latencyMs = ((actx.outputLatency || 0) + (actx.baseLatency || 0)) * 1000;
        return actx;
    }
    $('volume').addEventListener('input', () => { if (master) master.gain.value = num('volume', 0, 1, 0.35); });

    // Woodworth's ITD and a level difference that grows to ILD_MAX_DB at 90 deg.
    // Positive angles are to the right, so the left ear hears them later and quieter.
    function soundAt(deg, when) {
        const sr = actx.sampleRate, n = Math.round(sr * SOUND_MS / 1000), nr = Math.round(sr * RAMP_MS / 1000);
        const buf = actx.createBuffer(1, n, sr), d = buf.getChannelData(0);
        for (let i = 0; i < n; i++) {
            const edge = Math.min(i, n - 1 - i);
            const ramp = edge < nr ? 0.5 - 0.5 * Math.cos(Math.PI * edge / nr) : 1;
            d[i] = (2 * Math.random() - 1) * ramp * 0.8;
        }
        const th = deg * Math.PI / 180;
        const itd = HEAD_A / SOUND_C * (th + Math.sin(th)), ild = ILD_MAX_DB * Math.sin(th);
        const src = actx.createBufferSource();
        src.buffer = buf;
        const merger = actx.createChannelMerger(2);
        const ear = (gainDb, delay, ch) => {
            const g = actx.createGain(), dl = actx.createDelay(0.01);
            g.gain.value = Math.pow(10, gainDb / 20);
            dl.delayTime.value = delay;
            src.connect(g).connect(dl).connect(merger, 0, ch);
        };
        ear(-ild / 2, Math.max(0, itd), 0);     // left
        ear(ild / 2, Math.max(0, -itd), 1);     // right
        merger.connect(master);
        src.start(when);
        return src;
    }
    // When a moment on the audio clock reaches the headphones, on the performance.now() clock.
    function audioToPerf(t) {
        const ts = actx.getOutputTimestamp ? actx.getOutputTimestamp() : null;
        if (ts && ts.performanceTime > 0) return ts.performanceTime + (t - ts.contextTime) * 1000;
        return performance.now() + (t - actx.currentTime) * 1000 + (latencyMs || 0);
    }

    $('test-sound').addEventListener('click', async () => {
        await ensureAudio();
        const t0 = actx.currentTime + 0.15;
        [-60, 0, 60].forEach((d, i) => soundAt(d, t0 + 0.6 * i));
        $('sound-text').textContent = `Three clicks: far left, middle, far right. If they go right to left, turn your headphones round. If you hear nothing on an iPhone or iPad, turn the silent switch off. Your browser reports an audio output delay of ${latencyMs.toFixed(0)} ms${latencyMs > 60 ? ', which is long: Bluetooth headphones may put the click well after the flash' : ''}.`;
    });

    // ---- Trials
    const shuffle = a => { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
    function mainTrials() {
        const t = [];
        for (const b of S.blurs) {
            for (let i = 0; i < S.nSingle; i++) t.push({ cond: 'V', blur: b });
            for (const c of S.conflicts) for (let i = 0; i < S.nConf; i++) t.push({ cond: 'VA', blur: b, conf: c });
        }
        for (let i = 0; i < S.nSingle; i++) t.push({ cond: 'A' });
        shuffle(t);
        const nb = Math.max(1, Math.round(t.length / BLOCK)), size = Math.ceil(t.length / nb);
        t.forEach((x, i) => { x.block = Math.floor(i / size) + 1; });
        return t;
    }
    function practiceTrials() {
        const big = Math.max(...S.conflicts), small = S.conflicts[3];
        const b = i => S.blurs[i % S.blurs.length];
        return [
            { cond: 'V', blur: b(0) }, { cond: 'A' }, { cond: 'VA', blur: b(0), conf: big }, { cond: 'VA', blur: b(1), conf: -big },
            { cond: 'V', blur: b(1) }, { cond: 'A' }, { cond: 'VA', blur: b(2), conf: small }, { cond: 'VA', blur: b(0), conf: -small },
        ].map(x => ({ ...x, block: 0 }));
    }
    // Positions are drawn when a trial starts, from the range that fits the field then.
    function place(tr) {
        const R = rangeFor(halfDeg(fieldW()));
        const c = (2 * Math.random() - 1) * R;
        tr.sv = tr.cond === 'A' ? NaN : (tr.cond === 'VA' ? c + tr.conf / 2 : c);
        tr.sa = tr.cond === 'V' ? NaN : (tr.cond === 'VA' ? c - tr.conf / 2 : c);
    }

    // ---- State
    let state = 'setup', list = [], idx = 0, practice = false, cur = null, rows = [], downloaded = true;
    let marker = null, kbMarker = 0, feedback = null, frameMs = 16.7, lastFrame = 0, raf = 0, wantFullscreen = false;
    const say = t => { status.textContent = t; };
    const isRunning = () => ['ready', 'fix', 'respond', 'feedback'].includes(state);

    function sizeCanvas() {
        const dpr = window.devicePixelRatio || 1, w = fieldW(), h = fieldH();
        canvas.width = Math.round(w * dpr);
        canvas.height = Math.round(h * dpr);
        ctx2.setTransform(dpr, 0, 0, dpr, 0, 0);
        if (state !== 'setup' && state !== 'done') loop();
    }
    if ('ResizeObserver' in window) new ResizeObserver(() => sizeCanvas()).observe(field);

    const lineY = () => Math.round(fieldH() * 0.55) + 0.5;
    const crossY = () => lineY() - Math.min(44, fieldH() * 0.12);

    function setMsg(html, top) { msg.innerHTML = html; msg.classList.toggle('top', !!top); }
    function showProgress() {
        progress.textContent = practice ? `practice ${Math.min(idx + 1, list.length)}/${list.length}` : `trial ${Math.min(idx + 1, list.length)}/${list.length}`;
    }

    function goReady() {
        state = 'ready';
        cur = null; marker = null; feedback = null;
        field.classList.remove('hide-cursor', 'respond');
        showProgress();
        const first = idx === 0;
        setMsg(first ? (practice ? 'Practice. Click or tap the cross, or press Space, to start each trial. Keep your eyes on the cross until the event.' : 'Main run. Click or tap the cross, or press Space, to start each trial.') : '');
        say(`${practice ? 'Practice trial' : 'Trial'} ${idx + 1} of ${list.length}. Ready.`);
    }

    async function startTrial() {
        if (state !== 'ready') return;
        const tr = list[idx];
        place(tr);
        setMsg('');
        state = 'fix';
        field.classList.add('hide-cursor');
        const fix = FIX_MIN + Math.random() * FIX_RANGE;
        let onset, src = null;
        if (tr.cond !== 'V') {
            try { await ensureAudio(); } catch (e) {
                // No Web Audio, or the browser refused to start it: stop rather than hang with the cursor hidden.
                state = 'paused';
                field.classList.remove('hide-cursor');
                setMsg(`<p>This browser would not play sound, so the trials with a sound cannot run. Allow the page to play audio, or try another browser.</p>
                    <button type="button" class="btn primary" data-act="continue">Try again</button>
                    <button type="button" class="btn" data-act="stop">Stop and save what you have</button>`, true);
                say('Sound is not available.');
                loop();
                return;
            }
            const when = actx.currentTime + fix / 1000;
            if (state !== 'fix') return;      // paused while the audio woke up
            src = soundAt(tr.sa, when);
            onset = audioToPerf(when);
        } else {
            onset = performance.now() + fix;
        }
        cur = { tr, onset, src, flashOn: null, flashOff: null };
        kbMarker = 0;
        loop();
    }

    function respond(deg, timeStamp) {
        if (state !== 'respond' || !cur) return;
        const tr = cur.tr;
        rows.push({
            block: tr.block, condition: tr.cond, blur: tr.cond === 'A' ? NaN : tr.blur,
            visual_deg: tr.sv, audio_deg: tr.sa, response_deg: deg, rt_ms: timeStamp - cur.onset,
        });
        downloaded = false;
        idx++;
        if (practice) {
            feedback = { tr, deg, until: performance.now() + FEEDBACK_MS };
            state = 'feedback';
            field.classList.remove('respond');
            say(`Light ${isNaN(tr.sv) ? 'none' : tr.sv.toFixed(1) + ' degrees'}, sound ${isNaN(tr.sa) ? 'none' : tr.sa.toFixed(1) + ' degrees'}, you ${deg.toFixed(1)} degrees.`);
            loop();
            return;
        }
        afterTrial();
    }

    function afterTrial() {
        if (idx >= list.length) {
            if (practice) { practiceDone(); return; }
            finish();
            return;
        }
        if (!practice && list[idx].block !== list[idx - 1].block) { takeBreak(); return; }
        goReady();
        loop();
    }

    function practiceDone() {
        state = 'break';
        field.classList.remove('hide-cursor', 'respond');
        const main = mainTrials();
        setMsg(`<p>Practice done. The main run has ${main.length} trials and gives no feedback. It stops for a rest about every ${BLOCK} trials.</p>
            <button type="button" class="btn primary" data-act="main">Start the main run</button>
            <button type="button" class="btn" data-act="practice">Practice again</button>`, true);
        pending = main;
        say('Practice done. Start the main run when ready.');
        msg.querySelector('[data-act="main"]').focus();
        loop();
    }
    let pending = null;

    function takeBreak() {
        state = 'break';
        field.classList.remove('hide-cursor', 'respond');
        const blocks = list[list.length - 1].block, done = list[idx - 1].block;
        setMsg(`<p>Rest. Block ${done} of ${blocks} done, ${list.length - idx} trials to go. Look away from the screen for a moment.</p>
            <button type="button" class="btn primary" data-act="continue">Continue</button>
            <button type="button" class="btn" data-act="download">Download what you have</button>`, true);
        say(`Rest. Block ${done} of ${blocks} done.`);
        msg.querySelector('[data-act="continue"]').focus();
        loop();
    }

    function pause() {
        if (!isRunning()) return;
        if (cur && cur.src) { try { cur.src.stop(); } catch (e) { /* already stopped */ } }
        // A trial under way (fix or respond) is run again; in feedback the answer is already saved.
        const note = state === 'fix' || state === 'respond' ? ' The trial that was under way will be run again.'
            : state === 'feedback' ? ' Your last answer was saved.' : '';
        cur = null; feedback = null; marker = null;
        state = 'paused';
        field.classList.remove('hide-cursor', 'respond');
        setMsg(`<p>Paused.${note}</p>
            <button type="button" class="btn primary" data-act="continue">Continue</button>
            <button type="button" class="btn" data-act="stop">Stop and save what you have</button>`, true);
        say('Paused.' + note);
        const b = msg.querySelector('[data-act="continue"]');
        if (b) b.focus();
        loop();
    }

    async function resume() {
        if (wantFullscreen && !document.fullscreenElement && field.requestFullscreen) {
            try { await field.requestFullscreen(); } catch (e) { /* not allowed here */ }
        }
        field.focus();
        if (idx >= list.length) { if (practice) practiceDone(); else finish(); return; }
        goReady();
        loop();
    }

    async function begin(withPractice) {
        updateSetup();
        S = settings();
        wantFullscreen = S.fullscreen;
        rows = []; downloaded = true;
        $('setup').hidden = true; $('done').hidden = true; $('run').hidden = false;
        try { await ensureAudio(); } catch (e) { /* startTrial says so if a trial with a sound cannot play it */ }
        if (wantFullscreen && field.requestFullscreen) {
            try { await field.requestFullscreen(); } catch (e) { /* stay in the page */ }
        }
        sizeCanvas();
        field.focus();
        if (withPractice) { practice = true; list = practiceTrials(); }
        else { practice = false; list = mainTrials(); }
        idx = 0;
        goReady();
        loop();
    }
    $('start-practice').addEventListener('click', () => begin(true));
    $('start-main').addEventListener('click', () => begin(false));

    function startMain() {
        practice = false; list = pending || mainTrials(); pending = null; idx = 0;
        field.focus();
        goReady(); loop();
    }
    function startPracticeAgain() {
        practice = true; list = practiceTrials(); idx = 0;
        field.focus();
        goReady(); loop();
    }

    function finish() {
        state = 'done';
        cur = null;
        if (document.fullscreenElement && document.exitFullscreen) document.exitFullscreen().catch(() => {});
        $('run').hidden = true; $('done').hidden = false;
        const main = rows.filter(r => r.block > 0);
        const n = c => main.filter(r => r.condition === c).length;
        $('done-text').textContent = rows.length
            ? `You did ${main.length} main trials (${n('V')} light alone, ${n('A')} sound alone, ${n('VA')} both) and ${rows.length - main.length} practice trials. Download the file and save it as a8_localization.csv beside the starter code.`
            : 'No trials were saved.';
        $('setup-note').textContent = `For your report: screen width ${S.screenCm} cm, viewing distance ${S.distCm} cm, about ${pxPerDegAt(0).toFixed(0)} pixels per degree at the center; light blurs ${S.blurs.join(', ')}°; conflicts ${S.conflicts.join(', ')}°; audio output delay reported by the browser ${latencyMs == null ? 'not known' : latencyMs.toFixed(0) + ' ms'}.`;
        $('download').disabled = !rows.length;
        say('Done. Download your file.');
        $('download').focus();
    }

    // ---- The file
    function csv() {
        const lines = [COLUMNS.join(',')];
        for (const r of rows) {
            lines.push([
                r.block, r.condition, isNaN(r.blur) ? 'NaN' : String(+r.blur),
                isNaN(r.visual_deg) ? 'NaN' : r.visual_deg.toFixed(2), isNaN(r.audio_deg) ? 'NaN' : r.audio_deg.toFixed(2),
                r.response_deg.toFixed(2), Math.round(r.rt_ms),
            ].join(','));
        }
        return lines.join('\n') + '\n';
    }
    // The blob URL is kept until the next download, not revoked after a short
    // delay: iOS Safari asks "Download?" first and reads the blob only after
    // the tap, so revoking it early loses the file. The page frees it on unload.
    let blobUrl = '';
    function download() {
        if (blobUrl) URL.revokeObjectURL(blobUrl);
        const url = blobUrl = URL.createObjectURL(new Blob([csv()], { type: 'text/csv' }));
        const a = document.createElement('a');
        a.href = url; a.download = 'a8_localization.csv';
        document.body.appendChild(a); a.click(); a.remove();
        downloaded = true;
    }
    $('download').addEventListener('click', download);
    $('again').addEventListener('click', () => {
        if (!downloaded && rows.length && !window.confirm('Your trials have not been downloaded. Set up a new run anyway?')) return;
        rows = []; downloaded = true; state = 'setup';
        $('done').hidden = true; $('run').hidden = true; $('setup').hidden = false;
        updateSetup();
    });
    window.addEventListener('beforeunload', e => { if (!downloaded && rows.length) { e.preventDefault(); e.returnValue = ''; } });

    // ---- Input
    msg.addEventListener('click', e => {
        const b = e.target.closest('button[data-act]');
        if (!b) return;
        const act = b.dataset.act;
        if (act === 'continue') resume();
        else if (act === 'download') download();
        else if (act === 'stop') finish();
        else if (act === 'main') startMain();
        else if (act === 'practice') startPracticeAgain();
    });
    field.addEventListener('pointermove', e => {
        if (state !== 'respond' || e.pointerType !== 'mouse') return;
        marker = xToDeg(e.offsetX);
    });
    field.addEventListener('pointerleave', () => { if (state === 'respond') marker = null; });
    field.addEventListener('pointerdown', e => {
        if (e.target.closest('button')) return;
        if (state === 'ready') {
            // A mouse must come back to the cross, so the pointer starts every trial in the same place.
            const near = Math.hypot(e.offsetX - fieldW() / 2, e.offsetY - crossY()) < 40;
            if (e.pointerType !== 'mouse' || near) { e.preventDefault(); startTrial(); }
            else setMsg('Click on the cross to start the trial.');
        } else if (state === 'respond') {
            e.preventDefault();
            respond(xToDeg(e.offsetX), e.timeStamp);
        }
    });
    // On the document, so the keys still work after a click outside the field
    // moves the focus off it; a focused button or form control keeps its own keys.
    document.addEventListener('keydown', e => {
        if (state === 'setup' || state === 'done') return;
        if (e.key === 'Escape') { pause(); return; }
        const t = e.target;
        if (t !== field && t !== document.body && t !== document.documentElement) return;
        if (state === 'ready' && (e.key === ' ' || e.key === 'Enter')) { e.preventDefault(); startTrial(); }
        else if (state === 'respond') {
            const lim = halfDeg(fieldW());
            if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
                e.preventDefault();
                const step = e.shiftKey ? 2 : 0.5;
                kbMarker = Math.max(-lim, Math.min(lim, (marker == null ? kbMarker : marker) + (e.key === 'ArrowLeft' ? -step : step)));
                marker = kbMarker;
                say(`${marker.toFixed(1)} degrees`);
            } else if (e.key === 'Enter' || e.key === ' ') {
                e.preventDefault();
                // With no marker on the line yet, show it at the center first, so an
                // answer is never recorded at a place the student did not see.
                if (marker == null) { marker = kbMarker; say(`Marker at ${marker.toFixed(1)} degrees. Move it with Left and Right, then press Enter.`); return; }
                respond(marker, e.timeStamp);
            }
        } else if ((state === 'break' || state === 'paused') && (e.key === 'Enter' || e.key === ' ')) {
            e.preventDefault();
            const b = msg.querySelector('.btn.primary');
            if (b) b.click();
        }
    });
    $('pause').addEventListener('click', pause);
    document.addEventListener('fullscreenchange', () => { sizeCanvas(); if (!document.fullscreenElement && isRunning()) pause(); });
    document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });

    // ---- Drawing
    function blob(x, y, sigmaPx) {
        const r = 3 * sigmaPx, g = ctx2.createRadialGradient(x, y, 0, x, y, r);
        for (let i = 0; i <= 12; i++) {
            const u = i / 12, a = PEAK * Math.exp(-0.5 * (3 * u) ** 2);
            g.addColorStop(u, `rgba(255,255,255,${a.toFixed(4)})`);
        }
        ctx2.fillStyle = g;
        ctx2.beginPath(); ctx2.arc(x, y, r, 0, 2 * Math.PI); ctx2.fill();
    }
    function draw(t) {
        const w = fieldW(), h = fieldH(), y = lineY(), cx = w / 2, cy = crossY();
        ctx2.fillStyle = COL.bg; ctx2.fillRect(0, 0, w, h);
        ctx2.strokeStyle = COL.line; ctx2.lineWidth = 1;
        ctx2.beginPath(); ctx2.moveTo(0, y); ctx2.lineTo(w, y); ctx2.stroke();
        if (state === 'ready' || state === 'fix' || state === 'respond') {
            ctx2.strokeStyle = COL.cross; ctx2.lineWidth = 2;
            ctx2.beginPath(); ctx2.moveTo(cx - 9, cy); ctx2.lineTo(cx + 9, cy); ctx2.moveTo(cx, cy - 9); ctx2.lineTo(cx, cy + 9); ctx2.stroke();
        }
        if (state === 'fix' && cur) {
            // This frame reaches the screen about one frame after its time stamp t.
            const tr = cur.tr, half = frameMs / 2, shown = t + frameMs;
            if (tr.cond !== 'A' && shown >= cur.onset - half && shown < cur.onset + FLASH_MS - half) {
                if (cur.flashOn == null) cur.flashOn = shown;
                blob(degToX(tr.sv), y, tr.blur * pxPerDegAt(tr.sv));
            } else if (cur.flashOn != null && cur.flashOff == null) cur.flashOff = shown;
            if (t >= cur.onset + Math.max(FLASH_MS, SOUND_MS) + RESPOND_AFTER) {
                state = 'respond';
                field.classList.remove('hide-cursor');
                field.classList.add('respond');
                say('Where was it? Click the line, or use the arrow keys and Enter.');
            }
        }
        if (state === 'respond' && marker != null) tick(degToX(marker), y, COL.you, 14);
        if (state === 'feedback' && feedback) {
            const f = feedback;
            ctx2.font = '13px system-ui, sans-serif'; ctx2.textAlign = 'center';
            if (!isNaN(f.tr.sv)) {
                ctx2.fillStyle = COL.light; ctx2.beginPath(); ctx2.arc(degToX(f.tr.sv), y, 5, 0, 2 * Math.PI); ctx2.fill();
                ctx2.textBaseline = 'bottom'; ctx2.fillText('light', degToX(f.tr.sv), y - 10);
            }
            if (!isNaN(f.tr.sa)) {
                const x = degToX(f.tr.sa);
                ctx2.fillStyle = COL.sound; ctx2.beginPath(); ctx2.moveTo(x, y + 4); ctx2.lineTo(x - 6, y + 14); ctx2.lineTo(x + 6, y + 14); ctx2.closePath(); ctx2.fill();
                ctx2.textBaseline = 'top'; ctx2.fillText('sound', x, y + 17);
            }
            tick(degToX(f.deg), y, COL.you, 12);
            ctx2.fillStyle = COL.you; ctx2.textBaseline = 'top'; ctx2.fillText('you', degToX(f.deg), y + 34);
            if (t >= f.until) { feedback = null; afterTrial(); }
        }
    }
    function tick(x, y, col, len) {
        ctx2.strokeStyle = col; ctx2.lineWidth = 2;
        ctx2.beginPath(); ctx2.moveTo(x, y - len); ctx2.lineTo(x, y + len); ctx2.stroke();
    }
    function loop() { if (!raf) raf = requestAnimationFrame(frame); }
    function frame(t) {
        raf = 0;
        if (lastFrame) { const d = t - lastFrame; if (d > 4 && d < 50) frameMs = 0.9 * frameMs + 0.1 * d; }
        lastFrame = t;
        if (state === 'setup' || state === 'done') { lastFrame = 0; return; }
        draw(t);
        // Keep drawing while something can change on screen; otherwise one frame stays.
        if (state === 'fix' || state === 'respond' || state === 'feedback') loop();
        else lastFrame = 0;
    }

    updateSetup();
    sizeCanvas();

    // For checking from the console or a test.
    window.a8Task = {
        get state() { return state; }, get rows() { return rows; }, get list() { return list; }, get idx() { return idx; },
        get trial() { return cur && cur.tr; }, get flash() { return cur && { on: cur.flashOn, off: cur.flashOff, onset: cur.onset }; },
        degToX, xToDeg, csv, settings: () => S,
    };
})();
