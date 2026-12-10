/*
 * A7 "Try it": the drift-diffusion model of a two-choice decision.
 *
 * The model on the page, with Ratcliff's scaling s = 0.1 and time in seconds:
 *   dx = v dt + s dW, starting at z = a/2, absorbing bounds at a (correct)
 *   and 0 (error), RT = decision time + T_er.
 * Simulated exactly as "Building it" says: Euler steps of 0.1 ms,
 *   x[n+1] = x[n] + v dt + s sqrt(dt) xi[n],
 * stopping at the first step with x >= a or x <= 0. A trial still undecided
 * after 10 s is dropped (it never happens at these settings).
 *
 * Two levels of difficulty share a and T_er and have their own drift, which is
 * the fit the assignment asks for. The lines over the histograms are the
 * model's exact first-passage distribution, from the large-time series for a
 * Wiener process between two absorbing bounds (z = a/2):
 *   P(error, T <= t) = P_e - (pi s^2/a^2) e^(-v a / 2s^2) sum_k k sin(k pi/2) e^(-lam_k t) / lam_k
 *   lam_k = v^2 / 2s^2 + k^2 pi^2 s^2 / 2a^2,
 * the same with e^(+v a / 2s^2) and P_c for the correct bound, binned with the
 * histogram's edges. P_c and the mean decision time are the page's formulas.
 * The readout applies EZ-diffusion (Wagenmakers and colleagues, 2007) to the
 * simulated trials, as a student would to their own.
 *
 * The simulation is split over animation frames (about 9 ms of work a frame),
 * so a slider move redraws the formulas at once and the histograms fill in.
 * Moving T_er only shifts the stored decision times, so it needs no new run.
 *
 * Optional: a 60-trial two-choice task (more flickering dots left or right of
 * a line, F or J), whose reaction times can then be shown against the model.
 * The responses live in this closure only; nothing is stored or sent.
 * Plain canvas, no libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a7', init);

    function init(root, D) {
        const S = 0.1, S2 = S * S, DT = 1e-4, NOISE = S * Math.sqrt(DT), MAX_STEPS = Math.round(10 / DT);
        const NS = [50, 100, 200, 500, 1000, 2000];
        const K_PATHS = 8, PATH_EVERY = 10;                 // example paths per level, kept every 1 ms
        const LEVEL = ['Hard', 'Easy'];
        const REF_A = [0.08, 0.16];                         // the page's hurried and careful bounds
        const FAST = 0.2, SLOW = 3;                         // cutoffs for the keyboard run, s
        const BUDGET = 9;                                   // ms of simulation per frame
        const $ = s => root.querySelector(s);
        const readout = $('#demo-a7-readout');
        const fmtN = n => n.toLocaleString('en-US');

        const cv = {
            paths: D.canvas($('#demo-a7-paths'), w => w < 480 ? 244 : Math.min(300, Math.max(244, w * 0.34))),
            hist: D.canvas($('#demo-a7-hist'), w => w < 560 ? 530 : Math.min(350, Math.max(300, w * 0.4))),
            curve: D.canvas($('#demo-a7-curve'), w => w < 560 ? 450 : Math.min(290, Math.max(250, w * 0.33))),
        };

        const P = { v: [0.10, 0.25], a: 0.12, ter: 0.35, k: 3, seed: 1, pathSeed: 1, view: 'sim' };
        const stats = { recomputeMs: 0, firstFrameMs: 0, simMs: 0, simWallMs: 0, simFrames: 0, frames: 0, drawMs: 0 };

        // ---- Controls
        const sl = {
            vh: D.slider(root, 'demo-a7-vh', v => `${v.toFixed(2)} per s`, v => { P.v[0] = v; changed(true); }),
            ve: D.slider(root, 'demo-a7-ve', v => `${v.toFixed(2)} per s`, v => { P.v[1] = v; changed(true); }),
            a: D.slider(root, 'demo-a7-a', v => v.toFixed(2) + (v <= 0.085 ? ', hurried' : v >= 0.155 ? ', careful' : ''), v => { P.a = v; changed(true); }),
            ter: D.slider(root, 'demo-a7-ter', v => `${v.toFixed(2)} s`, v => { P.ter = v; changed(false); }),
            n: D.slider(root, 'demo-a7-n', v => fmtN(NS[v]), v => { P.k = v; changed(true); }),
        };
        P.v = [sl.vh.value, sl.ve.value]; P.a = sl.a.value; P.ter = sl.ter.value; P.k = sl.n.value;
        const mineBtn = root.querySelector('#demo-a7-view [data-value="mine"]');
        const viewSeg = D.seg($('#demo-a7-view'), v => { P.view = v; syncView(); changed(false); });
        function syncView() { sl.n.input.disabled = P.view === 'mine'; }
        $('#demo-a7-new').addEventListener('click', () => { P.seed++; P.pathSeed++; changed(true); });
        const pauseBtn = $('#demo-a7-pause');
        let paused = false;
        pauseBtn.addEventListener('click', () => {
            paused = !paused;
            pauseBtn.textContent = paused ? 'Play' : 'Pause';
            if (paused) { sweep.t0 = null; sweep.upto = Infinity; drawPaths(); }
            else sweep.holdUntil = 0;
            kick();
        });
        const syncMotion = () => { pauseBtn.hidden = D.reduceMotion; };
        syncMotion();

        // ---- The model's formulas
        const pcOf = (v, a) => 1 / (1 + Math.exp(-v * a / S2));
        const tdecOf = (v, a) => Math.abs(v) < 1e-9 ? a * a / (4 * S2) : a / (2 * v) * Math.tanh(v * a / (2 * S2));
        // Cumulative probability of finishing by decision time t at each bound.
        function cdf(t, v, a) {
            if (t <= 5e-4) return [0, 0];
            const pc = pcOf(v, a), base = v * v / (2 * S2), q = Math.PI * Math.PI * S2 / (2 * a * a);
            let sum = 0;
            for (let k = 1; k < 800; k += 2) {
                const lam = base + q * k * k, e = Math.exp(-lam * t);
                sum += ((k & 3) === 1 ? k : -k) * e / lam;
                if (lam * t > 36) break;
            }
            const c = Math.PI * S2 / (a * a), h = v * a / (2 * S2);
            return [Math.max(0, pc - c * Math.exp(h) * sum), Math.max(0, 1 - pc - c * Math.exp(-h) * sum)];
        }
        function ez(pc, mrt, vrt, n) {
            if (!(n >= 2) || !(vrt > 0)) return null;
            const fixed = pc >= 1;
            const p = fixed ? 1 - 1 / (2 * n) : pc;
            if (p <= 0.5) return null;
            const L = Math.log(p / (1 - p));
            const v = S * Math.pow(L * (p * p * L - p * L + p - 0.5) / vrt, 0.25);
            const a = S2 * L / v;
            return { v, a, ter: mrt - tdecOf(v, a), fixed };
        }

        // ---- Simulation, split over frames
        let sim = null;
        function newSim() {
            const n = NS[P.k];
            sim = {
                n, done: 0, v: P.v.slice(), a: P.a,
                dt: [new Float32Array(n), new Float32Array(n)], hit: [new Int8Array(n), new Int8Array(n)],
                rand: [0, 1].map(c => D.rng(P.seed * 7919 + c * 104729 + 13)),
                start: performance.now(), ms: 0, frames: 0,
            };
        }
        // Steps until a bound: positive at the correct bound, negative at the error bound, 0 if undecided.
        // The standard normal numbers come in pairs from the polar method, written
        // inline because this loop is nearly all of the demo's work.
        function trial(rand, v, a) {
            const dv = v * DT;
            let x = a / 2, n = 0;
            for (;;) {
                let u, w, q;
                do { u = 2 * rand() - 1; w = 2 * rand() - 1; q = u * u + w * w; } while (q >= 1 || q === 0);
                const m = NOISE * Math.sqrt(-2 * Math.log(q) / q);
                x += dv + u * m; n++;
                if (x >= a) return n;
                if (x <= 0) return -n;
                x += dv + w * m; n++;
                if (x >= a) return n;
                if (x <= 0) return -n;
                if (n >= MAX_STEPS) return 0;
            }
        }
        function simWork(budget) {
            const t0 = performance.now();
            while (sim.done < sim.n) {
                const i = sim.done;
                for (let c = 0; c < 2; c++) {
                    const r = trial(sim.rand[c], sim.v[c], sim.a);
                    sim.hit[c][i] = Math.sign(r);
                    sim.dt[c][i] = Math.abs(r) * DT;
                }
                sim.done++;
                if (performance.now() - t0 > budget) break;
            }
            sim.ms += performance.now() - t0; sim.frames++;
            if (sim.done >= sim.n) { stats.simMs = sim.ms; stats.simWallMs = performance.now() - sim.start; stats.simFrames = sim.frames; }
        }

        // Example paths, separate from the histogram trials. Kept every 1 ms.
        let paths = null;
        function makePaths() {
            paths = [0, 1].map(c => {
                const g = D.gauss(D.rng(P.pathSeed * 31337 + c * 1009 + 5));
                const v = P.v[c], a = P.a, dv = v * DT, out = [];
                for (let k = 0; k < K_PATHS; k++) {
                    const xs = [a / 2];
                    let x = a / 2, n = 0, hit = 0;
                    for (;;) {
                        x += dv + NOISE * g(); n++;
                        if (x >= a) { hit = 1; break; }
                        if (x <= 0) { hit = -1; break; }
                        if (n >= MAX_STEPS) break;
                        if (n % PATH_EVERY === 0) xs.push(x);
                    }
                    out.push({ xs: Float32Array.from(xs), end: n * DT, hit });
                }
                return out;
            });
        }

        // ---- Data shown as bars and points: simulated trials, or the reader's run
        function dataset() {
            if (P.view === 'mine' && run.data) return run.data.lv;
            const n = sim.done;
            return [0, 1].map(c => {
                const cor = [], err = [];
                let lapses = 0;
                for (let i = 0; i < n; i++) {
                    const h = sim.hit[c][i], rt = sim.dt[c][i] + P.ter;
                    if (h > 0) cor.push(rt); else if (h < 0) err.push(rt); else lapses++;
                }
                return summarize(cor, err, 0, lapses);
            });
        }
        function summarize(cor, err, fast, lapses) {
            const n = cor.length + err.length;
            const mean = xs => xs.length ? xs.reduce((s, x) => s + x, 0) / xs.length : NaN;
            const varOf = (xs, m) => xs.length > 1 ? xs.reduce((s, x) => s + (x - m) * (x - m), 0) / (xs.length - 1) : NaN;
            const all = cor.concat(err), m = mean(all), mc = mean(cor);
            const d = { cor, err, n, fast, lapses, pc: n ? cor.length / n : NaN, mrt: m, sdrt: Math.sqrt(varOf(all, m)), mrtC: mc, mrtE: mean(err), vrtC: varOf(cor, mc) };
            d.ez = n ? ez(d.pc, mc, d.vrtC, n) : null;
            return d;
        }

        // ---- What the formulas say for the current sliders, and the time axis
        function niceUp(x, steps) { for (const s of steps) if (s >= x - 1e-12) return s; return steps[steps.length - 1]; }
        // In the simulated view the model depends only on the sliders, so it is
        // kept between the redraws made while trials stream in.
        let modelKey = '', modelMemo = null;
        function model(data) {
            const mine = P.view === 'mine' && run.data;
            const key = mine ? '' : [P.v[0], P.v[1], P.a, P.ter, P.k].join();
            if (key && key === modelKey) return modelMemo;
            modelKey = key; modelMemo = computeModel(data);
            return modelMemo;
        }
        function computeModel(data) {
            const a = P.a, ter = P.ter;
            const lv = P.v.map(v => ({ v, pc: pcOf(v, a), td: tdecOf(v, a) }));
            // Decision-time quantiles from the exact distribution, by bisection.
            const quant = (L, p) => { let lo = 0, hi = 12; for (let i = 0; i < 32; i++) { const m = (lo + hi) / 2, c = cdf(m, L.v, a); if (c[0] + c[1] >= p) hi = m; else lo = m; } return hi; };
            let q = 0.2, spread = 0;
            for (const L of lv) { const q99 = quant(L, 0.99); q = Math.max(q, q99); spread = Math.max(spread, q99 - quant(L, 0.01)); }
            let tmax = ter + q;
            if (P.view === 'mine' && run.data) for (const d of run.data.lv) for (const x of d.cor.concat(d.err)) tmax = Math.max(tmax, x);
            tmax = Math.min(5, Math.max(1, Math.ceil(tmax * 4 - 1e-9) / 4));
            // Bins sized to the spread of the decision times, not to the axis, so a
            // fast, narrow distribution still gets a dozen or more bins; the count
            // follows the trials there will be, so bins stay put while trials stream in.
            const nData = P.view === 'mine' && run.data ? Math.max(1, Math.min(...data.map(d => d.n || 0))) : NS[P.k];
            const target = nData <= 60 ? 12 : nData <= 200 ? 18 : nData <= 1000 ? 26 : 34;
            let span = spread;
            if (P.view === 'mine' && run.data) for (const d of data) { const xs = d.cor.concat(d.err); if (xs.length > 1) span = Math.max(span, Math.max(...xs) - Math.min(...xs)); }
            const STEPS = [0.005, 0.01, 0.02, 0.025, 0.04, 0.05, 0.1, 0.2, 0.25, 0.5];
            const bw = Math.max(niceUp(span / target, STEPS), niceUp(tmax / 120, STEPS));
            const nb = Math.ceil(tmax / bw - 1e-9);
            for (const L of lv) {
                L.cor = new Float64Array(nb); L.err = new Float64Array(nb);
                let c0 = 0, e0 = 0;
                for (let j = 0; j < nb; j++) {
                    const [c1, e1] = cdf((j + 1) * bw - ter, L.v, a);
                    L.cor[j] = Math.max(0, c1 - c0); L.err[j] = Math.max(0, e1 - e0); c0 = c1; e0 = e1;
                }
            }
            return { a, ter, tmax, bw, nb, lv };
        }

        // ---- Drawing helpers
        const timeTicks = tmax => { const st = tmax > 2.6 ? 1 : tmax > 1.3 ? 0.5 : 0.25; const out = []; for (let t = 0; t <= tmax + 1e-9; t += st) out.push(+t.toFixed(2)); return out; };
        const secFmt = () => t => String(+t.toFixed(2));
        // An axis title centered under the tick labels.
        function xTitle(ctx, box, s, c) { ctx.font = c.font; text(ctx, s, box.x + box.w / 2, box.y + box.h + 20, 'center', 'top', c.muted); }
        function niceStep(span, target) {
            const raw = span / target, p = Math.pow(10, Math.floor(Math.log10(raw))), m = raw / p;
            return (m < 1.5 ? 1 : m < 3.5 ? 2 : m < 7.5 ? 5 : 10) * p;
        }
        function tickList(lo, hi, step) { const out = []; for (let t = Math.ceil(lo / step - 1e-9) * step; t <= hi + 1e-9; t += step) out.push(+t.toFixed(10)); return out; }
        function text(ctx, s, x, y, align, base, color, bg) {
            ctx.textAlign = align; ctx.textBaseline = base;
            if (bg) {
                const w = ctx.measureText(s).width, x0 = align === 'right' ? x - w : align === 'center' ? x - w / 2 : x;
                const y0 = base === 'top' ? y : base === 'bottom' ? y - 13 : y - 7;
                ctx.fillStyle = bg; ctx.fillRect(x0 - 2, y0 - 1, w + 4, 15);
            }
            ctx.fillStyle = color; ctx.fillText(s, x, y);
        }
        // Lay out legend items [{label, draw(ctx, x, y)}] in rows that fit the width.
        function legend(ctx, items, x0, y0, maxW) {
            let x = x0, y = y0;
            for (const it of items) {
                const w = 22 + ctx.measureText(it.label).width;
                if (x > x0 && x + w > x0 + maxW) { x = x0; y += 16; }
                it.draw(ctx, x, y + 7);
                ctx.textAlign = 'left'; ctx.textBaseline = 'middle'; ctx.fillStyle = it.color; ctx.fillText(it.label, x + 20, y + 7);
                x += w + 14;
            }
            return y + 16;
        }
        const levelColor = c => c === 0 ? 'second' : 'third';
        const swatchLine = (col, dash, lw) => (ctx, x, y) => { ctx.save(); ctx.strokeStyle = col; ctx.lineWidth = lw || 2; ctx.setLineDash(dash || []); ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + 16, y); ctx.stroke(); ctx.restore(); };
        const swatchBox = (col, alpha) => (ctx, x, y) => { ctx.save(); ctx.globalAlpha = alpha; ctx.fillStyle = col; ctx.fillRect(x + 2, y - 5, 12, 10); ctx.restore(); };

        // ---- Panel 1: example paths
        const sweep = { t0: null, upto: Infinity, holdUntil: 0 };
        let M = null, data = null;
        function drawPaths() {
            const { ctx, w, h } = cv.paths, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            ctx.font = c.font;
            const lg = [0, 1].map(k => ({ label: `${LEVEL[k].toLowerCase()}, v = ${P.v[k].toFixed(2)}`, color: c.ink, draw: swatchLine(c[levelColor(k)]) }));
            const top = legend(ctx, lg, 46, 2, w - 56) + 4;
            const box = { x: 46, y: top, w: w - 46 - 18, h: h - top - 36 };
            const YMAX = 0.25, xt = timeTicks(M.tmax);
            const ax = D.axes(ctx, box, { xmin: 0, xmax: M.tmax, ymin: 0, ymax: YMAX, xticks: xt, yticks: [0, 0.1, 0.2], xfmt: secFmt(xt), yfmt: v => v.toFixed(1) });
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x, box.y - 2, box.w + 2, box.h + 4); ctx.clip();
            // Non-decision time
            ctx.fillStyle = c.soft; ctx.fillRect(ax.x(0) + 1, box.y, ax.x(P.ter) - ax.x(0) - 1, box.h);
            ctx.font = c.font;
            const ndW = ax.x(P.ter) - ax.x(0);
            const ndt = ctx.measureText('non-decision').width + 8 < ndW ? 'non-decision' : ctx.measureText('Ter').width + 6 < ndW ? 'Ter' : '';
            if (ndt) text(ctx, ndt, (ax.x(0) + ax.x(P.ter)) / 2, box.y + 4, 'center', 'top', c.muted);
            // Bounds
            const yA = ax.y(P.a), y0 = ax.y(0);
            ctx.strokeStyle = c.ink; ctx.lineWidth = 1.5;
            ctx.beginPath(); ctx.moveTo(ax.x(P.ter), yA); ctx.lineTo(box.x + box.w, yA); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(ax.x(P.ter), y0 - 0.5); ctx.lineTo(box.x + box.w, y0 - 0.5); ctx.stroke();
            ctx.setLineDash([3, 3]); ctx.strokeStyle = c.muted; ctx.lineWidth = 1;
            ctx.beginPath(); ctx.moveTo(ax.x(P.ter), ax.y(P.a / 2)); ctx.lineTo(box.x + box.w, ax.y(P.a / 2)); ctx.stroke();
            ctx.setLineDash([]);
            // Paths
            const upto = Math.min(sweep.upto, M.tmax), span = ax.x(PATH_EVERY * DT) - ax.x(0);
            ctx.lineWidth = 1.1; ctx.lineJoin = 'round';
            for (let k = 0; k < 2; k++) {
                const col = c[levelColor(k)];
                for (const p of paths[k]) {
                    const tEnd = P.ter + p.end, last = Math.min(p.xs.length - 1, Math.floor((upto - P.ter) / (PATH_EVERY * DT)));
                    if (last < 0) continue;
                    ctx.strokeStyle = col; ctx.globalAlpha = 0.85;
                    ctx.beginPath();
                    const x0 = ax.x(P.ter);
                    const stride = Math.max(1, Math.floor(0.7 / Math.max(span, 1e-6)));  // about one point per pixel
                    ctx.moveTo(x0, ax.y(p.xs[0]));
                    for (let i = stride; i <= last; i += stride) ctx.lineTo(x0 + i * span, ax.y(p.xs[i]));
                    const done = tEnd <= upto;
                    if (done && p.hit) ctx.lineTo(ax.x(tEnd), p.hit > 0 ? yA : y0);
                    ctx.stroke();
                    ctx.globalAlpha = 1;
                    if (done && p.hit) { ctx.fillStyle = col; ctx.beginPath(); ctx.arc(ax.x(tEnd), p.hit > 0 ? yA : y0, 3, 0, 2 * Math.PI); ctx.fill(); }
                }
            }
            ctx.restore();
            ctx.font = c.font;
            // The correct bound's label sits above its line, or below it when the line is near the top.
            const aAbove = yA - 17 >= box.y;
            text(ctx, `correct bound, a = ${P.a.toFixed(2)}`, box.x + box.w - 2, aAbove ? yA - 3 : yA + 4, 'right', aAbove ? 'bottom' : 'top', c.ink, c.surface);
            text(ctx, 'error bound, 0', box.x + box.w - 2, y0 - 4, 'right', 'bottom', c.ink, c.surface);
            if (ctx.measureText('start a/2').width + 8 <= ax.x(P.ter) - box.x) text(ctx, 'start a/2', ax.x(P.ter) - 4, ax.y(P.a / 2), 'right', 'middle', c.muted);
            xTitle(ctx, box, 'time from stimulus onset (s)', c);
            ctx.save(); ctx.translate(11, box.y + box.h / 2); ctx.rotate(-Math.PI / 2); ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillStyle = c.muted; ctx.fillText('evidence x', 0, 0); ctx.restore();
            if (sweep.upto < M.tmax) {
                ctx.strokeStyle = c.accent; ctx.globalAlpha = 0.6;
                ctx.beginPath(); ctx.moveTo(ax.x(sweep.upto) + 0.5, box.y); ctx.lineTo(ax.x(sweep.upto) + 0.5, box.y + box.h); ctx.stroke();
                ctx.globalAlpha = 1;
            }
        }

        // ---- Panel 2: the histograms
        function drawHist() {
            const { ctx, w, h } = cv.hist, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            ctx.font = c.font;
            const src = P.view === 'mine' && run.data ? 'your trials' : 'simulated trials';
            const top = legend(ctx, [
                { label: `bars: ${src}`, color: c.ink, draw: swatchBox(c.muted, 0.5) },
                { label: 'line: model', color: c.ink, draw: swatchLine(c.ink, null, 1.5) },
            ], 46, 2, w - 56) + 2;
            const wide = w >= 560;
            const boxes = wide
                ? [0, 1].map(k => { const gw = (w - 52 - 18 - 50) / 2; return { x: 52 + k * (gw + 50), y: top + 34, w: gw, h: h - top - 34 - 36 }; })
                : [0, 1].map(k => { const ph = (h - top) / 2; return { x: 52, y: top + k * ph + 34, w: w - 52 - 18, h: ph - 34 - 38 }; });
            // Shared scale: proportion of all trials in a bin, correct up, errors down.
            const counts = data.map(d => {
                const cor = new Float64Array(M.nb), err = new Float64Array(M.nb);
                let over = 0;
                for (const x of d.cor) { const j = Math.floor(x / M.bw); if (j < M.nb) cor[j]++; else over++; }
                for (const x of d.err) { const j = Math.floor(x / M.bw); if (j < M.nb) err[j]++; else over++; }
                if (d.n) for (let j = 0; j < M.nb; j++) { cor[j] /= d.n; err[j] /= d.n; }
                return { cor, err, over };
            });
            let up = 0, dn = 0;
            for (let k = 0; k < 2; k++) for (let j = 0; j < M.nb; j++) {
                up = Math.max(up, M.lv[k].cor[j], counts[k].cor[j]);
                dn = Math.max(dn, M.lv[k].err[j], counts[k].err[j]);
            }
            up = Math.max(up, 0.01) * 1.08; dn = Math.max(dn * 1.08, up * 0.3);
            const step = niceStep(up + dn, 5);
            const yticks = tickList(-dn, up, step);
            for (let k = 0; k < 2; k++) {
                const box = boxes[k], L = M.lv[k], d = data[k], col = c[levelColor(k)];
                const pcTxt = d.n ? `${(100 * d.pc).toFixed(1)}% correct` : 'no trials yet';
                ctx.font = c.font;
                text(ctx, `${LEVEL[k]}, v = ${P.v[k].toFixed(2)}: ${pcTxt}`, box.x, box.y - 20, 'left', 'bottom', c.ink);
                let sub = d.n ? `mean RT ${d.mrtC.toFixed(2)} s correct, ${d.err.length ? d.mrtE.toFixed(2) + ' s errors' : 'no errors'}` : '';
                if (counts[k].over) {
                    const long = `${sub}; ${counts[k].over} beyond ${M.tmax} s`, short = `${sub}; ${counts[k].over} later`;
                    const room = (wide && k === 0 ? boxes[1].x - 8 : w - 2) - box.x;
                    sub = ctx.measureText(long).width <= room ? long : ctx.measureText(short).width <= room ? short : sub;
                }
                if (sub) text(ctx, sub, box.x, box.y - 5, 'left', 'bottom', c.muted);
                const xt = timeTicks(M.tmax);
                const ax = D.axes(ctx, box, { xmin: 0, xmax: M.tmax, ymin: -dn, ymax: up, xticks: xt, yticks, xfmt: secFmt(xt), yfmt: v => String(+Math.abs(v).toFixed(3)) });
                const bwPx = ax.x(M.bw) - ax.x(0);
                ctx.fillStyle = col; ctx.globalAlpha = 0.5;
                for (let j = 0; j < M.nb; j++) {
                    const x = ax.x(j * M.bw) + 0.5, wpx = Math.max(1, bwPx - 1);
                    if (counts[k].cor[j] > 0) ctx.fillRect(x, ax.y(counts[k].cor[j]), wpx, ax.y(0) - ax.y(counts[k].cor[j]));
                    if (counts[k].err[j] > 0) ctx.fillRect(x, ax.y(0), wpx, ax.y(-counts[k].err[j]) - ax.y(0));
                }
                ctx.globalAlpha = 1;
                ctx.strokeStyle = c.muted; ctx.lineWidth = 1;
                ctx.beginPath(); ctx.moveTo(box.x, Math.round(ax.y(0)) + 0.5); ctx.lineTo(box.x + box.w, Math.round(ax.y(0)) + 0.5); ctx.stroke();
                // Model: expected proportion per bin, through the bin centers
                ctx.strokeStyle = c.ink; ctx.lineWidth = 1.5; ctx.lineJoin = 'round';
                for (const sgn of [1, -1]) {
                    const arr = sgn > 0 ? L.cor : L.err;
                    ctx.beginPath();
                    for (let j = 0; j < M.nb; j++) { const x = ax.x((j + 0.5) * M.bw), y = ax.y(sgn * arr[j]); if (j) ctx.lineTo(x, y); else ctx.moveTo(x, y); }
                    ctx.stroke();
                }
                ctx.lineWidth = 1;
                ctx.font = c.font;
                text(ctx, 'correct', box.x + box.w - 2, box.y + 2, 'right', 'top', c.muted);
                text(ctx, 'errors', box.x + box.w - 2, box.y + box.h - 3, 'right', 'bottom', c.muted);
                xTitle(ctx, box, 'reaction time (s)', c);
                ctx.save(); ctx.translate(box.x - 44, box.y + box.h / 2); ctx.rotate(-Math.PI / 2); ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillStyle = c.muted; ctx.fillText('proportion of trials', 0, 0); ctx.restore();
            }
        }

        // ---- Panel 3: accuracy and mean RT against drift
        function drawCurve() {
            const { ctx, w, h } = cv.curve, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            ctx.font = c.font;
            const refs = REF_A.filter(a => Math.abs(a - P.a) > 0.005);
            const items = [{ label: `a = ${P.a.toFixed(2)}, sliders`, color: c.ink, draw: swatchLine(c.ink, null, 2) }];
            refs.forEach((a, i) => items.push({ label: `a = ${a.toFixed(2)}, ${a < 0.1 ? 'hurried' : 'careful'}`, color: c.ink, draw: swatchLine(c.muted, i || a > 0.1 ? [2, 3] : [6, 4], 1.2) }));
            [0, 1].forEach(k => items.push({ label: P.view === 'mine' && run.data ? `your ${LEVEL[k].toLowerCase()} level` : LEVEL[k].toLowerCase(), color: c.ink, draw: (ctx, x, y) => { ctx.fillStyle = c[levelColor(k)]; ctx.beginPath(); ctx.arc(x + 8, y, 4, 0, 2 * Math.PI); ctx.fill(); } }));
            const top = legend(ctx, items, 46, 2, w - 56) + 2;
            const wide = w >= 560;
            const boxes = wide
                ? [0, 1].map(k => { const gw = (w - 46 - 14 - 50) / 2; return { x: 46 + k * (gw + 50), y: top + 18, w: gw, h: h - top - 18 - 22 }; })
                : [0, 1].map(k => { const ph = (h - top) / 2; return { x: 46, y: top + k * ph + 18, w: w - 46 - 14, h: ph - 18 - 24 }; });
            const VS = []; for (let i = 0; i <= 80; i++) VS.push(i * 0.005);
            const curves = [P.a].concat(refs).map(a => ({ a, pc: VS.map(v => 100 * pcOf(v, a)), rt: VS.map(v => P.ter + tdecOf(v, a)) }));
            const pts = [0, 1].map(k => {
                const d = data[k];
                if (!d.n) return null;
                // Wilson 95% interval for a proportion: unlike p +/- 1.96 SE it stays
                // inside 0 to 100% and does not shrink to nothing at 100% correct.
                const z2 = 1.96 * 1.96, den = 1 + z2 / d.n, mid = (d.pc + z2 / (2 * d.n)) / den;
                const half = 1.96 * Math.sqrt(d.pc * (1 - d.pc) / d.n + z2 / (4 * d.n * d.n)) / den;
                const rtCi = d.n > 1 ? 1.96 * d.sdrt / Math.sqrt(d.n) : 0;
                return { v: P.v[k], pc: 100 * d.pc, pcLo: 100 * (mid - half), pcHi: 100 * (mid + half), rt: d.mrt, rtLo: d.mrt - rtCi, rtHi: d.mrt + rtCi };
            });
            // Accuracy
            let pmin = 50;
            for (const p of pts) if (p) pmin = Math.min(pmin, Math.floor(p.pcLo / 10) * 10);
            pmin = Math.max(0, pmin);
            // Mean RT
            let rlo = Infinity, rhi = -Infinity;
            for (const cu of curves) for (const r of cu.rt) { rlo = Math.min(rlo, r); rhi = Math.max(rhi, r); }
            for (const p of pts) if (p) { rlo = Math.min(rlo, p.rtLo); rhi = Math.max(rhi, p.rtHi); }
            const rstep = niceStep(rhi - rlo, 4);
            rlo = Math.floor(rlo / rstep - 1e-9) * rstep; rhi = Math.ceil(rhi / rstep + 1e-9) * rstep;
            const specs = [
                { title: 'Percent correct against drift rate v (per s)', ymin: pmin, ymax: 100, yticks: tickList(pmin, 100, pmin < 50 ? 20 : 10), yfmt: v => String(v), key: 'pc' },
                { title: 'Mean RT (s) against drift rate v (per s)', ymin: rlo, ymax: rhi, yticks: tickList(rlo, rhi, rstep), yfmt: v => v.toFixed(rstep < 0.1 ? 2 : 1), key: 'rt' },
            ];
            specs.forEach((sp, i) => {
                const box = boxes[i];
                ctx.font = c.font;
                text(ctx, sp.title, box.x, box.y - 4, 'left', 'bottom', c.ink);
                const ax = D.axes(ctx, box, { xmin: 0, xmax: 0.4, ymin: sp.ymin, ymax: sp.ymax, xticks: [0, 0.1, 0.2, 0.3, 0.4], yticks: sp.yticks, xfmt: v => String(v), yfmt: sp.yfmt, grid: true });
                curves.forEach((cu, j) => {
                    ctx.strokeStyle = j === 0 ? c.ink : c.muted; ctx.lineWidth = j === 0 ? 2 : 1.2;
                    ctx.setLineDash(j === 0 ? [] : cu.a < 0.1 ? [6, 4] : [2, 3]);
                    ctx.beginPath();
                    VS.forEach((v, n) => { const x = ax.x(v), y = ax.y(cu[sp.key][n]); if (n) ctx.lineTo(x, y); else ctx.moveTo(x, y); });
                    ctx.stroke();
                });
                ctx.setLineDash([]);
                pts.forEach((p, k) => {
                    if (!p) return;
                    const x = ax.x(p.v), y = ax.y(p[sp.key]);
                    const lo = Math.max(sp.ymin, p[sp.key + 'Lo']), hi = Math.min(sp.ymax, p[sp.key + 'Hi']);
                    ctx.strokeStyle = c[levelColor(k)]; ctx.lineWidth = 1.5;
                    ctx.beginPath(); ctx.moveTo(x, ax.y(lo)); ctx.lineTo(x, ax.y(hi));
                    if (lo > sp.ymin) { ctx.moveTo(x - 4, ax.y(lo)); ctx.lineTo(x + 4, ax.y(lo)); }
                    if (hi < sp.ymax) { ctx.moveTo(x - 4, ax.y(hi)); ctx.lineTo(x + 4, ax.y(hi)); }
                    ctx.stroke();
                    ctx.fillStyle = c[levelColor(k)]; ctx.strokeStyle = c.surface; ctx.lineWidth = 1.5;
                    ctx.beginPath(); ctx.arc(x, y, 4.5, 0, 2 * Math.PI); ctx.fill(); ctx.stroke();
                });
                ctx.lineWidth = 1;
            });
        }

        // ---- Readout
        const pct = p => `${(100 * p).toFixed(1)}%`;
        const sec = t => `${t.toFixed(3)} s`;
        function ezText(d) {
            if (!d.ez) return d.n && d.pc <= 0.5 ? 'EZ needs accuracy above 50%' : 'too few trials for EZ';
            return `v = ${d.ez.v.toFixed(3)}, a = ${d.ez.a.toFixed(3)}, Ter = ${d.ez.ter.toFixed(3)} s${d.ez.fixed ? ' (100% correct, so P_c set to 1 - 1/2N)' : ''}`;
        }
        function summary() {
            const mine = P.view === 'mine' && run.data;
            const parts = [];
            if (mine) {
                [0, 1].forEach(k => {
                    const d = data[k], L = M.lv[k];
                    parts.push(`Your ${LEVEL[k].toLowerCase()} level: ${d.n ? `${pct(d.pc)} correct of ${d.n}, mean RT ${sec(d.mrt)}` : 'no usable trials'}; the model with the sliders gives ${pct(L.pc)} and ${sec(L.td + P.ter)}.`);
                });
                const r = run.data;
                parts.push(`Dropped: ${r.fast} faster than ${FAST} s and ${r.lapses} slower than ${SLOW} s.`);
                parts.push(`EZ estimates: hard ${ezText(data[0])}; easy ${ezText(data[1])}.`);
                return parts.join(' ');
            }
            [0, 1].forEach(k => {
                const d = data[k], L = M.lv[k];
                parts.push(`${LEVEL[k]} (v = ${P.v[k].toFixed(2)}): ${d.n ? `${pct(d.pc)} correct, mean RT ${sec(d.mrt)}` : 'running'}; formulas ${pct(L.pc)} and ${sec(L.td + P.ter)}.`);
            });
            const n = NS[P.k];
            parts.push(sim.done < n ? `Simulating, ${fmtN(sim.done)} of ${fmtN(n)} trials per level.` : `EZ from these ${fmtN(n)} trials per level: hard ${ezText(data[0])}; easy ${ezText(data[1])}.`);
            const lapses = data[0].lapses + data[1].lapses;
            if (lapses) parts.push(`${lapses} trials still undecided after 10 s were dropped.`);
            return parts.join(' ');
        }

        // ---- Frame loop
        let lastStreamDraw = 0, raf = 0, visible = !('IntersectionObserver' in window), dirtySim = true, dirtyDraw = true, announce = false, sayTimer = 0;
        function changed(resim) {
            if (resim) dirtySim = true;
            dirtyDraw = true; announce = true;
            clearTimeout(sayTimer);
            schedule();
        }
        function schedule() { if (!raf) raf = requestAnimationFrame(tick); }
        const kick = schedule;
        const animating = () => !paused && !D.reduceMotion && visible && !document.hidden && !task.running;
        function drawAll() { drawPaths(); drawHist(); drawCurve(); }
        function tick(now) {
            raf = 0;
            const t0 = performance.now();
            let recomputed = false;
            if (dirtySim) {
                dirtySim = false;
                newSim(); makePaths();
                sweep.t0 = null; sweep.upto = Infinity; sweep.holdUntil = now + 1500;
                recomputed = true;
            }
            const simBusy = sim.done < sim.n;
            const showSim = P.view === 'sim';
            if (simBusy && visible && !document.hidden) simWork(recomputed ? 3 : BUDGET);
            const finished = simBusy && sim.done >= sim.n;
            // While trials stream in, redraw every 120 ms, or less often on a slow machine.
            const streamDraw = simBusy && showSim && now - lastStreamDraw > Math.max(120, 8 * stats.drawMs);
            if (dirtyDraw || finished || streamDraw) {
                lastStreamDraw = now;
                const td0 = performance.now();
                data = dataset();
                M = model(data);
                // Under reduced motion the histograms wait for the finished run.
                const still = D.reduceMotion && showSim && sim.done < sim.n;
                if (!still) { drawHist(); drawCurve(); dirtyDraw = false; }
                drawPaths();
                readout.textContent = summary();
                stats.drawMs = performance.now() - td0;
            }
            // The path sweep: real time, then a hold, then fresh example trials.
            if (animating()) {
                if (sweep.t0 === null && now >= sweep.holdUntil) {
                    if (sweep.upto >= M.tmax && sweep.holdUntil) { P.pathSeed++; makePaths(); }
                    sweep.t0 = now;
                }
                if (sweep.t0 !== null) {
                    sweep.upto = (now - sweep.t0) / 1000;
                    if (sweep.upto >= M.tmax) { sweep.upto = Infinity; sweep.t0 = null; sweep.holdUntil = now + 1500; }
                    drawPaths();
                }
            } else if (sweep.t0 !== null) { sweep.t0 = null; sweep.upto = Infinity; sweep.holdUntil = now + 1500; drawPaths(); }
            const ms = performance.now() - t0;
            stats.frames++;
            if (recomputed) stats.firstFrameMs = ms;
            if (sim.done >= sim.n && announce) {
                announce = false;
                clearTimeout(sayTimer);
                const msg = readout.textContent;
                sayTimer = setTimeout(() => D.say(root, msg), 400);
            }
            if ((sim.done < sim.n && visible && !document.hidden) || animating()) schedule();
        }
        if ('IntersectionObserver' in window) {
            new IntersectionObserver(es => { visible = es[es.length - 1].isIntersecting; if (visible) schedule(); }, { rootMargin: '100px' }).observe(root);
        }
        document.addEventListener('visibilitychange', () => { if (!document.hidden) schedule(); });
        D.onChange(() => { syncMotion(); if (M) { if (D.reduceMotion) sweep.upto = Infinity; drawAll(); } if (task.running) drawTask(performance.now()); schedule(); });

        // ---- The optional keyboard run
        const task = { running: false, list: [], i: 0, phase: '', until: 0, onset: 0, nextDots: 0, dots: null, res: [], fb: '', raf: 0, rand: null };
        const run = { data: null };
        const taskBox = $('#demo-a7-task'), taskInfo = $('#demo-a7-task-info'), runBtn = $('#demo-a7-run');
        const P_SIDE = [0.54, 0.60], N_DOTS = 24, PER_LEVEL = 30, DOT_MS = 60;
        let taskCv = null;
        function startRun() {
            if (task.running) return;
            taskBox.hidden = false;
            taskBox.tabIndex = -1;
            taskBox.focus({ preventScroll: true });
            if (!taskCv) taskCv = D.canvas($('#demo-a7-task-cv'), w => Math.min(240, Math.max(170, w * 0.32)));
            task.rand = D.rng((Date.now() ^ 0x5bd1e995) >>> 0);
            const list = [];
            for (let lv = 0; lv < 2; lv++) for (let i = 0; i < PER_LEVEL; i++) list.push({ lv, side: i % 2 ? 1 : -1 });
            for (let i = list.length - 1; i > 0; i--) { const j = Math.floor(task.rand() * (i + 1)); [list[i], list[j]] = [list[j], list[i]]; }
            Object.assign(task, { running: true, list, i: 0, res: [], phase: 'wait', until: performance.now() + 1200, fb: 'Get ready: F for left, J for right' });
            runBtn.disabled = true;
            document.addEventListener('keydown', onKey, true);
            taskBox.scrollIntoView({ block: 'nearest', behavior: D.reduceMotion ? 'auto' : 'smooth' });
            D.say(root, 'Run started. Press F if more dots fall left of the line, J if more fall right. Escape stops.');
            if (!task.raf) task.raf = requestAnimationFrame(taskFrame);
        }
        function nextTrial(now) {
            if (task.i >= task.list.length) { finishRun(true); return; }
            task.phase = 'fix'; task.until = now + 400 + 400 * task.rand(); task.fb = '';
            taskInfo.textContent = `Trial ${task.i + 1} of ${task.list.length}`;
        }
        function respond(side, stamp) {
            if (!task.running || task.phase !== 'stim' || !task.onset) return;
            const tr = task.list[task.i], rt = (stamp - task.onset) / 1000;
            task.res.push({ lv: tr.lv, correct: side === tr.side, rt });
            task.fb = rt < FAST ? 'Too fast' : side === tr.side ? 'Correct' : 'Wrong';
            task.phase = 'fb'; task.until = performance.now() + 450; task.i++;
        }
        function onKey(e) {
            if (!task.running) return;
            const k = e.key;
            if (k === 'Escape') { e.preventDefault(); finishRun(false); return; }
            if (e.repeat || e.ctrlKey || e.metaKey || e.altKey) return;
            if (k === 'f' || k === 'F' || k === 'ArrowLeft') { e.preventDefault(); respond(-1, e.timeStamp); }
            else if (k === 'j' || k === 'J' || k === 'ArrowRight') { e.preventDefault(); respond(1, e.timeStamp); }
        }
        for (const [id, side] of [['#demo-a7-left', -1], ['#demo-a7-right', 1]]) {
            const b = $(id);
            b.addEventListener('pointerdown', e => { e.preventDefault(); respond(side, e.timeStamp); });
            b.addEventListener('click', e => { if (e.detail === 0) respond(side, e.timeStamp); });   // Enter or Space on the focused button
        }
        $('#demo-a7-stop').addEventListener('click', () => finishRun(false));
        function taskFrame(now) {
            task.raf = 0;
            if (!task.running) return;
            if (task.phase === 'wait' || task.phase === 'fix' || task.phase === 'fb') {
                if (now >= task.until) {
                    if (task.phase === 'fix') { task.phase = 'stim'; task.onset = 0; task.nextDots = 0; task.until = Infinity; }
                    else { nextTrial(now); if (!task.running) return; }
                }
            }
            if (task.phase === 'stim') {
                if (!task.onset) { task.onset = now; task.until = now + SLOW * 1000; }
                if (now >= task.until) {
                    task.res.push({ lv: task.list[task.i].lv, correct: false, rt: Infinity });
                    task.fb = 'Too slow'; task.phase = 'fb'; task.until = now + 450; task.i++;
                } else if (now >= task.nextDots) {
                    const tr = task.list[task.i], p = P_SIDE[tr.lv];
                    task.dots = [];
                    for (let i = 0; i < N_DOTS; i++) task.dots.push({ right: (task.rand() < p) === (tr.side > 0), u: task.rand(), y: task.rand() });
                    task.nextDots = (task.nextDots || now) + DOT_MS;
                }
            }
            drawTask(now);
            task.raf = requestAnimationFrame(taskFrame);
        }
        function drawTask() {
            if (!taskCv) return;
            const { ctx, w, h } = taskCv, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            ctx.fillStyle = c.soft; ctx.fillRect(0, 0, w, h);
            const cx = Math.round(w / 2) + 0.5;
            ctx.strokeStyle = c.muted; ctx.lineWidth = 1;
            ctx.beginPath(); ctx.moveTo(cx, 10); ctx.lineTo(cx, h - 10); ctx.stroke();
            ctx.font = `15px ${getComputedStyle(document.documentElement).getPropertyValue('--sans') || 'sans-serif'}`;
            ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
            if (task.phase === 'stim' && task.dots) {
                ctx.fillStyle = c.ink;
                const half = w / 2, m = 14;
                for (const d of task.dots) {
                    const x = d.right ? cx + m + d.u * (half - 2 * m) : cx - m - d.u * (half - 2 * m);
                    ctx.beginPath(); ctx.arc(x, 12 + d.y * (h - 24), 3.2, 0, 2 * Math.PI); ctx.fill();
                }
            } else if (task.phase === 'fix') {
                ctx.strokeStyle = c.ink; ctx.lineWidth = 2;
                ctx.beginPath(); ctx.moveTo(cx - 8, h / 2); ctx.lineTo(cx + 8, h / 2); ctx.stroke();
            } else if (task.fb) {
                ctx.fillStyle = c.surface; const tw = ctx.measureText(task.fb).width;
                ctx.fillRect(cx - tw / 2 - 8, h / 2 - 13, tw + 16, 26);
                ctx.fillStyle = task.fb === 'Correct' ? c.accent : c.ink; ctx.fillText(task.fb, cx, h / 2);
            }
        }
        function finishRun(complete) {
            if (!task.running) return;
            task.running = false;
            if (task.raf) { cancelAnimationFrame(task.raf); task.raf = 0; }
            document.removeEventListener('keydown', onKey, true);
            runBtn.disabled = false;
            taskBox.hidden = true;
            const lv = [0, 1].map(k => {
                const r = task.res.filter(x => x.lv === k);
                const ok = r.filter(x => x.rt >= FAST && x.rt <= SLOW);
                return summarize(ok.filter(x => x.correct).map(x => x.rt), ok.filter(x => !x.correct).map(x => x.rt),
                    r.filter(x => x.rt < FAST).length, r.filter(x => x.rt > SLOW).length);
            });
            if (lv[0].n + lv[1].n < 4) {
                runBtn.focus();
                D.say(root, 'Run stopped before there were enough trials to show.');
                return;
            }
            run.data = { lv, fast: lv[0].fast + lv[1].fast, lapses: lv[0].lapses + lv[1].lapses };
            mineBtn.disabled = false;
            // Sliders from EZ: one drift per level, bound and non-decision time averaged.
            const fits = lv.map(d => d.ez).filter(Boolean);
            const clamp = (x, inp) => Math.min(+inp.max, Math.max(+inp.min, Math.round(x / +inp.step) * +inp.step));
            if (fits.length) {
                lv.forEach((d, k) => { if (d.ez) { P.v[k] = clamp(d.ez.v, sl[k ? 've' : 'vh'].input); sl[k ? 've' : 'vh'].set(P.v[k]); } });
                P.a = clamp(fits.reduce((s, f) => s + f.a, 0) / fits.length, sl.a.input); sl.a.set(P.a);
                P.ter = clamp(fits.reduce((s, f) => s + f.ter, 0) / fits.length, sl.ter.input); sl.ter.set(P.ter);
            }
            P.view = 'mine'; viewSeg.set('mine'); syncView();
            changed(true);
            mineBtn.focus();
            const say = `${complete ? 'Run finished' : 'Run stopped'}. Hard level ${lv[0].n ? pct(lv[0].pc) + ' correct, mean ' + sec(lv[0].mrt) : 'no usable trials'}; easy level ${lv[1].n ? pct(lv[1].pc) + ' correct, mean ' + sec(lv[1].mrt) : 'no usable trials'}. ${fits.length ? 'Sliders set from the EZ estimates.' : 'EZ could not be applied, so the sliders are unchanged.'}`;
            setTimeout(() => D.say(root, say), 50);
            announce = false;
        }
        runBtn.addEventListener('click', startRun);

        syncView();
        schedule();

        // For checking from the console or a test.
        window.DemoA7 = {
            P, stats, get sim() { return sim; }, get data() { return data; }, get model() { return M; },
            pcOf, tdecOf, cdf, ez, get run() { return run; }, get task() { return task; },
            simulateAll() { while (sim.done < sim.n) simWork(1e9); dirtyDraw = true; schedule(); },
        };
    }
})();
