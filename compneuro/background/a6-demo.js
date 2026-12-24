/*
 * A6 "Try it": decoding a direction of motion from N tuned Poisson neurons.
 *
 * The model on the page:
 *   f_i(theta) = r0 + rmax exp[kappa (cos(theta - theta_i) - 1)]
 *   n_i ~ Poisson(f_i(theta) T), preferred directions evenly spaced,
 *   rmax = 30 spikes/s, T = 0.2 s, r0 = 2 spikes/s and kappa = 2 by default.
 * Two decoders:
 *   population vector   atan2(sum n_i sin theta_i, sum n_i cos theta_i)
 *   maximum likelihood   argmax sum n_i log f_i(theta) - T sum f_i(theta)
 * and the Cramer-Rao bound 1 / sqrt(I_F), I_F = T sum f_i'^2 / f_i.
 * Optional shared noise, as in "When neurons share their noise": input noise,
 * one shift delta per trial that every neuron sees, so the population encodes
 * theta + delta (the second half of the minimum, which sets the floor), or a
 * gamma distributed gain (mean 1) on every rate (one of the stretch's other
 * correlations). The decoders never see either.
 *
 * Angles live on a lattice of L = 16384 steps per circle (0.022 degrees), so
 * the tuning curve, its log and derivatives are lookups. L is a multiple of
 * every N, so each neuron's preferred direction is a lattice point too.
 * Maximum likelihood: the log likelihood on a 256-point grid (N <= 32), or on
 * a window around the population vector (N = 64, 128), or starting at the
 * population vector (N >= 256), then Newton steps with the analytic
 * derivatives to the lattice point at the peak, so there is no grid floor.
 * A trial with no spikes at all gets a random guess from both decoders, and
 * the population vector also guesses when its arrows cancel exactly.
 *
 * The error curve uses 500 trials per population size, each with a fresh
 * true direction, and is computed over several animation frames.
 * Plain canvas, no libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a6', init);

    function init(root, D) {
        const L = 16384, MASK = L - 1, TWO_PI = 2 * Math.PI, IDX = L / TWO_PI, DEG = 180 / Math.PI;
        const RMAX = 30, T = 0.2, M_TRIALS = 500;
        const NS = [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024];
        const CHANCE = 360 / Math.sqrt(12);                 // RMS error of a uniform random guess, degrees
        const $ = s => root.querySelector(s);
        const readout = $('#demo-a6-readout');
        const cv = {
            trial: D.canvas($('#demo-a6-trial'), w => Math.round(w < 480 ? 310 : Math.min(300, Math.max(250, w * 0.42)))),
            curve: D.canvas($('#demo-a6-curve'), w => Math.round(w < 480 ? 360 : Math.min(380, Math.max(310, w * 0.6)))),
        };

        const stats = { tablesMs: 0, drawMs: 0, trialMs: 0, firstFrameMs: 0, lastFrameMs: 0, curveMs: 0, frames: 0 };
        const P = { k: 6, theta: 90, kappa: 2, r0: 2, delta: 2, gain: 0.2, mode: 'independent', seed: 1 };
        const fmtN = n => n.toLocaleString('en-US');
        const fwhm = k => { const a = 1 - Math.LN2 / k; return a <= -1 ? 360 : 2 * Math.acos(a) * DEG; };

        // ---- Controls
        D.slider(root, 'demo-a6-n', v => fmtN(NS[v]), v => { P.k = v; schedule(); });
        D.slider(root, 'demo-a6-theta', v => `${v}°`, v => { P.theta = v; schedule(); });
        D.slider(root, 'demo-a6-kappa', v => `${v} (${fwhm(v).toFixed(0)}° wide)`, v => { P.kappa = v; schedule(); });
        D.slider(root, 'demo-a6-r0', v => `${v} spikes/s`, v => { P.r0 = v; schedule(); });
        // Moving a shared-noise slider also selects its kind of noise, so both stay usable by keyboard.
        D.slider(root, 'demo-a6-delta', v => `${v}°`, v => { P.delta = v; pickMode('input'); schedule(); });
        D.slider(root, 'demo-a6-gain', v => v.toFixed(2), v => { P.gain = v; pickMode('gain'); schedule(); });
        P.k = +$('#demo-a6-n').value; P.theta = +$('#demo-a6-theta').value; P.kappa = +$('#demo-a6-kappa').value;
        P.r0 = +$('#demo-a6-r0').value; P.delta = +$('#demo-a6-delta').value; P.gain = +$('#demo-a6-gain').value;
        const modeSeg = D.seg($('#demo-a6-mode'), v => { P.mode = v; schedule(); });
        P.mode = modeSeg.value || 'independent';
        function pickMode(m) { if (P.mode !== m) { P.mode = m; modeSeg.set(m); } }
        $('#demo-a6-new').addEventListener('click', () => { P.seed++; schedule(); });

        // ---- Lookup tables for one (kappa, r0)
        const COS = new Float64Array(L), SIN = new Float64Array(L);
        for (let j = 0; j < L; j++) { COS[j] = Math.cos(j / L * TWO_PI); SIN[j] = Math.sin(j / L * TWO_PI); }
        let tb = null;
        function tables(kappa, r0) {
            if (tb && tb.kappa === kappa && tb.r0 === r0) return tb;
            const tStart = performance.now();
            const F = new Float64Array(L), LF = new Float64Array(L), E = new Float64Array(L);
            const F1 = new Float64Array(L), F2 = new Float64Array(L), A1 = new Float64Array(L), A2 = new Float64Array(L);
            let info = 0;
            for (let j = 0; j < L; j++) {
                const c = COS[j], s = SIN[j], g = Math.exp(kappa * (c - 1));
                const f = r0 + RMAX * g, f1 = -RMAX * kappa * s * g, f2 = RMAX * g * (kappa * kappa * s * s - kappa * c);
                F[j] = f; LF[j] = Math.log(f); E[j] = Math.exp(-f * T); F1[j] = f1; F2[j] = f2;
                A1[j] = f1 / f; A2[j] = f2 / f - (f1 / f) * (f1 / f);
                info += f1 * f1 / f;
            }
            // Fisher information of one neuron, averaged over directions, per radian squared.
            info = T * info / L;
            // For each N, the summed rate and its derivatives as a function of theta,
            // which repeat every L / N lattice steps.
            const S = {};
            for (const N of NS) {
                const Pn = L / N, s0 = new Float64Array(Pn), s1 = new Float64Array(Pn), s2 = new Float64Array(Pn);
                for (let q = 0; q < Pn; q++) {
                    let a = 0, b = 0, d = 0;
                    for (let i = 0; i < N; i++) { const j = (q - i * Pn) & MASK; a += F[j]; b += F1[j]; d += F2[j]; }
                    s0[q] = a; s1[q] = b; s2[q] = d;
                }
                S[N] = { s0, s1, s2 };
            }
            tb = { kappa, r0, F, LF, E, A1, A2, info, S };
            stats.tablesMs = performance.now() - tStart;
            return tb;
        }

        // ---- One trial: Poisson counts by inversion (one uniform per neuron).
        function draw(t, N, encIdx, gain, rand, counts) {
            const Pn = L / N;
            let tot = 0;
            for (let i = 0; i < N; i++) {
                const j = (encIdx - i * Pn) & MASK;
                let lam, p;
                if (gain === 1) { lam = t.F[j] * T; p = t.E[j]; } else { lam = t.F[j] * T * gain; p = Math.exp(-lam); }
                const u = rand();
                let k = 0, cdf = p;
                while (u > cdf && k < 400) { k++; p *= lam / k; cdf += p; }
                counts[i] = k; tot += k;
            }
            return tot;
        }
        function popVector(N, counts) {
            const Pn = L / N;
            let x = 0, y = 0;
            for (let i = 0; i < N; i++) { const n = counts[i]; if (n) { x += n * COS[i * Pn]; y += n * SIN[i * Pn]; } }
            // The arrows cancel (atan2(0, 0)). Test with a tolerance: cos and sin of
            // 90 and 180 degrees are not exactly 0 in floating point, so two equal
            // counts at 0 and 180 degrees would otherwise always point at 90.
            let tot = 0;
            for (let i = 0; i < N; i++) tot += counts[i];
            if (Math.abs(x) < 1e-9 * tot && Math.abs(y) < 1e-9 * tot) return -1;
            let a = Math.atan2(y, x); if (a < 0) a += TWO_PI;
            return Math.round(a * IDX) & MASK;
        }
        const nzI = new Int32Array(1024), nzN = new Int32Array(1024);
        function logL(t, N, q, m) {
            const Pn = L / N;
            let s = 0;
            for (let k = 0; k < m; k++) s += nzN[k] * t.LF[(q - nzI[k] * Pn) & MASK];
            return s - T * t.S[N].s0[q % Pn];
        }
        function maxLik(t, N, counts, pvIdx) {
            let m = 0;
            for (let i = 0; i < N; i++) if (counts[i]) { nzI[m] = i; nzN[m] = counts[i]; m++; }
            const G = 256, gs = L / G, Pn = L / N, S = t.S[N];
            let best = pvIdx, bestV = -Infinity;
            if (N <= 32 || pvIdx < 0) {
                for (let g = 0; g < G; g++) { const v = logL(t, N, g * gs, m); if (v > bestV) { bestV = v; best = g * gs; } }
            } else if (N <= 128) {
                const c0 = Math.round(pvIdx / gs);
                for (let d = -24; d <= 24; d++) { const q = ((c0 + d) * gs) & MASK; const v = logL(t, N, q, m); if (v > bestV) { bestV = v; best = q; } }
            }
            // Newton steps on the lattice, with the analytic first and second derivatives.
            const maxStep = 3 / 360 * L;
            let x = best;
            for (let it = 0; it < 24; it++) {
                const qi = ((Math.round(x) % L) + L) % L;
                let d1 = 0, d2 = 0;
                for (let k = 0; k < m; k++) { const j = (qi - nzI[k] * Pn) & MASK; d1 += nzN[k] * t.A1[j]; d2 += nzN[k] * t.A2[j]; }
                const r = qi % Pn;
                d1 -= T * S.s1[r]; d2 -= T * S.s2[r];
                let step = d2 < 0 ? -d1 / d2 * IDX : Math.sign(d1) * maxStep;
                step = Math.max(-maxStep, Math.min(maxStep, step));
                x = qi + step;
                if (Math.abs(step) < 0.5) break;
            }
            return ((Math.round(x) % L) + L) % L;
        }
        // Gamma with mean 1 and the given SD (Marsaglia and Tsang; shape >= 1 here).
        function gammaGain(rand, gauss, sd) {
            if (sd <= 0) return 1;
            const shape = 1 / (sd * sd), d = shape - 1 / 3, c = 1 / Math.sqrt(9 * d);
            for (;;) {
                let x, v;
                do { x = gauss(); v = 1 + c * x; } while (v <= 0);
                v = v * v * v;
                const u = rand();
                if (u < 1 - 0.0331 * x * x * x * x || Math.log(u) < 0.5 * x * x + d * (1 - v + Math.log(v))) return d * v / shape;
            }
        }
        const wrapDeg = dIdx => { let d = ((dIdx % L) + L) % L; if (d >= L / 2) d -= L; return d / L * 360; };
        const toIdx = deg => Math.round(deg / 360 * L);

        // Shared noise for one trial, from its own random stream.
        function sharedNoise(p, noiseRand, noiseGauss) {
            if (p.mode === 'input') return { shift: toIdx(noiseGauss() * p.delta), gain: 1 };
            if (p.mode === 'gain') return { shift: 0, gain: gammaGain(noiseRand, noiseGauss, p.gain) };
            return { shift: 0, gain: 1 };
        }

        // ---- The trial shown in the top panel
        const counts1 = new Int32Array(1024);
        let shown = null;
        function runShown() {
            const t = tables(P.kappa, P.r0), N = NS[P.k];
            const rand = D.rng(P.seed * 7919 + 3), nr = D.rng(P.seed * 104729 + 11), ng = D.gauss(nr);
            const th = toIdx(P.theta) & MASK, sh = sharedNoise(P, nr, ng);
            const enc = (th + sh.shift) & MASK;
            const counts = new Int32Array(N);
            const tot = draw(t, N, enc, sh.gain, rand, counts);
            counts1.set(counts);
            let pv, ml;
            const g = D.rng(P.seed * 31 + 7);
            let cancel = false;
            if (tot === 0) { pv = Math.floor(g() * L); ml = Math.floor(g() * L); }
            else {
                pv = popVector(N, counts); ml = maxLik(t, N, counts, pv);
                if (pv < 0) { cancel = true; pv = Math.floor(g() * L); }
            }
            shown = { N, th, enc, gain: sh.gain, shift: sh.shift, counts, tot, pv, ml, cancel, mode: P.mode, kappa: P.kappa, r0: P.r0 };
        }

        // ---- The error curve, over population sizes, computed in pieces
        const curves = { main: null, ref: null };
        function curveKey(p, mode) {
            const extra = mode === 'input' ? p.delta : mode === 'gain' ? p.gain : '';
            return `${mode}|${p.kappa}|${p.r0}|${extra}|${p.seed}`;
        }
        function newCurve(mode) {
            return {
                key: curveKey(P, mode), p: { ...P, mode }, kIdx: 0, trial: 0, done: false,
                sumPV: new Float64Array(NS.length), sumML: new Float64Array(NS.length),
                silent: new Float64Array(NS.length), rms: { pv: new Float64Array(NS.length).fill(NaN), ml: new Float64Array(NS.length).fill(NaN), silent: new Float64Array(NS.length) },
                streams: null,
            };
        }
        const countsBuf = new Int32Array(1024);
        // Advance one curve until the deadline. Returns true when finished.
        function advance(cu, deadline) {
            const t = tables(cu.p.kappa, cu.p.r0);
            while (cu.kIdx < NS.length) {
                const N = NS[cu.kIdx];
                if (!cu.streams) {
                    // The same true directions and Poisson draws in every mode (common random numbers).
                    const base = cu.p.seed * 1000003 + N * 7919;
                    const nr = D.rng(base + 5);
                    cu.streams = { rand: D.rng(base + 17), nr, ng: D.gauss(nr), guess: D.rng(base + 29) };
                }
                const st = cu.streams;
                while (cu.trial < M_TRIALS) {
                    const th = Math.floor(st.rand() * L);
                    const sh = sharedNoise(cu.p, st.nr, st.ng);
                    const tot = draw(t, N, (th + sh.shift) & MASK, sh.gain, st.rand, countsBuf);
                    let a, b;
                    if (tot === 0) { cu.silent[cu.kIdx]++; a = Math.floor(st.guess() * L); b = Math.floor(st.guess() * L); }
                    else {
                        a = popVector(N, countsBuf); b = maxLik(t, N, countsBuf, a);
                        // The arrows cancel exactly (atan2(0, 0)): the population vector has no answer, so it guesses.
                        if (a < 0) a = Math.floor(st.guess() * L);
                    }
                    const ea = wrapDeg(a - th), eb = wrapDeg(b - th);
                    cu.sumPV[cu.kIdx] += ea * ea; cu.sumML[cu.kIdx] += eb * eb;
                    cu.trial++;
                    if ((cu.trial & 7) === 0 && performance.now() > deadline) return false;
                }
                cu.rms.pv[cu.kIdx] = Math.sqrt(cu.sumPV[cu.kIdx] / M_TRIALS);
                cu.rms.ml[cu.kIdx] = Math.sqrt(cu.sumML[cu.kIdx] / M_TRIALS);
                cu.rms.silent[cu.kIdx] = cu.silent[cu.kIdx] / M_TRIALS;
                cu.kIdx++; cu.trial = 0; cu.streams = null;
                if (performance.now() > deadline) break;
            }
            cu.done = cu.kIdx >= NS.length;
            return cu.done;
        }
        // What is on screen: the last finished values for any size not yet recomputed.
        let shownCurve = null, shownRef = null;
        function merged(cu, prev) {
            if (!cu) return prev;
            if (cu.done || !prev) return cu.rms;
            const out = { pv: prev.pv.slice(), ml: prev.ml.slice(), silent: prev.silent.slice() };
            for (let k = 0; k < cu.kIdx; k++) { out.pv[k] = cu.rms.pv[k]; out.ml[k] = cu.rms.ml[k]; out.silent[k] = cu.rms.silent[k]; }
            return out;
        }

        // ---- Scheduling. Input is coalesced to one update per animation frame,
        // which redraws the trial at once. The error curve is computed in
        // slices of about 8 ms between frames, and only while the figure is on
        // screen and the tab is visible; each finished slice asks for a redraw.
        let raf = 0, visible = true, announce = false, lastTrialKey = '', curveStart = 0;
        const working = () => visible && !document.hidden;
        const allDone = () => !!(curves.main && curves.main.done && (!curves.ref || curves.ref.done));
        function schedule(user = true) {
            if (user) announce = true;
            if (!raf) raf = requestAnimationFrame(step);
        }
        function work(budget) {
            const deadline = performance.now() + budget;
            if (!curves.main.done) advance(curves.main, deadline);
            if (curves.main.done && curves.ref && !curves.ref.done) advance(curves.ref, deadline);
            return allDone();
        }
        const chan = new MessageChannel();
        let pumping = false;
        chan.port1.onmessage = () => {
            pumping = false;
            if (!working() || allDone()) return;
            work(8);
            schedule(false); // the next frame draws this slice and asks for the next one
        };
        function pump() { if (!pumping) { pumping = true; chan.port2.postMessage(0); } }

        // Curves are kept by their parameters, so going back to a setting is instant.
        const cache = new Map();
        function getCurve(mode) {
            const key = curveKey(P, mode);
            let cu = cache.get(key);
            if (cu) { cache.delete(key); cache.set(key, cu); return cu; }
            cu = newCurve(mode);
            cache.set(key, cu);
            if (cache.size > 16) cache.delete(cache.keys().next().value);
            return cu;
        }
        function step() {
            raf = 0;
            const t0 = performance.now();
            const trialKey = `${P.k}|${P.theta}|${P.kappa}|${P.r0}|${P.delta}|${P.gain}|${P.mode}|${P.seed}`;
            const trialChanged = trialKey !== lastTrialKey;
            if (trialChanged) { runShown(); lastTrialKey = trialKey; }
            stats.trialMs = performance.now() - t0;
            const prevMain = curves.main, prevRef = curves.ref;
            curves.main = getCurve(P.mode);
            curves.ref = P.mode === 'independent' ? null : getCurve('independent');
            const changed = curves.main !== prevMain || curves.ref !== prevRef;
            if (changed && !allDone()) curveStart = t0;
            if (changed && working() && !allDone()) work(8);
            const done = allDone();
            if (done) { shownCurve = curves.main.rms; shownRef = curves.ref ? curves.ref.rms : null; }
            else if (!D.reduceMotion) {
                shownCurve = merged(curves.main, shownCurve);
                shownRef = curves.ref ? merged(curves.ref, shownRef) : null;
            }
            const td = performance.now();
            if (trialChanged) drawTrial();
            drawCurve();
            stats.drawMs = performance.now() - td;
            const text = summary(done);
            readout.textContent = text;
            const ms = performance.now() - t0;
            stats.lastFrameMs = ms; stats.frames++;
            if (changed || trialChanged) stats.firstFrameMs = ms;
            if (!done) { if (working()) pump(); }
            else {
                if (curveStart) { stats.curveMs = performance.now() - curveStart; curveStart = 0; }
                if (announce) { announce = false; D.say(root, text); }
            }
        }
        if ('IntersectionObserver' in window) {
            new IntersectionObserver(es => { visible = es[0].isIntersecting; if (visible) schedule(false); }, { rootMargin: '200px' }).observe(root);
        }
        document.addEventListener('visibilitychange', () => { if (!document.hidden) schedule(false); });
        D.onChange(() => drawAll());

        // ---- Text
        const deg = v => !isFinite(v) ? 'n/a' : v >= 100 ? `${v.toFixed(0)}°` : `${v.toFixed(1)}°`;
        const signed = v => (v > 0.05 ? '+' : v < -0.05 ? '−' : '') + Math.abs(v).toFixed(1) + '°';
        const dirDeg = idx => (idx / L * 360).toFixed(1) + '°';
        const crDeg = N => DEG / Math.sqrt(N * tables(P.kappa, P.r0).info);
        function summary(done) {
            const s = shown, N = s.N;
            let text = `Trial shown: ${fmtN(N)} neuron${N > 1 ? 's' : ''}, true direction ${P.theta}°`;
            if (s.mode === 'input') text += ` (input noise moved it ${signed(wrapDeg(s.shift))})`;
            if (s.mode === 'gain') text += ` (shared gain ${s.gain.toFixed(2)})`;
            if (s.tot === 0) text += `, no spikes at all, so both decoders guess at random. `;
            else text += `, ${fmtN(s.tot)} spike${s.tot === 1 ? "" : "s"}. Population vector ${s.cancel ? 'undefined (the arrows cancel), so a random guess, ' : ''}${dirDeg(s.pv)} (error ${signed(wrapDeg(s.pv - s.th))}), maximum likelihood ${dirDeg(s.ml)} (error ${signed(wrapDeg(s.ml - s.th))}). `;
            if (!done) return text + `Computing the error curve over ${M_TRIALS} trials per size...`;
            const k = P.k, last = NS.length - 1, r = shownCurve;
            text += `RMS error over ${M_TRIALS} trials with ${fmtN(N)}: population vector ${deg(r.pv[k])}, maximum likelihood ${deg(r.ml[k])}, bound ${deg(crDeg(N))}`;
            if (r.silent[k] > 0) text += ` (${Math.round(r.silent[k] * 100)}% of trials silent)`;
            if (k !== last) text += `; with 1,024: ${deg(r.pv[last])}, ${deg(r.ml[last])}, bound ${deg(crDeg(1024))}`;
            text += '.';
            if (P.mode === 'input') text += ` Expected with input noise: ${deg(Math.sqrt(P.delta * P.delta + crDeg(1024) ** 2))} at 1,024 neurons, falling toward the floor, ${P.delta}°, as N grows.`;
            if (P.mode !== 'independent' && shownRef) text += ` Independent noise at 1,024: ${deg(shownRef.ml[last])}.`;
            return text;
        }

        // ---- Drawing helpers
        function ylabel(ctx, c, text, x, yMid) {
            ctx.save(); ctx.translate(x, yMid); ctx.rotate(-Math.PI / 2);
            ctx.fillStyle = c.muted; ctx.font = c.font; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
            ctx.fillText(text, 0, 0); ctx.restore();
        }
        function marker(ctx, kind, x, y, r) {
            ctx.beginPath();
            if (kind === 'square') ctx.rect(x - r, y - r, 2 * r, 2 * r);
            else if (kind === 'down') { ctx.moveTo(x - r * 1.2, y - r); ctx.lineTo(x + r * 1.2, y - r); ctx.lineTo(x, y + r); ctx.closePath(); }
            else ctx.arc(x, y, r, 0, TWO_PI);
            ctx.fill();
        }
        // Legend items laid out left to right, wrapping. Returns the height used.
        function legend(ctx, c, items, x, y, maxW, drawIt) {
            ctx.font = c.font;
            let cx = x, cy = y;
            const lh = 15;
            for (const it of items) {
                const w = 20 + ctx.measureText(it.text).width + 12;
                if (cx > x && cx + w - 12 > x + maxW) { cx = x; cy += lh; }
                if (drawIt) {
                    const my = cy + 6;
                    ctx.save();
                    ctx.strokeStyle = it.color; ctx.fillStyle = it.color; ctx.lineWidth = it.lw || 1.6;
                    if (it.alpha) ctx.globalAlpha = it.alpha;
                    if (it.kind === 'bar') ctx.fillRect(cx + 4, my - 5, 8, 10);
                    else if (it.kind === 'vline') { ctx.beginPath(); ctx.moveTo(cx + 8, my - 6); ctx.lineTo(cx + 8, my + 6); ctx.setLineDash(it.dash || []); ctx.stroke(); }
                    else {
                        ctx.setLineDash(it.dash || []);
                        ctx.beginPath(); ctx.moveTo(cx, my); ctx.lineTo(cx + 16, my); ctx.stroke();
                        ctx.setLineDash([]);
                        if (it.mark) marker(ctx, it.mark, cx + 8, my, 3);
                    }
                    ctx.restore();
                    ctx.fillStyle = c.muted; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                    ctx.fillText(it.text, cx + 20, my);
                }
                cx += w;
            }
            return cy + lh - y;
        }

        // ---- Top panel: one trial's counts over preferred direction
        function drawTrial() {
            const { ctx, w, h } = cv.trial, c = D.colors(), s = shown;
            ctx.clearRect(0, 0, w, h);
            if (!s) return;
            const t = tables(s.kappa, s.r0), N = s.N;
            const x0 = 40, x1 = w - 16;
            ctx.font = c.font;
            ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(`One trial: spike counts of ${fmtN(N)} neuron${N > 1 ? 's' : ''} in ${T} s`, x0, 7);
            const items = [
                { kind: 'bar', color: c.third, text: 'count' },
                { kind: 'line', color: c.ink, dash: [4, 3], lw: 1.2, text: 'mean count f(θ)T' },
                { kind: 'vline', color: c.ink, lw: 1.5, text: 'true θ' },
            ];
            if (s.mode === 'input') items.push({ kind: 'vline', color: c.muted, dash: [3, 3], text: 'encoded θ + δ' });
            items.push({ kind: 'line', color: c.accent, mark: 'down', lw: 0, text: 'population vector' });
            items.push({ kind: 'line', color: c.second, mark: 'down', lw: 0, text: 'max. likelihood' });
            const lh = legend(ctx, c, items, x0, 16, x1 - x0, true);
            const box = { x: x0, y: 16 + lh + 22, w: x1 - x0, h: 0 };
            box.h = h - 34 - box.y;
            let cmax = 0;
            for (let i = 0; i < N; i++) if (s.counts[i] > cmax) cmax = s.counts[i];
            const peak = (s.r0 + RMAX) * T;
            const top = Math.max(cmax + 0.5, peak * 1.05), fit = Math.max(2, Math.floor(box.h / 22));
            const ystep = [1, 2, 5, 10, 20, 50].find(v => top / v <= fit) || 100;
            const ymax = Math.max(4, Math.ceil(top / ystep) * ystep);
            const yt = []; for (let v = 0; v <= ymax; v += ystep) yt.push(v);
            const narrow = box.w < 330;
            const A = D.axes(ctx, box, {
                xmin: 0, xmax: 360, ymin: 0, ymax, grid: true,
                xticks: narrow ? [0, 90, 180, 270, 360] : [0, 45, 90, 135, 180, 225, 270, 315, 360], yticks: yt,
                xfmt: v => v + '°',
            });
            ylabel(ctx, c, 'spike count', 9, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('preferred direction of the neuron, θᵢ', box.x + box.w / 2, h - 1);
            // bars
            const bw = Math.max(1, Math.min(14, box.w / N * 0.7));
            ctx.fillStyle = c.third;
            for (let i = 0; i < N; i++) {
                const n = s.counts[i];
                if (!n) continue;
                const xd = i * 360 / N, x = A.x(xd), y = A.y(n);
                ctx.fillRect(x - bw / 2, y, bw, A.y(0) - y);
                if (xd === 0) { ctx.globalAlpha = 0.45; ctx.fillRect(A.x(360) - bw / 2, y, bw / 2, A.y(0) - y); ctx.globalAlpha = 1; }
            }
            // the mean count over preferred directions, for the true direction (no shared noise)
            ctx.strokeStyle = c.ink; ctx.lineWidth = 1.2; ctx.setLineDash([4, 3]);
            ctx.beginPath();
            for (let d = 0; d <= 360; d += 2) {
                const j = (s.th - toIdx(d)) & MASK, y = A.y(t.F[j] * T);
                if (d === 0) ctx.moveTo(A.x(d), y); else ctx.lineTo(A.x(d), y);
            }
            ctx.stroke(); ctx.setLineDash([]);
            // true, encoded and decoded directions
            const xAt = idx => A.x(idx / L * 360);
            ctx.strokeStyle = c.ink; ctx.lineWidth = 1.5;
            ctx.beginPath(); ctx.moveTo(xAt(s.th), box.y); ctx.lineTo(xAt(s.th), box.y + box.h); ctx.stroke();
            if (s.mode === 'input') {
                ctx.strokeStyle = c.muted; ctx.lineWidth = 1.2; ctx.setLineDash([3, 3]);
                ctx.beginPath(); ctx.moveTo(xAt(s.enc), box.y); ctx.lineTo(xAt(s.enc), box.y + box.h); ctx.stroke(); ctx.setLineDash([]);
            }
            // the two estimates, one row each just above the plot
            ctx.fillStyle = c.accent; marker(ctx, 'down', xAt(s.pv), box.y - 15, 4);
            ctx.fillStyle = c.second; marker(ctx, 'down', xAt(s.ml), box.y - 5, 4);
            if (s.tot === 0) {
                const msg = 'no spikes on this trial: both decoders guess', tw = ctx.measureText(msg).width;
                const mx = box.x + box.w / 2, my = box.y + 14;
                ctx.fillStyle = c.surface; ctx.fillRect(mx - tw / 2 - 4, my - 8, tw + 8, 16);
                ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
                ctx.fillText(msg, mx, my);
            }
        }

        // ---- Bottom panel: RMS error against N, log-log
        const LOGY_MIN = Math.log10(0.3), LOGY_MAX = Math.log10(250);
        function drawCurve() {
            const { ctx, w, h } = cv.curve, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            const x0 = 46, x1 = w - 16, top = 14;
            ctx.font = c.font;
            ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(`Error against population size, ${M_TRIALS} trials each`, x0, top + 7);
            const items = [
                { kind: 'line', color: c.accent, mark: 'dot', text: 'population vector' },
                { kind: 'line', color: c.second, mark: 'square', text: 'maximum likelihood' },
                { kind: 'line', color: c.ink, lw: 1.2, text: 'Cramér-Rao bound' },
            ];
            if (P.mode === 'input') items.push({ kind: 'line', color: c.ink, dash: [5, 3], lw: 1.2, text: 'bound with input noise' });
            if (P.mode !== 'independent') items.push({ kind: 'line', color: c.second, alpha: 0.55, text: 'independent noise' });
            items.push({ kind: 'line', color: c.muted, dash: [2, 3], lw: 1.2, text: 'chance' });
            const lh = legend(ctx, c, items, x0, top + 16, x1 - x0, true);
            const box = { x: x0, y: top + 16 + lh + 8, w: x1 - x0, h: 0 };
            box.h = h - 34 - box.y;
            const narrow = box.w < 330;
            const ytk = narrow ? [0.3, 1, 3, 10, 30, 100] : [0.5, 1, 2, 5, 10, 20, 50, 100];
            const A = D.axes(ctx, box, {
                xmin: -0.3, xmax: 10.3, ymin: LOGY_MIN, ymax: LOGY_MAX, grid: true,
                xticks: narrow ? [0, 2, 4, 6, 8, 10] : [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
                xfmt: v => fmtN(2 ** v),
                yticks: ytk.map(Math.log10), yfmt: v => { const r = 10 ** v; return (r < 1 ? r.toFixed(1) : r.toFixed(0)) + '°'; },
            });
            ylabel(ctx, c, 'RMS error', 9, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('number of neurons, N (log scale)', box.x + box.w / 2, h - 1);
            const X = N => A.x(Math.log2(N)), Y = v => A.y(Math.log10(Math.max(0.2, Math.min(300, v))));
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y - 4, box.w, box.h + 4); ctx.clip();
            // the size shown in the top panel
            const Nsel = NS[P.k];
            ctx.fillStyle = c.soft; ctx.fillRect(X(Nsel) - 7, box.y, 14, box.h);
            // chance
            ctx.strokeStyle = c.muted; ctx.lineWidth = 1.2; ctx.setLineDash([2, 3]);
            ctx.beginPath(); ctx.moveTo(box.x, Y(CHANCE)); ctx.lineTo(box.x + box.w, Y(CHANCE)); ctx.stroke();
            // the bound, and the bound plus the input noise
            const t = tables(P.kappa, P.r0);
            const cr = N => DEG / Math.sqrt(N * t.info);
            ctx.setLineDash([]); ctx.strokeStyle = c.ink; ctx.lineWidth = 1.2;
            ctx.beginPath();
            for (let e = -0.3; e <= 10.31; e += 0.1) { const N = 2 ** e; if (e < -0.25) ctx.moveTo(A.x(e), Y(cr(N))); else ctx.lineTo(A.x(e), Y(cr(N))); }
            ctx.stroke();
            if (P.mode === 'input') {
                ctx.setLineDash([5, 3]);
                ctx.beginPath();
                for (let e = -0.3; e <= 10.31; e += 0.1) { const v = Math.sqrt(P.delta * P.delta + cr(2 ** e) ** 2); if (e < -0.25) ctx.moveTo(A.x(e), Y(v)); else ctx.lineTo(A.x(e), Y(v)); }
                ctx.stroke(); ctx.setLineDash([]);
            }
            const series = (arr, color, mark, alpha, lw) => {
                ctx.save();
                ctx.globalAlpha = alpha; ctx.strokeStyle = color; ctx.fillStyle = color; ctx.lineWidth = lw;
                ctx.beginPath();
                let on = false;
                for (let k = 0; k < NS.length; k++) {
                    const v = arr[k];
                    if (!isFinite(v)) { on = false; continue; }
                    if (on) ctx.lineTo(X(NS[k]), Y(v)); else ctx.moveTo(X(NS[k]), Y(v));
                    on = true;
                }
                ctx.stroke();
                if (mark) for (let k = 0; k < NS.length; k++) if (isFinite(arr[k])) marker(ctx, mark, X(NS[k]), Y(arr[k]), mark === 'square' ? 2.6 : 3);
                ctx.restore();
            };
            if (shownRef) { series(shownRef.pv, c.accent, null, 0.55, 1.4); series(shownRef.ml, c.second, null, 0.55, 1.4); }
            if (shownCurve) { series(shownCurve.pv, c.accent, 'dot', 1, 1.6); series(shownCurve.ml, c.second, 'square', 1, 1.6); }
            ctx.restore();
            // labels on the lines
            ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'bottom';
            ctx.fillText('chance', box.x + box.w - 2, Y(CHANCE) - 2);
            if (P.mode === 'input' && P.delta > 0) {
                ctx.strokeStyle = c.muted; ctx.setLineDash([1, 3]); ctx.lineWidth = 1;
                ctx.beginPath(); ctx.moveTo(box.x, Y(P.delta)); ctx.lineTo(box.x + box.w, Y(P.delta)); ctx.stroke(); ctx.setLineDash([]);
                ctx.textAlign = 'left'; ctx.textBaseline = 'top';
                ctx.fillText(`floor, σδ = ${P.delta}°`, box.x + 4, Y(P.delta) + 2);
            }
            if (!allDone()) {
                ctx.fillStyle = c.muted; ctx.textAlign = 'left'; ctx.textBaseline = 'bottom';
                ctx.fillText('computing...', box.x + 6, box.y + box.h - 4);
            }
        }

        function drawAll() { drawTrial(); drawCurve(); }

        // For checking from the console or a test.
        window.A6Demo = {
            get stats() { return { ...stats }; },
            get params() { return { ...P }; },
            get shown() { return shown; },
            get curve() { return shownCurve; },
            get ref() { return shownRef; },
            get done() { return !raf && allDone(); },
            bound: N => DEG / Math.sqrt(N * tables(P.kappa, P.r0).info),
        };

        schedule(false);
    }
})();
