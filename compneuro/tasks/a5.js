/*
 * A5 task: record a few seconds of your voice, look at it, play it back and
 * save it as a 16-bit PCM mono WAV file for the A5 starter code.
 *
 * The microphone is opened only when Record is pressed. Samples are taken as
 * they arrive (an AudioWorklet, or a ScriptProcessorNode where there is no
 * worklet), so nothing is compressed, and they are kept in memory in this page. Nothing is
 * fetched, uploaded or stored; Save WAV hands the file to the browser's own
 * download, on the visitor's device.
 */
(function () {
    'use strict';
    const $ = s => document.querySelector(s);
    const root = $('#a5-task');
    if (!root) return;

    const recBtn = $('#a5-rec'), playBtn = $('#a5-play'), saveBtn = $('#a5-save');
    const nameIn = $('#a5-name'), readout = $('#a5-readout'), msg = $('#a5-msg');
    const waveCv = $('#a5-wave'), zoomCv = $('#a5-zoom');
    const durBtns = Array.from(document.querySelectorAll('#a5-dur button'));
    const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
    const darkMode = window.matchMedia('(prefers-color-scheme: dark)');

    const SEG_S = 0.5;        // the loudest segment the starter code uses, s
    const ZOOM_S = 0.030;     // the zoomed view, s
    const CLIP = 0.999;       // a sample at or above this magnitude counts as clipped, as in the starter

    const S = {
        dur: 4,               // chosen length, s
        x: null,              // the recording, Float32Array in -1 to 1, as saved (after 16-bit rounding)
        fs: 0,                // its sampling rate, Hz (the audio context's)
        micFs: NaN,           // the microphone's own rate, where the browser reports it
        live: null,           // while recording: { buf, n, N }
        ctx: null,            // one AudioContext, made on the first press
        rec: null,            // while recording: the nodes and the stream
        player: null,         // while playing: { src, t0 }
        stats: null
    };

    function say(text, warn) {
        msg.textContent = text || '';
        msg.classList.toggle('warn', !!warn);
    }
    function color(name) {
        return getComputedStyle(document.documentElement).getPropertyValue(name).trim() || '#888';
    }

    // ---- Canvas sizing, sharp on high-density screens.
    function fit(cv) {
        const dpr = window.devicePixelRatio || 1;
        const w = Math.max(1, cv.clientWidth), h = Math.max(1, cv.clientHeight);
        if (cv.width !== Math.round(w * dpr) || cv.height !== Math.round(h * dpr)) {
            cv.width = Math.round(w * dpr);
            cv.height = Math.round(h * dpr);
        }
        const g = cv.getContext('2d');
        g.setTransform(dpr, 0, 0, dpr, 0, 0);
        return { g, w, h };
    }

    // ---- Drawing.
    function drawWave(x, n, fs, seg, playhead) {
        const { g, w, h } = fit(waveCv);
        g.clearRect(0, 0, w, h);
        const ink = color('--ink'), accent = color('--accent'), muted = color('--muted'), line = color('--line');
        const padB = 16, mid = (h - padB) / 2, amp = (h - padB) / 2 - 4;
        const total = S.live ? S.live.N : n;           // while recording, the axis covers the whole length chosen
        g.font = '11px ' + (getComputedStyle(document.body).fontFamily || 'sans-serif');
        g.fillStyle = muted;
        g.strokeStyle = line;
        g.lineWidth = 1;
        g.beginPath(); g.moveTo(0, mid + 0.5); g.lineTo(w, mid + 0.5); g.stroke();
        if (!x || !total) {
            g.textAlign = 'center';
            g.fillText('Press Record to start.', w / 2, mid - 6);
            return;
        }
        // Time ticks every 0.5 or 1 s.
        const secs = total / fs, step = secs > 5 ? 1 : 0.5;
        g.textAlign = 'center';
        for (let t = 0; t <= secs + 1e-9; t += step) {
            const px = t / secs * w;
            g.fillRect(Math.round(px), h - padB, 1, 3);
            const label = (step < 1 ? t.toFixed(1) : t.toFixed(0)) + ' s';
            g.textAlign = t === 0 ? 'left' : (t + step > secs + 1e-9 ? 'right' : 'center');
            g.fillText(label, Math.min(Math.max(px, 0), w), h - 3);
        }
        if (seg) {
            g.fillStyle = accent;
            g.globalAlpha = 0.14;
            g.fillRect(seg[0] / total * w, 0, (seg[1] - seg[0]) / total * w, h - padB);
            g.globalAlpha = 1;
        }
        // Scale so the peak fills the height.
        let peak = 0;
        for (let i = 0; i < n; i++) { const a = Math.abs(x[i]); if (a > peak) peak = a; }
        const k = peak > 0 ? amp / peak : 1;
        g.fillStyle = ink;
        const cols = Math.ceil(w), per = total / w;
        for (let c = 0; c < cols; c++) {
            const i0 = Math.floor(c * per), i1 = Math.min(n, Math.floor((c + 1) * per) + 1);
            if (i0 >= n) break;
            let lo = Infinity, hi = -Infinity;
            for (let i = i0; i < i1; i++) { const v = x[i]; if (v < lo) lo = v; if (v > hi) hi = v; }
            const y0 = mid - hi * k, y1 = mid - lo * k;
            g.fillRect(c, y0, 1, Math.max(1, y1 - y0));
        }
        if (playhead !== undefined && playhead !== null) {
            g.fillStyle = accent;
            g.fillRect(Math.round(playhead / total * w) - 1, 0, 2, h - padB);
        }
    }

    function drawZoom(x, fs, z0) {
        const { g, w, h } = fit(zoomCv);
        g.clearRect(0, 0, w, h);
        const ink = color('--ink'), muted = color('--muted'), line = color('--line');
        const padB = 16, mid = (h - padB) / 2, amp = (h - padB) / 2 - 4;
        g.font = '11px ' + (getComputedStyle(document.body).fontFamily || 'sans-serif');
        g.strokeStyle = line; g.lineWidth = 1;
        g.beginPath(); g.moveTo(0, mid + 0.5); g.lineTo(w, mid + 0.5); g.stroke();
        g.fillStyle = muted;
        if (!x) {
            g.textAlign = 'center';
            g.fillText('The loudest 30 ms will show here.', w / 2, mid - 6);
            return;
        }
        const n = Math.min(Math.round(ZOOM_S * fs), x.length - z0);
        for (let ms = 0; ms <= 30; ms += 5) {
            const px = ms / 30 * w;
            g.fillRect(Math.round(Math.min(px, w - 1)), h - padB, 1, 3);
            g.textAlign = ms === 0 ? 'left' : (ms === 30 ? 'right' : 'center');
            g.fillText(ms + ' ms', px, h - 3);
        }
        let peak = 0;
        for (let i = 0; i < n; i++) peak = Math.max(peak, Math.abs(x[z0 + i]));
        const k = peak > 0 ? amp / peak : 1;
        g.strokeStyle = ink; g.lineWidth = 1.25;
        g.beginPath();
        for (let i = 0; i < n; i++) {
            const px = i / (ZOOM_S * fs) * w, py = mid - x[z0 + i] * k;
            if (i === 0) g.moveTo(px, py); else g.lineTo(px, py);
        }
        g.stroke();
    }

    function redraw() {
        if (S.live) drawWave(S.live.buf, S.live.n, S.fs);
        else if (S.x) {
            const st = S.stats;
            const ph = S.player && !reduceMotion.matches ? Math.min(S.x.length, (S.ctx.currentTime - S.player.t0) * S.fs) : null;
            drawWave(S.x, S.x.length, S.fs, [st.seg0, st.seg0 + st.segN], ph);
            drawZoom(S.x, S.fs, st.z0);
        } else {
            drawWave(null, 0, 1);
            drawZoom(null);
        }
    }

    // ---- Measurements of a finished recording.
    function loudest(x, n, step) {
        // Start of the loudest n samples, searched in steps of `step` samples.
        if (x.length <= n) return 0;
        const c = new Float64Array(x.length + 1);
        for (let i = 0; i < x.length; i++) c[i + 1] = c[i] + x[i] * x[i];
        let best = 0, bestE = -1;
        for (let s = 0; s + n <= x.length; s += step) {
            const e = c[s + n] - c[s];
            if (e > bestE) { bestE = e; best = s; }
        }
        return best;
    }
    function pitch(x, fs, center) {
        // Pitch in Hz from the normalized autocorrelation of 60 ms around `center`,
        // between 70 and 400 Hz; null when there is no clear repeat.
        const half = Math.round(0.030 * fs);
        const a = Math.max(0, center - half), b = Math.min(x.length, center + half);
        const seg = x.subarray(a, b), n = seg.length;
        let mean = 0; for (let i = 0; i < n; i++) mean += seg[i]; mean /= n;
        const y = new Float64Array(n); for (let i = 0; i < n; i++) y[i] = seg[i] - mean;
        const lagMin = Math.floor(fs / 400), lagMax = Math.min(Math.ceil(fs / 70), n - 2);
        const r = new Float64Array(lagMax + 2);
        for (let L = lagMin - 1; L <= lagMax + 1; L++) {
            let s = 0, e0 = 0, e1 = 0;
            for (let i = 0; i + L < n; i++) { s += y[i] * y[i + L]; e0 += y[i] * y[i]; e1 += y[i + L] * y[i + L]; }
            r[L] = e0 > 0 && e1 > 0 ? s / Math.sqrt(e0 * e1) : 0;
        }
        let best = -1, bestR = -Infinity;
        for (let L = lagMin; L <= lagMax; L++) if (r[L] > bestR && r[L] >= r[L - 1] && r[L] >= r[L + 1]) { bestR = r[L]; best = L; }
        if (best < 0 || bestR < 0.4) return null;
        const den = r[best - 1] - 2 * r[best] + r[best + 1];
        const off = den < 0 ? 0.5 * (r[best - 1] - r[best + 1]) / den : 0;
        return fs / (best + off);
    }
    function measure(x, fs) {
        let peak = 0, clipped = 0, ss = 0;
        for (let i = 0; i < x.length; i++) {
            const a = Math.abs(x[i]);
            if (a > peak) peak = a;
            if (a >= CLIP) clipped++;
            ss += x[i] * x[i];
        }
        const segN = Math.min(x.length, Math.round(SEG_S * fs));
        const seg0 = loudest(x, segN, Math.max(1, Math.round(0.010 * fs)));
        const zN = Math.min(x.length, Math.round(ZOOM_S * fs));
        const z0 = loudest(x, zN, Math.max(1, Math.round(0.005 * fs)));
        return {
            peak, rms: Math.sqrt(ss / Math.max(1, x.length)), clipped: clipped / Math.max(1, x.length),
            seg0, segN, z0, f0: peak > 0 ? pitch(x, fs, z0 + (zN >> 1)) : null
        };
    }

    // ---- The WAV file: RIFF, a 16-byte PCM fmt chunk, then 16-bit little-endian samples.
    function to16(x) {
        const out = new Int16Array(x.length);
        for (let i = 0; i < x.length; i++) {
            const v = Math.max(-1, Math.min(1, x[i]));
            out[i] = Math.round(v < 0 ? v * 32768 : v * 32767);
        }
        return out;
    }
    function encodeWav(s16, fs) {
        const n = s16.length, buf = new ArrayBuffer(44 + 2 * n), v = new DataView(buf);
        const str = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
        str(0, 'RIFF'); v.setUint32(4, 36 + 2 * n, true); str(8, 'WAVE');
        str(12, 'fmt '); v.setUint32(16, 16, true);
        v.setUint16(20, 1, true);              // PCM
        v.setUint16(22, 1, true);              // one channel
        v.setUint32(24, fs, true);             // sampling rate
        v.setUint32(28, fs * 2, true);         // bytes per second
        v.setUint16(32, 2, true);              // bytes per sample frame
        v.setUint16(34, 16, true);             // bits per sample
        str(36, 'data'); v.setUint32(40, 2 * n, true);
        for (let i = 0; i < n; i++) v.setInt16(44 + 2 * i, s16[i], true);
        return buf;
    }

    // ---- Recording.
    const AC = window.AudioContext || window.webkitAudioContext;
    // The tap that hands the microphone's samples to this page, run on the audio
    // thread. It is made from this text in memory; nothing is fetched.
    const TAP_CODE = `
class A5Tap extends AudioWorkletProcessor {
    constructor() {
        super();
        this.buf = new Float32Array(2048);
        this.n = 0;
        this.on = true;
        this.port.onmessage = () => { this.on = false; };
    }
    process(inputs) {
        const ch = inputs[0] && inputs[0][0];
        if (this.on && ch) {
            let i = 0;
            while (i < ch.length) {
                const m = Math.min(ch.length - i, this.buf.length - this.n);
                this.buf.set(ch.subarray(i, i + m), this.n);
                this.n += m; i += m;
                if (this.n === this.buf.length) { this.port.postMessage(this.buf.slice(0)); this.n = 0; }
            }
        }
        return this.on;
    }
}
registerProcessor('a5-tap', A5Tap);
`;
    const canRecord = !!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia && AC);
    if (!canRecord) {
        recBtn.disabled = true;
        say(window.isSecureContext === false
            ? 'Recording needs a secure page: open this page over https (or from localhost). Any other recorder that saves WAV works with the starter code too.'
            : 'This browser cannot record from a microphone. Any other recorder that saves WAV works with the starter code too.', true);
    }

    function setDur(v) {
        S.dur = v;
        durBtns.forEach(b => b.setAttribute('aria-pressed', String(+b.dataset.value === v)));
    }
    durBtns.forEach(b => b.addEventListener('click', () => setDur(+b.dataset.value)));

    function busy(on) {
        durBtns.forEach(b => { b.disabled = on; });
        playBtn.disabled = on || !S.x;
        saveBtn.disabled = on || !S.x;
    }

    async function startRecording() {
        stopPlaying();
        // Make and resume the audio context inside the press, which phones require.
        if (!S.ctx) S.ctx = new AC();
        const resumed = S.ctx.resume ? S.ctx.resume() : Promise.resolve();
        recBtn.disabled = true;
        busy(true);
        say('Asking for the microphone...');
        let stream;
        try {
            stream = await navigator.mediaDevices.getUserMedia({
                audio: { channelCount: 1, echoCancellation: false, noiseSuppression: false, autoGainControl: false }
            });
            await resumed;
        } catch (err) {
            // If the microphone was granted but the audio could not start,
            // let go of it so the browser's microphone light goes off.
            if (stream) stream.getTracks().forEach(t => t.stop());
            recBtn.disabled = false;
            busy(false);
            const name = err && err.name;
            if (name === 'NotAllowedError' || name === 'SecurityError' || name === 'PermissionDeniedError') {
                say('The microphone was not allowed, so nothing was recorded. To record, allow the microphone for this page in the browser (often an icon in the address bar) and press Record again.', true);
            } else if (name === 'NotFoundError' || name === 'OverconstrainedError' || name === 'DevicesNotFoundError') {
                say('No microphone was found. Plug one in, or use a phone, and press Record again.', true);
            } else if (name === 'NotReadableError' || name === 'TrackStartError') {
                say('The microphone could not be opened; another app may be using it. Close it and press Record again.', true);
            } else {
                say('The recording could not start in this browser' + (err && err.message ? ' (' + String(err.message).replace(/\.\s*$/, '') + ')' : '') + '.', true);
            }
            return;
        }
        const ctx = S.ctx;
        let src = null, mute = null, tap = null, kind = 'script';
        try {
            S.fs = ctx.sampleRate;
            // The page records at the audio context's rate; a slower microphone
            // (a Bluetooth headset, say) is resampled up to it, so ask the track.
            let micFs = NaN;
            try { const st = stream.getAudioTracks()[0].getSettings(); micFs = Number(st && st.sampleRate); } catch (e) { /* not reported */ }
            S.micFs = Number.isFinite(micFs) && micFs > 0 ? micFs : NaN;
            const N = Math.round(S.dur * S.fs);
            S.live = { buf: new Float32Array(N), n: 0, N };
            src = ctx.createMediaStreamSource(stream);
            mute = ctx.createGain();
            mute.gain.value = 0;                       // the tap must reach the output to run; this keeps it silent
            if (ctx.audioWorklet && window.AudioWorkletNode) {
                try {
                    if (!S.workletReady) {
                        const url = URL.createObjectURL(new Blob([TAP_CODE], { type: 'application/javascript' }));
                        try { await ctx.audioWorklet.addModule(url); } finally { URL.revokeObjectURL(url); }
                        S.workletReady = true;
                    }
                    tap = new AudioWorkletNode(ctx, 'a5-tap', { numberOfInputs: 1, numberOfOutputs: 1, outputChannelCount: [1] });
                    tap.port.onmessage = ev => onChunk(ev.data);
                    kind = 'worklet';
                } catch (e) {
                    tap = null;                        // fall back to the older ScriptProcessorNode
                }
            }
            if (!tap) {
                tap = ctx.createScriptProcessor(4096, 1, 1);
                tap.onaudioprocess = ev => onChunk(ev.inputBuffer.getChannelData(0));
            }
            src.connect(tap); tap.connect(mute); mute.connect(ctx.destination);
            S.rec = { stream, src, tap, mute, kind };
        } catch (err) {
            // Setting up the recording failed after the microphone was granted
            // (Firefox, for one, refuses a microphone whose sample rate differs
            // from the page's audio). Undo it all and let go of the microphone.
            if (tap) { tap.onaudioprocess = null; if (tap.port) tap.port.onmessage = null; }
            [src, tap, mute].forEach(nd => { if (nd) { try { nd.disconnect(); } catch (e) { /* not connected */ } } });
            stream.getTracks().forEach(t => t.stop());
            S.rec = null;
            S.live = null;
            recBtn.disabled = false;
            busy(false);
            say('The recording could not start in this browser' + (err && err.message ? ' (' + String(err.message).replace(/\.\s*$/, '') + ')' : '') +
                '. The microphone has been released. Try another browser, or record with any other app that saves WAV; the starter code reads that too.', true);
            return;
        }
        // If the microphone goes away mid-recording (unplugged, or taken by
        // another app), keep what arrived rather than wait forever.
        stream.getAudioTracks().forEach(t => t.addEventListener('ended', () => {
            if (S.rec && S.rec.stream === stream) finishRecording();
        }));
        recBtn.disabled = false;
        recBtn.textContent = 'Stop (' + S.dur.toFixed(1) + ' s left)';
        recBtn.setAttribute('aria-pressed', 'true');
        say('Recording. Say a steady "ah" until the time runs out, or press Stop.');
    }

    function onChunk(d) {
        const L = S.live;
        if (!L || !S.rec) return;
        const m = Math.min(d.length, L.N - L.n);
        L.buf.set(m === d.length ? d : d.subarray(0, m), L.n);
        L.n += m;
        recBtn.textContent = 'Stop (' + ((L.N - L.n) / S.fs).toFixed(1) + ' s left)';
        drawWave(L.buf, L.n, S.fs);
        if (L.n >= L.N) finishRecording();
    }

    function finishRecording() {
        const R = S.rec, L = S.live;
        if (!R || !L) return;
        if (R.kind === 'worklet') { R.tap.port.onmessage = null; R.tap.port.postMessage('stop'); }
        else R.tap.onaudioprocess = null;
        try { R.src.disconnect(); R.tap.disconnect(); R.mute.disconnect(); } catch (e) { /* already disconnected */ }
        R.stream.getTracks().forEach(t => t.stop());
        S.rec = null;
        S.live = null;
        recBtn.textContent = 'Record again';
        recBtn.setAttribute('aria-pressed', 'false');
        busy(false);
        if (L.n < Math.round(0.25 * S.fs)) {
            S.x = null; S.stats = null;
            busy(false);
            redraw();
            readout.textContent = 'Nothing recorded yet.';
            say('That was too short to use (under a quarter of a second). Press Record and let it run.', true);
            return;
        }
        // Keep what will be saved: the samples rounded to 16 bits.
        const s16 = to16(L.buf.subarray(0, L.n));
        const x = new Float32Array(s16.length);
        for (let i = 0; i < s16.length; i++) x[i] = s16[i] / 32768;
        S.x = x;
        S.s16 = s16;
        S.stats = measure(x, S.fs);
        busy(false);
        report();
        redraw();
    }

    function report() {
        const st = S.stats, fs = S.fs, x = S.x;
        const db = st.peak > 0 ? (20 * Math.log10(st.peak)).toFixed(1) + ' dBFS' : 'silent';
        readout.textContent = (x.length / fs).toFixed(2) + ' s at ' + fs + ' Hz, 16-bit mono. Peak ' + st.peak.toFixed(2) +
            ' of full scale (' + db + '), ' + (100 * st.clipped).toFixed(2) + ' % of samples clipped. ' +
            (st.f0 ? 'Pitch in the loudest part about ' + Math.round(st.f0) + ' Hz.' : 'No clear pitch in the loudest part.');
        waveCv.setAttribute('aria-label', 'The waveform of a ' + (x.length / fs).toFixed(1) + ' second recording, with the loudest half second, from ' +
            (st.seg0 / fs).toFixed(2) + ' s, shaded.');
        zoomCv.setAttribute('aria-label', 'The loudest 30 milliseconds of the recording, from ' + (st.z0 / fs).toFixed(3) + ' s.' +
            (st.f0 ? ' It repeats about every ' + (1000 / st.f0).toFixed(1) + ' ms.' : ''));
        const notes = [];
        let warn = false;
        if (st.peak === 0) { notes.push('The recording is silent: check that the right microphone is chosen and not muted.'); warn = true; }
        else {
            if (st.clipped > 1e-4) { notes.push('Some of it is clipped (flattened at full scale). Record again a little further from the microphone or a little more quietly.'); warn = true; }
            if (st.peak < 0.05) { notes.push('It is very quiet, so the microphone\'s own noise will matter. Record again a little closer.'); warn = true; }
            const mic = Number.isFinite(S.micFs) ? Math.min(S.micFs, fs) : fs;
            if (mic < 22050) { notes.push('The microphone records at only ' + mic + ' Hz, which is common for Bluetooth headsets, so the file has nothing above ' + Math.round(mic / 2) + ' Hz even though it is saved at ' + fs + ' Hz. The built-in microphone usually gives 44.1 or 48 kHz.'); warn = true; }
        }
        if (!warn) notes.push('Recorded. Play it back, then Save WAV. Nothing has left your device.');
        say(notes.join(' '), warn);
    }

    recBtn.addEventListener('click', () => {
        if (S.rec) finishRecording();
        else startRecording();
    });

    // ---- Playback of exactly what will be saved.
    let raf = 0;
    function stopPlaying() {
        if (!S.player) return;
        const p = S.player;
        S.player = null;
        p.src.onended = null;
        try { p.src.stop(); } catch (e) { /* already stopped */ }
        cancelAnimationFrame(raf);
        playBtn.textContent = 'Play';
        playBtn.setAttribute('aria-pressed', 'false');
        redraw();
    }
    playBtn.addEventListener('click', () => {
        if (S.player) { stopPlaying(); return; }
        if (!S.x) return;
        if (!S.ctx) S.ctx = new AC();
        if (S.ctx.resume) S.ctx.resume();
        const b = S.ctx.createBuffer(1, S.x.length, S.fs);
        b.getChannelData(0).set(S.x);
        const src = S.ctx.createBufferSource();
        src.buffer = b;
        src.connect(S.ctx.destination);
        src.onended = () => { if (S.player && S.player.src === src) stopPlaying(); };
        S.player = { src, t0: S.ctx.currentTime };
        src.start();
        playBtn.textContent = 'Stop playing';
        playBtn.setAttribute('aria-pressed', 'true');
        if (!reduceMotion.matches) {
            const tick = () => { if (!S.player) return; redraw(); raf = requestAnimationFrame(tick); };
            raf = requestAnimationFrame(tick);
        }
    });

    // ---- Saving.
    function fileName() {
        let n = (nameIn.value || '').trim().replace(/[\\/:*?"<>|]+/g, '_');
        if (!n) n = 'a5_voice.wav';
        if (!/\.wav$/i.test(n)) n += '.wav';
        return n;
    }
    // The blob URL is kept until the next save, not revoked after a delay:
    // iOS Safari asks "Download?" first and reads the blob only after the tap.
    // The page frees it on unload.
    let blobUrl = '';
    saveBtn.addEventListener('click', () => {
        if (!S.s16) return;
        const blob = new Blob([encodeWav(S.s16, S.fs)], { type: 'audio/wav' });
        if (blobUrl) URL.revokeObjectURL(blobUrl);
        const url = blobUrl = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = fileName();
        document.body.appendChild(a);
        a.click();
        a.remove();
        say('Saved ' + a.download + ' (' + (blob.size / 1024).toFixed(0) + ' KB) to your device, in your browser\'s downloads. Move it into the folder with the starter code.');
    });

    // ---- Keep the pictures right when the page or the colours change.
    let resizeTimer = 0;
    window.addEventListener('resize', () => { clearTimeout(resizeTimer); resizeTimer = setTimeout(redraw, 100); });
    if (darkMode.addEventListener) darkMode.addEventListener('change', redraw);
    redraw();

    // For checking from the console or a test.
    window.A5Task = {
        get samples() { return S.x; },
        get fs() { return S.fs; },
        get stats() { return S.stats ? Object.assign({}, S.stats) : null; },
        encodeWav, to16
    };
})();
