/*
 * The home page figure: a leaky integrate-and-fire neuron driven by a noisy
 * current, run 20 times.
 *
 *   tau dV/dt = -(V - E_L) + I(t)  + a little private (intrinsic) noise
 *   V reaches threshold -> spike, reset, 2 ms refractory period
 *
 * I(t) is in millivolts (the current times the membrane resistance). It is
 * either constant, the same fluctuating input on every trial ("frozen"), or a
 * new fluctuating input on every trial ("fresh"). The fluctuation is
 * low-pass filtered Gaussian noise (an Ornstein-Uhlenbeck process, 5 ms
 * correlation time). The private noise is what makes a constant input
 * unreliable: without it, a deterministic model would fire at identical
 * times on every trial.
 *
 * Plain canvas, no libraries. One run (20 trials of 1 s at dt = 0.1 ms) takes
 * roughly 5 to 15 ms on a laptop and several times that on a slow phone, so
 * the next run is computed during the pause between sweeps, and slider moves
 * are recomputed at most once per frame.
 */
(function () {
    'use strict';
    const root = document.getElementById('lif');
    if (!root) return;

    // ---- Model constants
    const E_L = -65, V_TH = -50, V_RESET = -65, T_REF = 2;   // mV, mV, mV, ms
    const GAP = V_TH - E_L;                                     // input needed to reach threshold, mV
    const DT = 0.1, T = 1000, N = Math.round(T / DT);           // ms
    const TRIALS = 20, TAU_S = 5, SIGMA_INT = 0.4;              // trials, input correlation time (ms), private noise (mV)
    const SWEEP_MS = 2200, HOLD_MS = 1400;                      // animation: time to sweep one run, pause before the next

    // ---- Controls
    const $ = s => root.querySelector(s);
    const cvV = $('#lif-v'), cvR = $('#lif-r');
    const ctxV = cvV.getContext('2d'), ctxR = cvR.getContext('2d');
    const sliders = { mu: $('#lif-mu'), sigma: $('#lif-sigma'), tau: $('#lif-tau') };
    const outs = { mu: $('#lif-mu-out'), sigma: $('#lif-sigma-out'), tau: $('#lif-tau-out') };
    const readout = $('#lif-readout'), status = $('#lif-status');
    const pauseBtn = $('#lif-pause'), newBtn = $('#lif-new');
    const modeBtns = [...root.querySelectorAll('[data-mode]')];
    let mode = (modeBtns.find(b => b.getAttribute('aria-pressed') === 'true') || modeBtns[0]).dataset.mode;

    const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
    let paused = false, visible = true, run = 1;

    // ---- Seeded random numbers, so frozen noise really is the same each trial
    function mulberry32(a) {
        return function () {
            a |= 0; a = a + 0x6D2B79F5 | 0;
            let t = Math.imul(a ^ a >>> 15, 1 | a);
            t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
            return ((t ^ t >>> 14) >>> 0) / 4294967296;
        };
    }
    function gaussian(rand) {
        let spare = 0, has = false;
        return function () {
            if (has) { has = false; return spare; }
            let u, v, s;
            do { u = rand() * 2 - 1; v = rand() * 2 - 1; s = u * u + v * v; } while (s >= 1 || s === 0);
            const m = Math.sqrt(-2 * Math.log(s) / s);
            spare = v * m; has = true;
            return u * m;
        };
    }
    const OU_A = Math.exp(-DT / TAU_S), OU_B = Math.sqrt(1 - OU_A * OU_A);

    // The frozen fluctuation: unit variance, correlation time TAU_S, made once.
    const FROZEN = (function () {
        const g = gaussian(mulberry32(20270114));
        const x = new Float32Array(N);
        let v = g();
        for (let i = 0; i < N; i++) { v = OU_A * v + OU_B * g(); x[i] = v; }
        return x;
    })();

    // ---- One run of TRIALS trials. Returns spike times and the summary.
    function simulate(p) {
        const { mu, tau } = p, sigma = p.mode === 'constant' ? 0 : p.sigma;
        const kInt = SIGMA_INT * Math.sqrt(2 * DT / tau), decay = DT / tau;
        const spikes = [];
        // Each run keeps its own two voltage traces and input, so a run being
        // prepared never overwrites the one on screen.
        const keepV = [new Float32Array(N), new Float32Array(N)], keepI = new Float32Array(N);
        for (let k = 0; k < TRIALS; k++) {
            const gInt = gaussian(mulberry32(p.run * 7919 + k * 104729 + 1));
            const gIn = p.mode === 'fresh' ? gaussian(mulberry32(p.run * 1000 + k + 7)) : null;
            const vArr = k < 2 ? keepV[k] : null, iArr = k === 0 ? keepI : null;
            const st = [];
            let v = E_L, ref = 0, x = gIn ? gIn() : 0;
            for (let i = 0; i < N; i++) {
                let I = mu;
                if (p.mode === 'frozen') I += sigma * FROZEN[i];
                else if (gIn) { x = OU_A * x + OU_B * gIn(); I += sigma * x; }
                if (ref > 0) { ref -= DT; v = V_RESET; }
                else {
                    v += decay * (E_L - v + I) + kInt * gInt();
                    if (v >= V_TH) { st.push(i * DT); v = V_RESET; ref = T_REF; if (vArr) vArr[i] = 20; if (iArr) iArr[i] = I; continue; }
                }
                if (vArr) vArr[i] = v;
                if (iArr) iArr[i] = I;
            }
            spikes.push(st);
        }
        return { ...p, sigma, spikes, traces: keepV, input: keepI, reliability: reliability(spikes), fired: spikes.filter(s => s.length).length };
    }

    // Reliability: smooth each spike train with a 2 ms Gaussian and take the
    // average correlation (cosine similarity) over every pair of the 20
    // trials. A pair with a silent trial counts as 0.
    const KERN = [], R = 8, B = 1000;
    for (let j = -R; j <= R; j++) KERN.push(Math.exp(-j * j / 8));
    function reliability(spikes) {
        const vecs = spikes.map(st => {
            if (!st.length) return null;
            const v = new Float32Array(B);
            for (const t of st) {
                const c = Math.floor(t);
                for (let j = -R; j <= R; j++) { const b = c + j; if (b >= 0 && b < B) v[b] += KERN[j + R]; }
            }
            let n = 0; for (let i = 0; i < B; i++) n += v[i] * v[i];
            n = 1 / Math.sqrt(n); for (let i = 0; i < B; i++) v[i] *= n;
            return v;
        });
        if (vecs.filter(Boolean).length < 2) return null;
        let sum = 0, pairs = 0;
        for (let a = 0; a < vecs.length; a++) for (let b = a + 1; b < vecs.length; b++) {
            pairs++;
            const p = vecs[a], q = vecs[b];
            if (!p || !q) continue;
            let d = 0; for (let i = 0; i < B; i++) d += p[i] * q[i];
            sum += d;
        }
        return sum / pairs;
    }

    const params = () => ({ mu: +sliders.mu.value, sigma: +sliders.sigma.value, tau: +sliders.tau.value, mode, run });

    // ---- Drawing
    let W = 0, HV = 0, HR = 0, colors = {}, columns = null, sim = null;
    const PAD = { l: 44, r: 10, t: 8, b: 22 };

    function readColors() {
        const cs = getComputedStyle(document.documentElement);
        const v = n => cs.getPropertyValue(n).trim();
        colors = { ink: v('--ink'), muted: v('--muted'), line: v('--line'), accent: v('--accent'), soft: v('--soft'), font: `11px ${v('--sans') || 'system-ui, sans-serif'}` };
    }

    // Size the canvases to the figure's content box, in device pixels.
    function size() {
        const dpr = window.devicePixelRatio || 1;
        const cs = getComputedStyle(root);
        const w = Math.floor(root.clientWidth - parseFloat(cs.paddingLeft) - parseFloat(cs.paddingRight));
        W = Math.max(240, w);
        HV = Math.round(Math.min(260, Math.max(190, W * 0.38)));
        HR = Math.round(Math.min(220, Math.max(150, W * 0.28)));
        for (const [cv, ctx, h] of [[cvV, ctxV, HV], [cvR, ctxR, HR]]) {
            cv.style.width = W + 'px'; cv.style.height = h + 'px';
            cv.width = Math.round(W * dpr); cv.height = Math.round(h * dpr);
            ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        }
        columns = null;
    }

    // Per pixel column, the min and max of a trace, so 10,000 samples draw as a few hundred lines.
    function decimate(arr, px) {
        const lo = new Float32Array(px), hi = new Float32Array(px);
        for (let c = 0; c < px; c++) {
            const a = Math.floor(c * N / px), b = Math.max(a + 1, Math.floor((c + 1) * N / px));
            let mn = Infinity, mx = -Infinity;
            for (let i = a; i < b; i++) { const v = arr[i]; if (v < mn) mn = v; if (v > mx) mx = v; }
            lo[c] = mn; hi[c] = mx;
        }
        return { lo, hi };
    }
    function ensureColumns() {
        if (columns) return;
        const px = Math.max(1, Math.round(W - PAD.l - PAD.r));
        columns = { px, v: sim.traces.map(a => decimate(a, px)), i: decimate(sim.input, px) };
    }

    function axisTime(ctx, x0, x1, y, upto) {
        ctx.fillStyle = colors.muted; ctx.strokeStyle = colors.line; ctx.font = colors.font;
        ctx.textAlign = 'center'; ctx.textBaseline = 'top';
        const step = W < 420 ? 250 : 200;
        for (let t = 0; t <= T; t += step) {
            const x = x0 + (x1 - x0) * t / T;
            ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x, y + 4); ctx.stroke();
            ctx.fillText(t === T ? `${t} ms` : String(t), Math.min(x, x1 - 14), y + 6);
        }
        if (upto < T) {
            const x = x0 + (x1 - x0) * upto / T;
            ctx.strokeStyle = colors.accent; ctx.globalAlpha = 0.5;
            ctx.beginPath(); ctx.moveTo(x, PAD.t); ctx.lineTo(x, y); ctx.stroke();
            ctx.globalAlpha = 1;
        }
    }

    function drawVoltage(upto) {
        const ctx = ctxV;
        ctx.clearRect(0, 0, W, HV);
        ensureColumns();
        const x0 = PAD.l, x1 = W - PAD.r, y0 = PAD.t, y1 = HV - PAD.b;
        const hIn = Math.round((y1 - y0) * 0.26), gap = 10;
        const inTop = y0, inBot = y0 + hIn, vTop = inBot + gap, vBot = y1;
        const cmax = Math.floor(columns.px * upto / T);

        // Input strip, its scale fixed so constant and noisy inputs compare directly.
        const IMIN = -10, IMAX = 45;
        const clampI = I => Math.min(IMAX, Math.max(IMIN, I));
        const yI = I => inBot - (clampI(I) - IMIN) / (IMAX - IMIN) * (inBot - inTop);
        ctx.fillStyle = colors.soft; ctx.fillRect(x0, inTop, x1 - x0, hIn);
        ctx.strokeStyle = colors.muted; ctx.setLineDash([3, 3]); ctx.lineWidth = 1;
        ctx.beginPath(); ctx.moveTo(x0, yI(GAP)); ctx.lineTo(x1, yI(GAP)); ctx.stroke(); ctx.setLineDash([]);
        ctx.strokeStyle = colors.ink;
        ctx.beginPath();
        for (let c = 0; c < cmax; c++) {
            const x = x0 + c + 0.5;
            ctx.moveTo(x, yI(columns.i.hi[c]) - 0.5); ctx.lineTo(x, yI(columns.i.lo[c]) + 0.5);
        }
        ctx.stroke();
        ctx.fillStyle = colors.muted; ctx.font = colors.font; ctx.textAlign = 'right'; ctx.textBaseline = 'middle';
        ctx.fillText('input', x0 - 6, (inTop + inBot) / 2);

        // Voltage: trial 2 faint behind trial 1, spikes drawn up to the top.
        const VMIN = -72, VMAX = -44;
        const yV = v => v >= V_TH + 1 ? vTop : vBot - (Math.max(VMIN, v) - VMIN) / (VMAX - VMIN) * (vBot - vTop);
        ctx.strokeStyle = colors.line; ctx.setLineDash([4, 3]);
        ctx.beginPath(); ctx.moveTo(x0, yV(V_TH)); ctx.lineTo(x1, yV(V_TH)); ctx.stroke(); ctx.setLineDash([]);
        ctx.fillStyle = colors.muted; ctx.textAlign = 'right';
        ctx.fillText('−50', x0 - 6, yV(V_TH)); ctx.fillText('−65', x0 - 6, yV(E_L));
        ctx.save(); ctx.translate(11, (vTop + vBot) / 2); ctx.rotate(-Math.PI / 2); ctx.textAlign = 'center'; ctx.fillText('V (mV)', 0, 0); ctx.restore();
        ctx.textAlign = 'left'; ctx.textBaseline = 'bottom';
        if (W > 360) ctx.fillText('threshold', x0 + 4, yV(V_TH) - 2);
        for (const [k, col, alpha, lw] of [[1, colors.muted, 0.55, 1], [0, colors.accent, 1, 1.4]]) {
            const d = columns.v[k];
            ctx.strokeStyle = col; ctx.globalAlpha = alpha; ctx.lineWidth = lw;
            ctx.beginPath();
            for (let c = 0; c < cmax; c++) {
                const x = x0 + c + 0.5, a = yV(d.hi[c]), b = yV(d.lo[c]);
                if (c === 0) ctx.moveTo(x, a); else ctx.lineTo(x, a);
                if (b - a > 0.6) ctx.lineTo(x, b);
            }
            ctx.stroke();
        }
        ctx.globalAlpha = 1; ctx.lineWidth = 1;
        axisTime(ctx, x0, x1, vBot + 2, upto);
    }

    function drawRaster(upto) {
        const ctx = ctxR;
        ctx.clearRect(0, 0, W, HR);
        const x0 = PAD.l, x1 = W - PAD.r, y0 = PAD.t, y1 = HR - PAD.b;
        const rowH = (y1 - y0) / TRIALS;
        ctx.fillStyle = colors.soft;
        ctx.fillRect(x0, y0, x1 - x0, rowH);
        ctx.lineWidth = Math.max(1, Math.min(2, W / 400));
        for (let k = 0; k < TRIALS; k++) {
            const y = y0 + k * rowH;
            ctx.strokeStyle = k === 0 ? colors.accent : colors.ink;
            ctx.beginPath();
            for (const t of sim.spikes[k]) {
                if (t > upto) break;
                const x = x0 + (x1 - x0) * t / T;
                ctx.moveTo(x, y + rowH * 0.12); ctx.lineTo(x, y + rowH * 0.88);
            }
            ctx.stroke();
        }
        ctx.lineWidth = 1;
        ctx.fillStyle = colors.muted; ctx.font = colors.font; ctx.textAlign = 'right'; ctx.textBaseline = 'middle';
        ctx.fillText('1', x0 - 6, y0 + rowH / 2); ctx.fillText(String(TRIALS), x0 - 6, y1 - rowH / 2);
        ctx.save(); ctx.translate(11, (y0 + y1) / 2); ctx.rotate(-Math.PI / 2); ctx.textAlign = 'center'; ctx.fillText('trial', 0, 0); ctx.restore();
        axisTime(ctx, x0, x1, y1 + 2, upto);
    }

    function describe() {
        const n = sim.spikes.reduce((t, s) => t + s.length, 0);
        const rate = n / TRIALS / (T / 1000);
        const input = sim.mode === 'constant' ? 'constant input' : sim.mode === 'frozen' ? 'the same frozen noise on every trial' : 'fresh noise on every trial';
        let text = `${rate < 10 ? rate.toFixed(1) : rate.toFixed(0)} spikes/s, ${input}. `;
        if (n === 0) text += `No spikes: the input never carries the voltage to threshold (it needs about ${GAP} mV).`;
        else if (sim.reliability === null) text += `Only ${sim.fired} of ${TRIALS} trials fired, too few to score reliability.`;
        else text += `Reliability ${sim.reliability.toFixed(2)} (1 means every trial spikes at the same moments)${sim.fired < TRIALS ? `, with ${sim.fired} of ${TRIALS} trials firing` : ''}.`;
        return text;
    }

    // Swap in a finished run. `announce` is true only after a visitor's own action,
    // so a screen reader is not told about every automatic run.
    function adopt(s, announce) {
        sim = s;
        columns = null;
        const text = describe();
        readout.textContent = text;
        if (announce && status) status.textContent = text;
    }

    function drawAll(upto) { drawVoltage(upto); drawRaster(upto); }

    // ---- Animation: sweep a run across the panels, hold, then run again.
    // The next run is simulated during the hold, never inside a sweep frame.
    let t0 = null, holdUntil = 0, upto = T, raf = 0, nextRun = null, nextTimer = 0;
    const animating = () => !paused && visible && !reduceMotion.matches;
    function prepareNext() {
        clearTimeout(nextTimer);
        nextRun = null;
        nextTimer = setTimeout(() => { run++; nextRun = simulate(params()); }, 30);
    }
    function frame(now) {
        raf = 0;
        if (!animating()) return;
        if (t0 === null) {
            if (now < holdUntil || !nextRun) { raf = requestAnimationFrame(frame); return; }
            adopt(nextRun, false); nextRun = null; t0 = now;
        }
        upto = Math.min(T, (now - t0) / SWEEP_MS * T);
        drawAll(upto);
        if (upto >= T) { t0 = null; holdUntil = now + HOLD_MS; prepareNext(); }
        raf = requestAnimationFrame(frame);
    }
    function kick() { if (!raf && animating()) raf = requestAnimationFrame(frame); }

    // Show a whole run at once after a change, coalesced to one per frame.
    let pending = 0, pendingNew = false;
    function showNow(newRun) {
        pendingNew = pendingNew || newRun;
        if (pending) return;
        pending = requestAnimationFrame(() => {
            pending = 0;
            if (pendingNew) run++;
            pendingNew = false;
            adopt(simulate(params()), true);
            t0 = null; upto = T; holdUntil = performance.now() + HOLD_MS;
            drawAll(T);
            prepareNext();
            kick();
        });
    }

    function syncOutputs() {
        const text = { mu: `${sliders.mu.value} mV`, sigma: mode === 'constant' ? 'off' : `${sliders.sigma.value} mV`, tau: `${sliders.tau.value} ms` };
        for (const k of Object.keys(sliders)) {
            outs[k].textContent = text[k];
            sliders[k].setAttribute('aria-valuetext', text[k]);
        }
        sliders.sigma.disabled = mode === 'constant';
    }

    for (const s of Object.values(sliders)) s.addEventListener('input', () => { syncOutputs(); showNow(false); });
    for (const b of modeBtns) b.addEventListener('click', () => {
        mode = b.dataset.mode;
        modeBtns.forEach(x => x.setAttribute('aria-pressed', String(x === b)));
        syncOutputs(); showNow(false);
    });
    newBtn.addEventListener('click', () => showNow(true));
    pauseBtn.addEventListener('click', () => {
        paused = !paused;
        pauseBtn.textContent = paused ? 'Play' : 'Pause';
        if (paused) { upto = T; t0 = null; drawAll(T); } else { holdUntil = 0; if (!nextRun) prepareNext(); kick(); }
    });
    function setPauseVisibility() { pauseBtn.hidden = reduceMotion.matches; }
    reduceMotion.addEventListener('change', () => { setPauseVisibility(); upto = T; t0 = null; drawAll(T); if (!nextRun) prepareNext(); kick(); });

    // Re-size when the figure's width changes, by window resize or anything else.
    let resizeQueued = false;
    const onResize = () => {
        if (resizeQueued) return;
        resizeQueued = true;
        requestAnimationFrame(() => { resizeQueued = false; size(); drawAll(upto); });
    };
    if ('ResizeObserver' in window) new ResizeObserver(onResize).observe(root);
    else window.addEventListener('resize', onResize);
    window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => { readColors(); drawAll(upto); });
    if ('IntersectionObserver' in window) {
        new IntersectionObserver(es => { visible = es[0].isIntersecting; kick(); }).observe(root);
    }

    readColors(); size(); syncOutputs(); setPauseVisibility();
    adopt(simulate(params()), false); drawAll(T);
    holdUntil = performance.now() + HOLD_MS; prepareNext(); kick();

    // For checking from the console or a test.
    window.LIF = { simulate: () => simulate(params()), get state() { return { mode, run, sim }; } };
})();
