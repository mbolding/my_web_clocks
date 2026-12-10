/*
 * A10 "Try it": signal-dependent noise in a simulated hand, measured the way
 * the page's "Building it" describes, and optionally in the reader's own hand
 * through the phone's motion sensor.
 *
 * The model on the page: the force has mean u and standard deviation
 * sigma_F = sigma_0 + k u (the page's line with an intercept; sigma_0 = 0 is
 * pure signal-dependent noise, F = u (1 + k xi)).
 *
 * Holding loads. Hand 0.4 kg + phone 0.2 kg + water 0 to 1.5 kg = m_eff, so the
 * mean force is u = m_eff g and the acceleration shakes with
 * sigma_a = sigma_F / m_eff. Each hold is 15 s of three-axis acceleration at
 * 100 Hz: band-limited tremor (a resonance near 10 Hz that drops as
 * 1/sqrt(m_eff), the hand ringing like a mass on a spring) plus white sensor
 * noise. Every axis is high-passed at 2 Hz, zero-phase, the first and last 2 s
 * dropped, and sigma_a = sqrt(sx^2 + sy^2 + sz^2). The floor (the sensor noise
 * after the same filter, at its expected value) is subtracted in quadrature. The tremor is scaled so that what
 * survives the filter has exactly the model's standard deviation.
 * Because everything is linear, each hold is stored as three numbers (the
 * variances of its unit tremor and unit sensor noise and their covariance), so
 * moving the k, sigma_0 or fatigue sliders needs no new random numbers.
 *
 * Moving in rhythm. x = A sin(2 pi f t), A = 5 cm, 1 to 3 Hz, 40 s each at
 * 100 Hz, on a 0.6 kg hand and phone. Each half-cycle's acceleration lobe has
 * peak (2 pi f)^2 A plus noise of standard deviation sigma_0 / m + k a_peak.
 * The trace is low-passed at 15 Hz, the first 3 s dropped, and each
 * half-cycle's absolute peak found with a parabola through three samples.
 *
 * Fatigue multiplies all noise by 1 + phi W, where W is the share of the
 * session's work done before that hold or sweep. Fits are ordinary least
 * squares on the level means; 95% intervals come from 1,000 bootstrap
 * resamples (holds, or peaks, within each level), computed in slices.
 *
 * Plain canvas, no libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a10', init);

    function init(root, D) {
        // ---- Constants (SI units)
        const G = 9.81, PHONE = 0.2, HAND = 0.4, LOAD_MAX = 1.5;
        const FS = 100, HOLD_S = 15, TRIM_S = 2, FLOOR_S = 30, SHOW_S = 3;
        const SENSOR = 0.02;                       // sensor noise per axis, m/s^2
        const F_RES0 = 10, M_RES0 = HAND + PHONE, Q_RES = 2;
        const HP_FC = 2, LP_FC = 15;
        const AMP = 0.05, F_LO = 1, F_HI = 3, SWEEP_S = 40, SKIP_S = 3, M_MOVE = HAND + PHONE, SHOW_MOVE_S = 2;
        const BOOT = 1000;
        const $ = s => root.querySelector(s);
        const readout = $('#demo-a10-readout');
        const cv = {
            tr: D.canvas($('#demo-a10-traces'), w => w < 480 ? 260 : Math.round(Math.min(290, Math.max(250, w * 0.3)))),
            pl: D.canvas($('#demo-a10-plot'), w => w < 560 ? 660 : Math.round(Math.min(370, Math.max(330, w * 0.44)))),
        };
        const P = { mode: 'hold', order: 'shuffle', k: 2, s0: 0, levels: 5, holds: 5, fatigue: 0, seed: 1, recLoad: 0 };
        const stats = { computeMs: 0, drawMs: 0, firstFrameMs: 0, readyMs: 0, bootMs: 0, frames: 0 };

        // ---- Number formats
        const minus = s => String(s).replace(/-/g, '−');
        const fx = (v, d) => minus(v.toFixed(d));
        const sig = v => { const a = Math.abs(v); return fx(v, a >= 10 ? 1 : a >= 1 ? 2 : a >= 0.1 ? 2 : 3); };
        const pct = v => fx(100 * v, Math.abs(v) < 0.1 ? 2 : 1) + '%';
        const kg = v => (Math.round(v * 100) / 100).toString() + ' kg';

        // ---- Controls
        const holdsCtl = $('#demo-a10-holds');
        const mode = D.seg($('#demo-a10-mode'), v => { P.mode = v; syncMode(); schedule(); });
        const order = D.seg($('#demo-a10-order'), v => { P.order = v; schedule(); });
        D.slider(root, 'demo-a10-k', v => v.toFixed(1) + '%', v => { P.k = v; schedule(); });
        const s0Slider = D.slider(root, 'demo-a10-s0', v => v === 0 ? 'none' : v.toFixed(2) + ' N' + (P.mode === 'move' ? ` (${(v / M_MOVE).toFixed(2)} m/s²)` : ''), v => { P.s0 = v; schedule(); });
        D.slider(root, 'demo-a10-levels', v => P.mode === 'move' ? `${v} frequencies` : `${v} loads`, v => { P.levels = v; schedule(); });
        const holdsSlider = D.slider(root, 'demo-a10-holds', v => P.mode === 'move' ? 'one 40 s sweep' : String(v), v => { P.holds = v; schedule(); });
        D.slider(root, 'demo-a10-fatigue', v => v === 0 ? 'none' : `noise +${v}%`, v => { P.fatigue = v; schedule(); });
        $('#demo-a10-new').addEventListener('click', () => { P.seed++; schedule(); });
        P.mode = mode.value || 'hold'; P.order = order.value || 'shuffle';
        P.k = +$('#demo-a10-k').value; P.s0 = +$('#demo-a10-s0').value; P.levels = +$('#demo-a10-levels').value;
        P.holds = +holdsCtl.value; P.fatigue = +$('#demo-a10-fatigue').value;
        function syncMode() {
            holdsCtl.disabled = P.mode === 'move';
            holdsSlider.set(P.holds);
            s0Slider.set(P.s0);
            const lv = $('#demo-a10-levels'), out = $('#demo-a10-levels-out');
            const t = P.mode === 'move' ? `${lv.value} frequencies` : `${lv.value} loads`;
            out.textContent = t; lv.setAttribute('aria-valuetext', t);
        }
        syncMode();

        // ---- Filters: second-order sections (RBJ cookbook), zero-phase by running forward then backward.
        function biquad(type, fc, fs, q) {
            const w0 = 2 * Math.PI * fc / fs, cs = Math.cos(w0), al = Math.sin(w0) / (2 * q);
            let b0, b1, b2;
            if (type === 'hp') { b0 = (1 + cs) / 2; b1 = -(1 + cs); b2 = (1 + cs) / 2; }
            else if (type === 'lp') { b0 = (1 - cs) / 2; b1 = 1 - cs; b2 = (1 - cs) / 2; }
            else { b0 = al; b1 = 0; b2 = -al; }        // band-pass, 0 dB at the peak
            const a0 = 1 + al;
            return { b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: -2 * cs / a0, a2: (1 - al) / a0 };
        }
        function pass(f, x, reverse) {
            let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
            const n = x.length;
            for (let j = 0; j < n; j++) {
                const i = reverse ? n - 1 - j : j, xi = x[i];
                const y = f.b0 * xi + f.b1 * x1 + f.b2 * x2 - f.a1 * y1 - f.a2 * y2;
                x2 = x1; x1 = xi; y2 = y1; y1 = y; x[i] = y;
            }
        }
        function filtfilt(f, x) {
            let m = 0; for (let i = 0; i < x.length; i++) m += x[i];
            m /= x.length; for (let i = 0; i < x.length; i++) x[i] -= m;
            pass(f, x, false); pass(f, x, true);
        }
        const HP = biquad('hp', HP_FC, FS, Math.SQRT1_2), LP = biquad('lp', LP_FC, FS, Math.SQRT1_2);
        // Output variance of the band-pass then zero-phase high-pass chain for unit white input.
        const gainMemo = new Map();
        function chainGain(fr) {
            const key = fr.toFixed(4);
            if (gainMemo.has(key)) return gainMemo.get(key);
            const x = new Float64Array(4096); x[2048] = 1;
            pass(biquad('bp', fr, FS, Q_RES), x, false); pass(HP, x, false); pass(HP, x, true);
            let e = 0; for (let i = 0; i < x.length; i++) e += x[i] * x[i];
            gainMemo.set(key, e);
            return e;
        }

        // ---- Holding: one hold, as unit variances (cached per seed, load and hold number).
        // Only the kept 11 s and 1 s of padding on each side are simulated, enough
        // for the filters to settle. The sensor noise enters each hold through its
        // expected variance after the filter (it is about 3% of the variance, so
        // its own scatter is negligible); it is drawn sample by sample only for
        // the traces on screen and for the floor recording.
        const PAD_S = 1, NH = (HOLD_S - 2 * TRIM_S + 2 * PAD_S) * FS, K0 = PAD_S * FS, K1 = NH - PAD_S * FS, NK = K1 - K0, NSHOW = SHOW_S * FS;
        const bufT = new Float64Array(NH), bufS = new Float64Array(NH);
        const HP_GAIN = (function () {
            const x = new Float64Array(4096); x[2048] = 1;
            pass(HP, x, false); pass(HP, x, true);
            let e = 0; for (let i = 0; i < x.length; i++) e += x[i] * x[i];
            return e;
        })();
        let cache = new Map(), cacheSeed = -1;
        const meff = load => load + PHONE + HAND;
        const fRes = m => F_RES0 * Math.sqrt(M_RES0 / m);
        function seedOf(...parts) { let h = 2166136261 >>> 0; for (const p of parts) { h ^= p >>> 0; h = Math.imul(h, 16777619) >>> 0; } return h; }
        const holdKey = (load, h) => Math.round(load * 1e4) + ':' + h;
        function holdUnits(load, h) {
            if (cacheSeed !== P.seed) { cache = new Map(); cacheSeed = P.seed; }
            const key = holdKey(load, h);
            let e = cache.get(key);
            if (e) return e;
            const fr = fRes(meff(load)), bp = biquad('bp', fr, FS, Q_RES), sc = 1 / Math.sqrt(chainGain(fr));
            const gT = D.gauss(D.rng(seedOf(P.seed, 11, Math.round(load * 1e4), h)));
            let a = 0, tz = null, sz = null;
            for (let ax = 0; ax < 3; ax++) {
                for (let i = 0; i < NH; i++) bufT[i] = gT();
                pass(bp, bufT, false);
                for (let i = 0; i < NH; i++) bufT[i] *= sc;
                filtfilt(HP, bufT);
                let mT = 0;
                for (let i = K0; i < K1; i++) mT += bufT[i];
                mT /= NK;
                let vT = 0;
                for (let i = K0; i < K1; i++) { const t = bufT[i] - mT; vT += t * t; }
                a += vT / (NK - 1) / 3;
                if (ax === 2 && h === 0) {
                    const gS = D.gauss(D.rng(seedOf(P.seed, 23, Math.round(load * 1e4), h)));
                    for (let i = 0; i < NH; i++) bufS[i] = gS();
                    filtfilt(HP, bufS);
                    tz = Float32Array.from(bufT.subarray(K0, K0 + NSHOW)); sz = Float32Array.from(bufS.subarray(K0, K0 + NSHOW));
                }
            }
            e = { a, b: 3 * HP_GAIN, c: 0, tz, sz, fr };
            cache.set(key, e);
            return e;
        }
        // Generate the holds the current settings need, until the deadline. True when all are ready.
        function ensureHolds(deadline) {
            if (cacheSeed !== P.seed) { cache = new Map(); cacheSeed = P.seed; }
            const L = P.levels, H = P.holds;
            for (let i = 0; i < L; i++) for (let h = 0; h < H; h++) {
                const load = LOAD_MAX * i / (L - 1);
                if (cache.has(holdKey(load, h))) continue;
                if (performance.now() > deadline) return false;
                holdUnits(load, h);
            }
            return true;
        }
        // The floor: the phone lying still, sensor noise alone, through the same
        // filter. Like the holds' sensor noise it is taken at its expected value,
        // so the subtraction in quadrature removes the sensor noise exactly.
        const floorSigma = () => SENSOR * Math.sqrt(3 * HP_GAIN);

        // Order of the session and the fatigue multiplier of each item.
        function fatigueMults(items, effort) {
            // items: [level, rep] pairs in the order done; effort[level] in 0..1
            const total = items.reduce((t, it) => t + effort[it[0]], 0) || 1;
            let done = 0;
            const out = new Map();
            for (const it of items) {
                out.set(it[0] + ':' + it[1], 1 + P.fatigue / 100 * done / total);
                done += effort[it[0]];
            }
            return out;
        }
        function sessionOrder(L, H) {
            const items = [];
            for (let i = 0; i < L; i++) for (let h = 0; h < H; h++) items.push([i, h]);
            if (P.order === 'shuffle') {
                const r = D.rng(seedOf(P.seed, 53, L, H));
                for (let i = items.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [items[i], items[j]] = [items[j], items[i]]; }
            }
            return items;
        }

        function simulateHold() {
            const L = P.levels, H = P.holds, k = P.k / 100, s0 = P.s0;
            const loads = Array.from({ length: L }, (_, i) => LOAD_MAX * i / (L - 1));
            const mMax = meff(LOAD_MAX);
            const mult = fatigueMults(sessionOrder(L, H), loads.map(l => meff(l) / mMax));
            const sf = floorSigma();
            const levels = loads.map((load, i) => {
                const m = meff(load), u = m * G;
                const vals = new Float64Array(H), accs = new Float64Array(H);
                let first = null;
                for (let h = 0; h < H; h++) {
                    const e = holdUnits(load, h), f = mult.get(i + ':' + h);
                    const sa = f * (s0 + k * u) / m;
                    const v = sa * sa * e.a + SENSOR * SENSOR * e.b + 2 * sa * SENSOR * e.c;
                    const est = Math.sqrt(Math.max(0, v - sf * sf));
                    accs[h] = est; vals[h] = m * est;
                    if (h === 0) first = { e, sa };
                }
                const ms = meanSd(vals, H);
                return { load, m, x: u, y: ms.m, se: ms.sd / Math.sqrt(H), vals, sa: meanSd(accs, H).m, first, fr: fRes(m) };
            });
            return { mode: 'hold', levels, floor: sf };
        }

        // ---- Moving: one sweep per frequency. The random draws (each lobe's unit
        // normal, the sensor noise after the 15 Hz low-pass) and the sine are kept
        // per seed and frequency, so a slider move only rebuilds and filters the
        // trace. The filter is linear, so filtering the sensor noise on its own and
        // adding it gives the same trace as filtering the sum.
        const NM = SWEEP_S * FS, bufM = new Float64Array(NM);
        let moveCache = new Map(), moveSeed = -1;
        function moveUnits(f) {
            if (moveSeed !== P.seed) { moveCache = new Map(); moveSeed = P.seed; }
            const fk = Math.round(f * 1e4);
            let e = moveCache.get(fk);
            if (e) return e;
            const gL = D.gauss(D.rng(seedOf(P.seed, 71, fk))), gS = D.gauss(D.rng(seedOf(P.seed, 83, fk)));
            const nLobes = Math.ceil(2 * f * SWEEP_S) + 1, z = new Float64Array(nLobes);
            for (let j = 0; j < nLobes; j++) z[j] = gL();
            const sens = new Float64Array(NM), sn = new Float64Array(NM), lobe = new Int32Array(NM), w = 2 * Math.PI * f;
            for (let n = 0; n < NM; n++) { const t = n / FS; sens[n] = SENSOR * gS(); sn[n] = -Math.sin(w * t); lobe[n] = Math.floor(2 * f * t + 1e-9); }
            filtfilt(LP, sens);
            e = { z, sens, sn, lobe };
            moveCache.set(fk, e);
            return e;
        }
        function simulateMove() {
            const L = P.levels, k = P.k / 100, s0 = P.s0;
            const freqs = Array.from({ length: L }, (_, i) => F_LO + (F_HI - F_LO) * i / (L - 1));
            const apk = freqs.map(f => (2 * Math.PI * f) ** 2 * AMP);
            const mult = fatigueMults(sessionOrder(L, 1), apk.map(a => a / apk[L - 1]));
            const levels = freqs.map((f, i) => {
                const u = moveUnits(f);
                const sd = mult.get(i + ':0') * (s0 / M_MOVE + k * apk[i]);
                const lobes = new Float64Array(u.z.length);
                for (let j = 0; j < lobes.length; j++) lobes[j] = apk[i] + sd * u.z[j];
                for (let n = 0; n < NM; n++) bufM[n] = lobes[u.lobe[n]] * u.sn[n];
                // The trace has no mean to remove: filtfilt's demeaning leaves only a tiny offset.
                filtfilt(LP, bufM);
                for (let n = 0; n < NM; n++) bufM[n] += u.sens[n];
                const peaks = [], times = [];
                for (let j = 0; ; j++) {
                    const ta = j / (2 * f), tb = (j + 1) / (2 * f);
                    if (tb > SWEEP_S - 0.05) break;
                    if (ta < SKIP_S) continue;
                    const ia = Math.ceil(ta * FS), ib = Math.min(NM - 1, Math.floor(tb * FS));
                    let best = ia;
                    for (let n = ia; n <= ib; n++) if (Math.abs(bufM[n]) > Math.abs(bufM[best])) best = n;
                    let pk = Math.abs(bufM[best]), tp = best / FS;
                    if (best > 0 && best < NM - 1) {
                        const ym = Math.abs(bufM[best - 1]), y0 = pk, yp = Math.abs(bufM[best + 1]);
                        const den = ym - 2 * y0 + yp;
                        if (den < 0) { const d = 0.5 * (ym - yp) / den; pk = y0 - 0.25 * (ym - yp) * d; tp = (best + d) / FS; }
                    }
                    peaks.push(pk); times.push(tp);
                }
                const vals = Float64Array.from(peaks), n = vals.length, ms = meanSd(vals, n);
                const show = Float32Array.from(bufM.subarray(SKIP_S * FS, (SKIP_S + SHOW_MOVE_S) * FS));
                const showPk = [];
                for (let j = 0; j < times.length; j++) if (times[j] >= SKIP_S && times[j] <= SKIP_S + SHOW_MOVE_S) showPk.push([times[j] - SKIP_S, peaks[j] * Math.sign(bufM[Math.round(times[j] * FS)] || 1)]);
                return { f, apk: apk[i], x: ms.m, y: ms.sd, se: ms.sd / Math.sqrt(2 * (n - 1)), vals, n, show, showPk };
            });
            return { mode: 'move', levels };
        }

        function meanSd(arr, n) {
            let s = 0; for (let i = 0; i < n; i++) s += arr[i];
            const m = s / n;
            let ss = 0; for (let i = 0; i < n; i++) ss += (arr[i] - m) ** 2;
            return { m, sd: n > 1 ? Math.sqrt(ss / (n - 1)) : 0 };
        }

        // ---- Fits on the level means: through the origin, with an intercept, power law.
        function fit(xs, ys, n) {
            let sxy = 0, sxx = 0, mx = 0, my = 0;
            for (let i = 0; i < n; i++) { sxy += xs[i] * ys[i]; sxx += xs[i] * xs[i]; mx += xs[i]; my += ys[i]; }
            mx /= n; my /= n;
            let cxy = 0, cxx = 0;
            for (let i = 0; i < n; i++) { cxy += (xs[i] - mx) * (ys[i] - my); cxx += (xs[i] - mx) ** 2; }
            const k1 = cxy / cxx, s0 = my - k1 * mx;
            let lx = 0, ly = 0, m = 0;
            for (let i = 0; i < n; i++) if (ys[i] > 0) { lx += Math.log(xs[i]); ly += Math.log(ys[i]); m++; }
            let p = NaN, c = NaN;
            if (m >= 2) {
                lx /= m; ly /= m;
                let a = 0, b = 0;
                for (let i = 0; i < n; i++) if (ys[i] > 0) { const dx = Math.log(xs[i]) - lx; a += dx * (Math.log(ys[i]) - ly); b += dx * dx; }
                p = a / b; c = Math.exp(ly - p * lx);
            }
            return { k0: sxy / sxx, k1, s0, p, c };
        }

        // ---- State, bootstrap in slices
        let sim = null;
        function compute() {
            const t0 = performance.now();
            sim = P.mode === 'move' ? simulateMove() : simulateHold();
            const L = sim.levels.length;
            sim.p = { ...P };
            sim.fit = fit(sim.levels.map(l => l.x), sim.levels.map(l => l.y), L);
            sim.boot = { rep: 0, done: false, rand: D.rng(seedOf(P.seed, 97, L)), s: [0, 1, 2, 3].map(() => new Float64Array(BOOT)), ci: null, xs: new Float64Array(L), ys: new Float64Array(L) };
            stats.computeMs = performance.now() - t0;
        }
        function bootSlice(deadline) {
            const b = sim.boot, r = b.rand, lv = sim.levels, L = lv.length, hold = sim.mode === 'hold';
            while (b.rep < BOOT) {
                for (let i = 0; i < L; i++) {
                    const v = lv[i].vals, n = v.length;
                    let s = 0, q = 0;
                    for (let j = 0; j < n; j++) { const x = v[(r() * n) | 0]; s += x; q += x * x; }
                    const m = s / n;
                    if (hold) { b.xs[i] = lv[i].x; b.ys[i] = m; }
                    else { b.xs[i] = m; b.ys[i] = Math.sqrt(Math.max(0, (q - n * m * m) / (n - 1))); }
                }
                const f = fit(b.xs, b.ys, L), i = b.rep++;
                b.s[0][i] = f.k0; b.s[1][i] = f.s0; b.s[2][i] = f.k1; b.s[3][i] = f.p;
                if ((b.rep & 7) === 0 && performance.now() > deadline) break;
            }
            if (b.rep >= BOOT) {
                const ci = arr => { const s = Array.from(arr).filter(Number.isFinite).sort((x, y) => x - y); if (s.length < BOOT / 2) return null; return [s[Math.floor(0.025 * s.length)], s[Math.ceil(0.975 * s.length) - 1]]; };
                b.ci = { k0: ci(b.s[0]), s0: ci(b.s[1]), k1: ci(b.s[2]), p: ci(b.s[3]) };
                b.done = true;
            }
            return b.done;
        }

        let raf = 0, visible = true, announce = false, dirty = true, workStart = 0, inputAt = 0;
        const working = () => visible && !document.hidden;
        function schedule(user = true) {
            if (user) { announce = true; dirty = true; if (!inputAt) inputAt = performance.now(); }
            if (!raf) raf = requestAnimationFrame(step);
        }
        function step() {
            raf = 0;
            const t0 = performance.now(), fresh = dirty;
            if (dirty) {
                if (!workStart) workStart = t0;
                if (P.mode === 'hold' && !ensureHolds(t0 + 10)) { raf = requestAnimationFrame(step); return; }
                compute(); dirty = false;
                if (inputAt) { stats.readyMs = performance.now() - inputAt; inputAt = 0; }
            }
            if (!sim.boot.done && working()) bootSlice(performance.now() + 8);
            const td = performance.now();
            drawAll();
            stats.drawMs = performance.now() - td;
            const text = summary();
            readout.textContent = text;
            stats.frames++;
            if (fresh) stats.firstFrameMs = performance.now() - t0;
            if (!sim.boot.done) { if (working()) schedule(false); }
            else {
                if (workStart) { stats.bootMs = performance.now() - workStart; workStart = 0; }
                if (announce) { announce = false; D.say(root, text); }
            }
        }
        if ('IntersectionObserver' in window) {
            new IntersectionObserver(es => { visible = es[0].isIntersecting; if (visible && sim && !sim.boot.done) schedule(false); }, { rootMargin: '200px' }).observe(root);
        }
        document.addEventListener('visibilitychange', () => { if (!document.hidden && sim && !sim.boot.done) schedule(false); });
        D.onChange(() => { if (sim) drawAll(); });

        // ---- Text
        const rng = (ci, f) => ci ? ` (95% interval ${f(ci[0])} to ${f(ci[1])})` : '';
        function summary() {
            const s = sim, p = s.p, f = s.fit, ci = s.boot.ci, lv = s.levels, lo = lv[0], hi = lv[lv.length - 1];
            const hold = s.mode === 'hold', unit = hold ? 'N' : 'm/s²';
            let text;
            if (hold) {
                text = `Holding still: ${lv.length} loads from 0 to ${LOAD_MAX} kg, ${p.holds} holds of 15 s each, ${p.order === 'shuffle' ? 'in shuffled order' : 'lightest first'}. `;
                text += `Acceleration SD ${sig(lo.sa)} m/s² at the lightest load and ${sig(hi.sa)} m/s² at the heaviest; force SD ${sig(lo.y)} N at a mean of ${fx(lo.x, 1)} N and ${sig(hi.y)} N at ${fx(hi.x, 1)} N. `;
            } else {
                const nn = lv.map(l => l.n);
                text = `Moving in rhythm: ${lv.length} frequencies from ${F_LO} to ${F_HI} Hz, 10 cm sweeps of 40 s, ${Math.min(...nn)} to ${Math.max(...nn)} peaks per frequency, ${p.order === 'shuffle' ? 'in shuffled order' : 'slowest first'}. `;
                text += `Mean peak acceleration ${fx(lo.x, 2)} m/s² at ${fx(lo.f, 1)} Hz (predicted ${fx(lo.apk, 2)}) and ${fx(hi.x, 2)} m/s² at ${fx(hi.f, 1)} Hz (predicted ${fx(hi.apk, 2)}), with SD ${sig(lo.y)} and ${sig(hi.y)} m/s². `;
            }
            if (!lv.some(l => l.y > 1e-9)) return text + 'There is no force noise left once the floor is subtracted: raise k or σ₀.';
            text += `Line through the origin: k = ${pct(f.k0)}${rng(ci && ci.k0, pct)}. `;
            text += `Line with an intercept: ${hold ? 'σ₀' : 'intercept'} = ${sig(f.s0)} ${unit}${rng(ci && ci.s0, sig)}, slope ${pct(f.k1)}. `;
            text += Number.isFinite(f.p) ? `Power law: p = ${fx(f.p, 2)}${rng(ci && ci.p, v => fx(v, 2))}. ` : 'Power law: no noise left to fit. ';
            if (ci) {
                const zeroIn = ci.s0 && ci.s0[0] <= 0 && ci.s0[1] >= 0, oneIn = ci.p && ci.p[0] <= 1 && ci.p[1] >= 1;
                if (zeroIn && oneIn) text += 'The intercept could be 0 and p could be 1: these data fit pure signal-dependent noise. ';
                else if (ci.s0 && ci.s0[0] > 0) text += 'The intercept is above 0, so some noise does not grow with force. ';
                else if (ci.s0 && ci.s0[1] < 0) text += 'The intercept is below 0: noise grows faster than force over this range. ';
                else if (!oneIn) text += 'p differs from 1, though the intercept could be 0. ';
                if (lv.length <= 4) text += `With ${lv.length} levels, a line and a power law are hard to tell apart. `;
                if (hold && p.holds <= 3) text += `With only ${p.holds} holds per load, resampling them gives intervals that are too narrow. `;
            } else text += 'Computing bootstrap intervals... ';
            const tk = p.k / 100, tired = p.fatigue > 0 ? `, its force noise growing by up to ${p.fatigue}% as it tires` : '';
            text += hold
                ? `Simulated hand: k = ${pct(tk)}, σ₀ = ${p.s0.toFixed(2)} N${tired}. Noise floor ${sig(s.floor)} m/s², subtracted in quadrature.`
                : `Simulated hand: k = ${pct(tk)}, intercept ${sig(p.s0 / M_MOVE)} m/s² (σ₀ over the 0.6 kg hand and phone)${tired}. The sensor adds about 0.01 m/s² to each peak's spread, not subtracted.`;
            return text.trim();
        }

        // ---- Drawing helpers
        function ylabel(ctx, c, text, x, yMid) {
            ctx.save(); ctx.translate(x, yMid); ctx.rotate(-Math.PI / 2);
            ctx.fillStyle = c.muted; ctx.font = c.font; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
            ctx.fillText(text, 0, 0); ctx.restore();
        }
        function legend(ctx, c, items, x, y, maxW) {
            ctx.font = c.font;
            let cx = x, cy = y;
            const lh = 15;
            for (const it of items) {
                const w = 22 + ctx.measureText(it.text).width + 12;
                if (cx > x && cx + w - 12 > x + maxW) { cx = x; cy += lh; }
                const my = cy + 6;
                ctx.save();
                ctx.strokeStyle = it.color; ctx.fillStyle = it.color; ctx.lineWidth = it.lw || 1.6;
                if (it.kind === 'dot') { ctx.beginPath(); ctx.arc(cx + 9, my, 3.5, 0, 2 * Math.PI); ctx.fill(); ctx.lineWidth = 1.2; ctx.beginPath(); ctx.moveTo(cx + 9, my - 6); ctx.lineTo(cx + 9, my + 6); ctx.stroke(); }
                else if (it.kind === 'diamond') { diamond(ctx, cx + 9, my, 4.5); ctx.lineWidth = 1.4; ctx.stroke(); }
                else { ctx.setLineDash(it.dash || []); ctx.beginPath(); ctx.moveTo(cx, my); ctx.lineTo(cx + 18, my); ctx.stroke(); }
                ctx.restore();
                ctx.fillStyle = c.muted; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                ctx.fillText(it.text, cx + 22, my);
                cx += w;
            }
            return cy + lh - y;
        }
        function diamond(ctx, x, y, r) { ctx.beginPath(); ctx.moveTo(x, y - r); ctx.lineTo(x + r, y); ctx.lineTo(x, y + r); ctx.lineTo(x - r, y); ctx.closePath(); }
        // Move the plot's left edge right if the widest y tick label would run
        // into the rotated axis label at r.x + 9.
        function fitLeft(ctx, c, r, box, labels) {
            ctx.font = c.font;
            let mw = 0;
            for (const t of labels) mw = Math.max(mw, ctx.measureText(t).width);
            const shift = Math.max(0, Math.ceil(r.x + 24 + mw - box.x));
            box.x += shift; box.w -= shift;
        }
        function niceStep(span, fit) {
            for (const m of [1e-3, 1e-2, 0.1, 1, 10, 100]) for (const v of [1, 2, 5]) if (span / (v * m) <= fit) return v * m;
            return 1000;
        }
        // The largest of 1, 2, 5 times a power of ten that is not above v.
        function niceBelow(v) {
            const e = Math.floor(Math.log10(v)), b = 10 ** e;
            for (const m of [5, 2, 1]) if (m * b <= v) return m * b;
            return b;
        }
        const tickFmt = step => v => { const d = step >= 1 ? 0 : step >= 0.1 ? 1 : step >= 0.01 ? 2 : 3; return fx(v, d); };

        function drawAll() { drawTraces(); drawPlots(); }

        // ---- Top: raw data at the easiest and hardest level
        function drawTraces() {
            const { ctx, w, h } = cv.tr, c = D.colors(), s = sim;
            ctx.clearRect(0, 0, w, h);
            const x0 = 48, x1 = w - 10, narrow = w < 480;
            const hold = s.mode === 'hold', lv = s.levels, rows = [lv[0], lv[lv.length - 1]];
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(hold ? (narrow ? 'Vertical acceleration, first hold, 2 Hz high-pass' : 'Vertical acceleration in the first hold at each end, after the 2 Hz high-pass')
                : (narrow ? 'Acceleration along the sweep, peaks marked' : 'Acceleration along the sweep, 15 Hz low-pass, each half-cycle’s peak marked'), x0, 8);
            const top = 20, bottom = h - 22, gap = 8, rh = (bottom - top - gap) / 2;
            const dur = hold ? SHOW_S : SHOW_MOVE_S;
            const X = t => x0 + (x1 - x0) * t / dur;
            // Holding rows share one scale, so equal shaking looks equal.
            // The scale counts the sensor noise too, so a hand with no force noise
            // still shows the floor instead of an empty panel.
            let shared = 0;
            if (hold) for (const l of rows) shared = Math.max(shared, Math.sqrt((l.first.sa / Math.sqrt(3)) ** 2 + SENSOR * SENSOR * HP_GAIN) * 3.5);
            rows.forEach((l, r) => {
                const y0 = top + r * (rh + gap), yHead = y0 + 7, py0 = y0 + 16, py1 = y0 + rh;
                // header
                ctx.font = c.font; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                let head;
                if (hold) head = narrow ? `${kg(l.load)} water: σa ${sig(l.sa)} m/s², σF ${sig(l.y)} N` : `${kg(l.load)} of water (${fx(l.m, 1)} kg in all, tremor near ${fx(l.fr, 1)} Hz): σa ${sig(l.sa)} m/s², σF ${sig(l.y)} N`;
                else head = narrow ? `${fx(l.f, 1)} Hz: peaks ${fx(l.x, 2)}, SD ${sig(l.y)} m/s²` : `${fx(l.f, 1)} Hz, predicted peak ${fx(l.apk, 2)} m/s²: measured ${fx(l.x, 2)} m/s², SD ${sig(l.y)} m/s² (${pct(l.y / l.x)})`;
                ctx.fillStyle = r === 0 ? c.third : c.second;
                ctx.fillText(head, x0, yHead);
                let ymax = hold ? shared : l.apk * 1.25;
                if (!hold) for (const pk of l.showPk) ymax = Math.max(ymax, Math.abs(pk[1]) * 1.1);
                const ytop = niceBelow(ymax * 0.95), step = ytop;
                const Y = v => (py0 + py1) / 2 - v / ymax * (py1 - py0) / 2;
                ctx.fillStyle = c.soft; ctx.fillRect(x0, py0, x1 - x0, py1 - py0);
                ctx.strokeStyle = c.line; ctx.lineWidth = 1;
                ctx.beginPath(); ctx.moveTo(x0, Math.round(Y(0)) + 0.5); ctx.lineTo(x1, Math.round(Y(0)) + 0.5); ctx.stroke();
                ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'middle';
                const tf = tickFmt(step);
                for (const v of [-ytop, 0, ytop]) {
                    ctx.fillText(tf(v), x0 - 5, Y(v));
                    ctx.beginPath(); ctx.moveTo(x0 - 3, Math.round(Y(v)) + 0.5); ctx.lineTo(x0, Math.round(Y(v)) + 0.5); ctx.stroke();
                }
                ctx.save();
                ctx.beginPath(); ctx.rect(x0, py0, x1 - x0, py1 - py0); ctx.clip();
                ctx.strokeStyle = r === 0 ? c.third : c.second; ctx.lineWidth = 1.2;
                ctx.beginPath();
                if (hold) {
                    const e = l.first.e, sa = l.first.sa / Math.sqrt(3);
                    for (let i = 0; i < NSHOW; i++) {
                        const x = X(i / FS), y = Y(sa * e.tz[i] + SENSOR * e.sz[i]);
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                } else {
                    for (let i = 0; i < l.show.length; i++) {
                        const x = X(i / FS), y = Y(l.show[i]);
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                }
                ctx.stroke();
                if (!hold) {
                    ctx.fillStyle = c.ink;
                    for (const [t, v] of l.showPk) { ctx.beginPath(); ctx.arc(X(t), Y(v), 2.6, 0, 2 * Math.PI); ctx.fill(); }
                    // the predicted peak, dashed
                    ctx.strokeStyle = c.muted; ctx.setLineDash([3, 3]); ctx.lineWidth = 1;
                    for (const v of [l.apk, -l.apk]) { ctx.beginPath(); ctx.moveTo(x0, Y(v)); ctx.lineTo(x1, Y(v)); ctx.stroke(); }
                    ctx.setLineDash([]);
                }
                ctx.restore();
            });
            ylabel(ctx, c, 'm/s²', 10, (top + bottom) / 2);
            // time axis
            ctx.strokeStyle = c.line; ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'top';
            const ts = hold ? 0.5 : 0.5;
            for (let t = 0; t <= dur + 1e-9; t += ts) {
                const x = X(t);
                ctx.beginPath(); ctx.moveTo(x, bottom); ctx.lineTo(x, bottom + 4); ctx.stroke();
                if (narrow && Math.abs(t - Math.round(t)) > 1e-9) continue;
                ctx.fillText(t === dur ? `${t} s` : String(t), Math.min(x, x1 - 10), bottom + 6);
            }
        }

        // ---- Bottom: sigma against mean, linear and log-log
        function drawPlots() {
            const { ctx, w, h } = cv.pl, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            const stacked = w < 560, gap = stacked ? 24 : 30;
            if (stacked) {
                const hh = (h - gap) / 2;
                drawLinear(ctx, c, { x: 0, y: 0, w, h: hh + 40 });
                drawLog(ctx, c, { x: 0, y: hh + 40 + gap, w, h: h - hh - 40 - gap });
            } else {
                const ww = Math.round((w - gap) * 0.56);
                drawLinear(ctx, c, { x: 0, y: 0, w: ww, h });
                drawLog(ctx, c, { x: ww + gap, y: 0, w: w - ww - gap, h });
            }
        }

        const userPoints = () => sim.mode === 'hold' ? rec.holds : [];

        function drawLinear(ctx, c, r) {
            const s = sim, f = s.fit, hold = s.mode === 'hold', lv = s.levels, p = s.p;
            const x0 = r.x + 46, x1 = r.x + r.w - 8;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(hold ? 'Noise against force' : 'Noise against effort', x0, r.y + 8);
            const items = [
                { kind: 'dot', color: c.ink, text: 'mean ± standard error' },
                { kind: 'line', color: c.accent, lw: 2, text: 'through the origin' },
                { kind: 'line', color: c.third, dash: [6, 4], text: 'with an intercept' },
                { kind: 'line', color: c.second, dash: [2, 3], lw: 2, text: 'power law' },
                { kind: 'line', color: c.muted, dash: [1, 4], lw: 1.2, text: 'true law' },
            ];
            const up = userPoints();
            if (up.length) items.push({ kind: 'diamond', color: c.ink, text: 'your holds' });
            const lh = legend(ctx, c, items, x0, r.y + 18, x1 - x0);
            const box = { x: x0, y: r.y + 18 + lh + 8, w: x1 - x0, h: 0 };
            box.h = r.y + r.h - 34 - box.y;
            const xTop = hold ? meff(LOAD_MAX) * G : (2 * Math.PI * F_HI) ** 2 * AMP;
            const xs = niceStep(xTop * 1.05, Math.max(3, Math.floor(box.w / 55)));
            const xmax = Math.ceil(xTop * 1.05 / xs) * xs;
            let top = 0;
            for (const l of lv) top = Math.max(top, l.y + l.se);
            for (const u of up) if (u.muF <= xmax) top = Math.max(top, u.sF);
            top = Math.max(top, f.k0 * xmax, f.s0 + f.k1 * xmax) * 1.08;
            if (!(top > 0)) top = 0.1;
            const ys = niceStep(top, Math.max(2, Math.floor(box.h / 26)));
            const ymax = Math.ceil(top / ys) * ys;
            const xt = [], yt = [];
            for (let v = 0; v <= xmax + 1e-9; v += xs) xt.push(v);
            for (let v = 0; v <= ymax + 1e-9; v += ys) yt.push(v);
            fitLeft(ctx, c, r, box, yt.map(tickFmt(ys)));
            const A = D.axes(ctx, box, { xmin: 0, xmax, ymin: 0, ymax, xticks: xt, yticks: yt, grid: true, xfmt: tickFmt(xs), yfmt: tickFmt(ys) });
            ylabel(ctx, c, hold ? 'σF, SD of force (N)' : 'SD of peak acceleration (m/s²)', r.x + 9, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText(hold ? 'μF, mean force (N)' : 'mean peak acceleration (m/s²)', box.x + box.w / 2, r.y + r.h - 1);

            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y, box.w, box.h); ctx.clip();
            const curve = (fn, col, dash, lw) => {
                ctx.strokeStyle = col; ctx.setLineDash(dash); ctx.lineWidth = lw; ctx.beginPath();
                const n = 120;
                for (let i = 0; i <= n; i++) { const x = xmax * Math.max(i, 0.02) / n, y = fn(x); if (i === 0) ctx.moveTo(A.x(x), A.y(y)); else ctx.lineTo(A.x(x), A.y(y)); }
                ctx.stroke(); ctx.setLineDash([]);
            };
            const tk = p.k / 100, ts0 = hold ? p.s0 : p.s0 / M_MOVE;
            curve(x => ts0 + tk * x, c.muted, [1, 4], 1.2);
            curve(x => f.s0 + f.k1 * x, c.third, [6, 4], 1.6);
            if (Number.isFinite(f.p)) curve(x => f.c * Math.pow(x, f.p), c.second, [2, 3], 2);
            curve(x => f.k0 * x, c.accent, [], 2);
            // points with standard errors
            ctx.strokeStyle = c.ink; ctx.fillStyle = c.ink; ctx.lineWidth = 1.2;
            for (const l of lv) {
                const x = A.x(l.x), ya = A.y(Math.max(0, l.y - l.se)), yb = A.y(l.y + l.se);
                ctx.beginPath(); ctx.moveTo(x, ya); ctx.lineTo(x, yb); ctx.moveTo(x - 3, ya); ctx.lineTo(x + 3, ya); ctx.moveTo(x - 3, yb); ctx.lineTo(x + 3, yb); ctx.stroke();
                ctx.beginPath(); ctx.arc(x, A.y(l.y), 3.5, 0, 2 * Math.PI); ctx.fill();
            }
            ctx.lineWidth = 1.4;
            for (const u of up) { diamond(ctx, A.x(u.muF), A.y(Math.min(u.sF, ymax)), 5); ctx.stroke(); }
            ctx.restore();
            ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'top';
            ctx.fillText(`k = ${pct(f.k0)}`, box.x + 8, box.y + 4);
        }

        function logTicks(lo, hi, maxN) {
            const out = [];
            for (let e = Math.floor(Math.log10(lo)) - 1; e <= Math.ceil(Math.log10(hi)) + 1; e++) {
                for (const m of [1, 2, 5]) { const v = m * 10 ** e; if (v >= lo * 0.999 && v <= hi * 1.001) out.push(v); }
            }
            if (out.length > maxN) return out.filter(v => Math.abs(Math.log10(v) - Math.round(Math.log10(v))) < 1e-9 || out.length <= maxN);
            if (out.length < 2) { for (let e = Math.floor(Math.log10(lo)); e <= Math.ceil(Math.log10(hi)); e++) for (const m of [3, 4, 6, 8]) { const v = m * 10 ** e; if (v >= lo && v <= hi) out.push(v); } out.sort((a, b) => a - b); }
            return out;
        }
        const logFmt = v => v >= 1 ? String(Math.round(v)) : minus(String(+v.toPrecision(1)));

        function drawLog(ctx, c, r) {
            const s = sim, f = s.fit, ci = s.boot.ci, hold = s.mode === 'hold', lv = s.levels;
            const x0 = r.x + 46, x1 = r.x + r.w - 8;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText('Log-log axes: the slope is p', x0, r.y + 8);
            const items = [
                { kind: 'line', color: c.second, dash: [2, 3], lw: 2, text: 'power law' },
                { kind: 'line', color: c.muted, dash: [6, 4], lw: 1.2, text: 'slope 1 and 0.5' },
            ];
            const lh = legend(ctx, c, items, x0, r.y + 18, x1 - x0);
            const box = { x: x0, y: r.y + 18 + lh + 8, w: x1 - x0, h: 0 };
            box.h = r.y + r.h - 34 - box.y;
            const pts = lv.filter(l => l.y > 0);
            ylabel(ctx, c, hold ? 'σF (N)' : 'SD (m/s²)', r.x + 9, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText(hold ? 'μF (N), log scale' : 'mean peak (m/s²), log scale', box.x + box.w / 2, r.y + r.h - 1);
            if (pts.length < 2) {
                ctx.strokeStyle = c.muted; ctx.strokeRect(box.x + 0.5, box.y + 0.5, box.w, box.h);
                ctx.fillStyle = c.muted; ctx.textBaseline = 'middle';
                ctx.fillText('No noise left to plot on log axes', box.x + box.w / 2, box.y + box.h / 2);
                return;
            }
            const xa = hold ? 4 : 1.5, xb = hold ? 30 : 25;
            let ylo = Infinity, yhi = 0;
            for (const l of pts) { ylo = Math.min(ylo, l.y); yhi = Math.max(yhi, l.y); }
            const gm = Math.sqrt(ylo * yhi), half = Math.max(Math.sqrt(yhi / ylo) * 1.8, 3.2);
            ylo = gm / half; yhi = gm * half;
            const L = Math.log10;
            const yTicks = logTicks(ylo, yhi, Math.max(3, Math.floor(box.h / 24)));
            fitLeft(ctx, c, r, box, yTicks.map(logFmt));
            const A = D.axes(ctx, box, {
                xmin: L(xa), xmax: L(xb), ymin: L(ylo), ymax: L(yhi), grid: true,
                xticks: logTicks(xa, xb, 6).map(L), yticks: yTicks.map(L),
                xfmt: v => logFmt(10 ** v), yfmt: v => logFmt(10 ** v),
            });
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y, box.w, box.h); ctx.clip();
            // reference slopes through the middle point of the data
            let mx = 0, my = 0;
            for (const l of pts) { mx += L(l.x); my += L(l.y); }
            mx /= pts.length; my /= pts.length;
            ctx.strokeStyle = c.muted; ctx.setLineDash([6, 4]); ctx.lineWidth = 1.2;
            for (const sl of [1, 0.5]) {
                ctx.beginPath(); ctx.moveTo(A.x(L(xa)), A.y(my + sl * (L(xa) - mx))); ctx.lineTo(A.x(L(xb)), A.y(my + sl * (L(xb) - mx))); ctx.stroke();
            }
            ctx.setLineDash([]);
            if (Number.isFinite(f.p)) {
                ctx.strokeStyle = c.second; ctx.setLineDash([2, 3]); ctx.lineWidth = 2;
                ctx.beginPath(); ctx.moveTo(A.x(L(xa)), A.y(L(f.c) + f.p * L(xa))); ctx.lineTo(A.x(L(xb)), A.y(L(f.c) + f.p * L(xb))); ctx.stroke();
                ctx.setLineDash([]);
            }
            ctx.strokeStyle = c.ink; ctx.fillStyle = c.ink; ctx.lineWidth = 1.2;
            for (const l of pts) {
                const x = A.x(L(l.x)), ya = A.y(L(Math.max(ylo, l.y - l.se))), yb = A.y(L(l.y + l.se));
                ctx.beginPath(); ctx.moveTo(x, ya); ctx.lineTo(x, yb); ctx.moveTo(x - 3, ya); ctx.lineTo(x + 3, ya); ctx.moveTo(x - 3, yb); ctx.lineTo(x + 3, yb); ctx.stroke();
                ctx.beginPath(); ctx.arc(x, A.y(L(l.y)), 3.5, 0, 2 * Math.PI); ctx.fill();
            }
            ctx.restore();
            // labels for the reference lines at the right edge
            ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'bottom';
            const yr1 = A.y(my + (L(xb) - mx)), yr5 = A.y(my + 0.5 * (L(xb) - mx));
            if (yr1 > box.y + 12) ctx.fillText('1', box.x + box.w - 3, yr1 - 2);
            if (yr5 > box.y + 12 && yr5 < box.y + box.h - 4) ctx.fillText('0.5', box.x + box.w - 3, yr5 - 2);
            ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'top';
            const pText = Number.isFinite(f.p) ? `p = ${fx(f.p, 2)}` + (ci && ci.p ? ` (${fx(ci.p[0], 2)} to ${fx(ci.p[1], 2)})` : '') : '';
            ctx.fillText(pText, box.x + 8, box.y + 4);
        }

        // ---- Optional: the reader's own holds from the phone's motion sensor.
        // Nothing is read until a button is pressed; nothing is stored or sent.
        const recBtn = $('#demo-a10-record'), floorBtn = $('#demo-a10-floor'), clearBtn = $('#demo-a10-clear'), recOut = $('#demo-a10-rec-out');
        D.slider(root, 'demo-a10-recload', v => v.toFixed(1) + ' kg', v => { P.recLoad = v; });
        P.recLoad = +$('#demo-a10-recload').value;
        const recTimes = { settle: 3, hold: HOLD_S, floor: FLOOR_S };
        const rec = { holds: [], floor: null, run: null, msg: '' };
        const recLabels = { hold: recBtn.textContent, floor: floorBtn.textContent };

        function recText() {
            const lines = [];
            if (rec.msg) lines.push(rec.msg);
            if (rec.floor !== null) lines.push(`Your floor: ${sig(rec.floor)} m/s².`);
            if (rec.holds.length) {
                const hs = rec.holds.map(u => `${u.load.toFixed(1)} kg: σa ${sig(u.sa)} m/s², σF ${sig(u.sF)} N`);
                lines.push(`Your holds (${rec.holds.length}): ${hs.join('; ')}.`);
                const loads = new Set(rec.holds.map(u => u.load));
                if (loads.size >= 2) {
                    const n = rec.holds.length, f = fit(rec.holds.map(u => u.muF), rec.holds.map(u => u.sF), n);
                    let t = `Your line through the origin: k = ${pct(f.k0)}.`;
                    if (loads.size >= 3) t += ` With an intercept: σ₀ = ${sig(f.s0)} N, slope ${pct(f.k1)}.` + (Number.isFinite(f.p) ? ` Power law p = ${fx(f.p, 2)}.` : '');
                    else t += ' Record a third load for the intercept and the power law.';
                    lines.push(t);
                } else lines.push('Record at least two more loads to fit a line.');
                if (rec.floor === null) lines.push('No floor recorded yet, so none was subtracted.');
            }
            if (!lines.length) lines.push('No recordings yet.');
            recOut.textContent = lines.join(' ');
            clearBtn.hidden = !(rec.holds.length || rec.floor !== null);
        }

        function stopRun(message) {
            const r = rec.run;
            if (!r) return;
            window.removeEventListener('devicemotion', r.onMotion);
            clearInterval(r.timer);
            rec.run = null;
            recBtn.textContent = recLabels.hold; floorBtn.textContent = recLabels.floor;
            recBtn.disabled = false; floorBtn.disabled = false;
            if (message) { rec.msg = message; recText(); D.say(root, message); }
        }

        async function startRun(kind) {
            if (rec.run) { stopRun(rec.run.kind === kind ? 'Recording stopped.' : ''); return; }
            if (typeof window.DeviceMotionEvent === 'undefined') { rec.msg = 'This browser does not give pages a motion sensor. Try a phone.'; recText(); D.say(root, rec.msg); return; }
            if (!window.isSecureContext) { rec.msg = 'The motion sensor needs a secure (https) page.'; recText(); D.say(root, rec.msg); return; }
            if (typeof DeviceMotionEvent.requestPermission === 'function') {
                try {
                    const answer = await DeviceMotionEvent.requestPermission();
                    if (answer !== 'granted') { rec.msg = 'Permission for the motion sensor was not given.'; recText(); D.say(root, rec.msg); return; }
                } catch (e) { rec.msg = 'The motion sensor could not be opened.'; recText(); D.say(root, rec.msg); return; }
            }
            const dur = kind === 'floor' ? recTimes.floor : recTimes.hold;
            const run = { kind, load: P.recLoad, dur, data: [], events: 0, valid: 0, t0: performance.now(), phase: 'settle', recStart: 0 };
            run.onMotion = e => {
                run.events++;
                const a = e.accelerationIncludingGravity;
                if (!a || a.x === null || a.x === undefined) return;
                run.valid++;
                if (run.phase === 'rec') run.data.push(e.timeStamp, a.x, a.y, a.z);
            };
            rec.run = run;
            (kind === 'floor' ? floorBtn : recBtn).textContent = 'Stop';
            (kind === 'floor' ? recBtn : floorBtn).disabled = true;
            window.addEventListener('devicemotion', run.onMotion);
            const startMsg = kind === 'floor' ? `Put the phone flat on the table. Recording the floor for ${dur} s after ${recTimes.settle} s.` : `Get into position. Recording a ${dur} s hold with ${run.load.toFixed(1)} kg after ${recTimes.settle} s.`;
            rec.msg = startMsg; recText(); D.say(root, startMsg);
            run.timer = setInterval(() => {
                const el = (performance.now() - run.t0) / 1000;
                if (el > 1.5 && run.valid === 0) { stopRun(run.events ? 'The motion sensor sent no readings: this device may not have one (most laptops do not).' : 'No motion readings arrived: this device may not have a motion sensor (most laptops do not).'); return; }
                if (run.phase === 'settle') {
                    if (el >= recTimes.settle) { run.phase = 'rec'; run.recStart = performance.now(); }
                    else { rec.msg = `Starting in ${Math.ceil(recTimes.settle - el)} s...`; recText(); }
                } else {
                    const left = run.dur - (performance.now() - run.recStart) / 1000;
                    if (left <= 0) { finishRun(run); return; }
                    rec.msg = `Recording: ${Math.ceil(left)} s left. Hold still.`; recText();
                }
            }, 200);
        }

        function finishRun(run) {
            const data = run.data;
            stopRun('');
            const res = analyzeRecording(data, run.dur);
            let msg;
            if (res.error) msg = res.error;
            else if (run.kind === 'floor') {
                rec.floor = res.sigma;
                msg = `Floor recorded at about ${Math.round(res.fs)} samples per second: ${sig(res.sigma)} m/s².`;
            } else {
                const sa = rec.floor !== null ? Math.sqrt(Math.max(0, res.sigma ** 2 - rec.floor ** 2)) : res.sigma;
                const m = meff(run.load);
                rec.holds.push({ load: run.load, sa, sF: m * sa, muF: m * G });
                msg = `Hold recorded with ${run.load.toFixed(1)} kg at about ${Math.round(res.fs)} samples per second: σa ${sig(sa)} m/s², σF ${sig(m * sa)} N.`;
            }
            if (!res.error && Math.abs(res.g - G) > 1.5) msg += ` The mean reading was ${fx(res.g, 1)} m/s², not about 9.8, so check the result.`;
            if (!res.error && res.uneven) msg += ' Some readings were missing (the screen may have locked), so this one is less reliable.';
            rec.msg = msg; recText(); D.say(root, msg);
            if (run.kind === 'hold' && !res.error && P.mode !== 'hold') { mode.set('hold'); P.mode = 'hold'; syncMode(); schedule(); }
            else if (sim) drawAll();
        }

        // Resample to an even grid, high-pass each axis at 2 Hz (zero-phase),
        // drop the ends, and combine the three axes.
        function analyzeRecording(data, dur) {
            const n = data.length / 4;
            if (n < 20) return { error: 'Too few readings arrived to analyze.' };
            const t = new Float64Array(n);
            for (let i = 0; i < n; i++) t[i] = data[4 * i];
            const dts = [];
            for (let i = 1; i < n; i++) dts.push(t[i] - t[i - 1]);
            dts.sort((a, b) => a - b);
            const dt = dts[dts.length >> 1];
            if (!(dt > 0)) return { error: 'The readings had no usable time stamps.' };
            const fs = 1000 / dt;
            if (fs < 20) return { error: `Readings came only ${Math.round(fs)} times a second, too slowly for tremor.` };
            const uneven = dts.filter(d => d > 2.5 * dt).length > 0.02 * dts.length;
            const span = (t[n - 1] - t[0]) / 1000, m = Math.floor(span * fs);
            const trim = Math.min(TRIM_S, dur / 5);
            if (span < 2 * trim + 1) return { error: 'The recording was too short to analyze.' };
            const hp = biquad('hp', HP_FC, fs, Math.SQRT1_2);
            const k0 = Math.round(trim * fs), k1 = m - k0;
            let v = 0, gsum = 0;
            const x = new Float64Array(m);
            for (let ax = 1; ax <= 3; ax++) {
                let j = 0;
                for (let i = 0; i < m; i++) {
                    const ti = t[0] + i * 1000 / fs;
                    while (j < n - 2 && t[j + 1] < ti) j++;
                    const a = data[4 * j + ax], b = data[4 * (j + 1) + ax], w = Math.min(1, Math.max(0, (ti - t[j]) / ((t[j + 1] - t[j]) || 1)));
                    x[i] = a + (b - a) * w;
                }
                let mean = 0; for (let i = 0; i < m; i++) mean += x[i];
                gsum += (mean / m) ** 2;
                filtfilt(hp, x);
                let mm = 0; for (let i = k0; i < k1; i++) mm += x[i];
                mm /= k1 - k0;
                let ss = 0; for (let i = k0; i < k1; i++) ss += (x[i] - mm) ** 2;
                v += ss / (k1 - k0 - 1);
            }
            return { sigma: Math.sqrt(v), fs, g: Math.sqrt(gsum), uneven };
        }

        recBtn.addEventListener('click', () => startRun('hold'));
        floorBtn.addEventListener('click', () => startRun('floor'));
        clearBtn.addEventListener('click', () => {
            rec.holds = []; rec.floor = null; rec.msg = 'Your recordings were cleared.';
            recText(); D.say(root, rec.msg);
            clearBtn.hidden = true;
            recBtn.focus();
            if (sim) drawAll();
        });
        recText();

        schedule(false);

        // For checking from the console or a test.
        window.demoA10 = { stats, P, recTimes, rec, analyzeRecording, get sim() { return sim; } };
    }
})();
