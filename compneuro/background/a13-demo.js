/*
 * A13 "Try it": the class system in miniature, and its noise budget.
 *
 * One fixed stimulus s (degrees from the boundary between the two choices,
 * positive means the right-hand target is correct) passes through five noise
 * sources, each with its own seeded random generator, as the page asks:
 *
 *   Sensors   N neurons, each reporting s + noise of SD sigma (degrees), with
 *             pairwise correlation c: neuron i's noise is
 *             sigma (sqrt(c) z0 + sqrt(1 - c) z_i). The decoder is the plain
 *             average, s_hat, whose SD is sigma sqrt(c + (1 - c) / N).
 *   Decision  d = s_hat + eta_dec; the right-hand target (+10 cm) if d > 0,
 *             the left (-10 cm) if not. A single noisy threshold.
 *   Plan      the reach starts with an aiming error e_0 = eta_plan (cm).
 *   Muscles   eta_n, added at every step of the loop (cm per 10 ms step).
 *   Feedback  the loop senses the error through s_n (cm) and removes a
 *             fraction L of what it senses, as on the page:
 *               e_{n+1} = e_n - L (e_n + s_n) + eta_n
 *             run for 50 steps of 10 ms (a 0.5 s reach, noise held for each
 *             10 ms piece as in A12), so
 *               Var(e_50) = (1-L)^100 sig_plan^2
 *                         + (sig_eta^2 + L^2 sig_s^2) sum_{i<50} (1-L)^{2i}
 *             which tends to (sig_eta^2 + L^2 sig_s^2) / (L (2 - L)).
 *
 * Outputs, as the page's budget recommends: the choice (wrong or right) and
 * the endpoint error from the chosen target in cm. In this model the endpoint
 * error does not depend on the choice, so it has the same spread as the
 * endpoint error on correct trials.
 *
 * The noise budget, with M = 400 runs and 200 frozen seeds per stage:
 *   V_all   every stage fresh
 *   V_k     only stage k fresh, the others playing one frozen draw each,
 *           averaged over the 200 frozen draws (share including interactions)
 *   V_-k    every stage fresh but k, which is frozen (V_all - V_-k is the
 *           share on its own)
 * Every bar has a formula tick: for the linear endpoint the terms of the sum
 * above, and for the choice the expectation of q(1 - q) over the frozen
 * stage, q = Phi(-(s + frozen noise) / fresh SD), integrated on a grid.
 *
 * Speed. The standard normal draws are made once per seed (the 1000 private
 * neuron draws per run in slices over animation frames, keeping only the
 * averages at the ten population sizes), so a noise slider only rescales
 * them. The loop is linear, so for each run it is stepped once per source
 * with unit noise and the endpoint for any mix of fresh and frozen sources is
 * the sum of the responses times the SDs; the displayed runs are also stepped
 * directly as a check (they agree to rounding). A slider move costs about
 * 1 to 3 ms on a laptop. Nothing animates.
 * Plain canvas, no libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a13', init);

    function init(root, D) {
        // ---- Constants
        const RUNS = 400, FROZEN = 200, STEPS = 50, TARGET = 10, NMAX = 1000;
        const NS = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000];
        const STIM = { easy: 10, hard: 2 };
        const STAGES = ['Sensors', 'Decision', 'Plan', 'Muscles', 'Feedback'];
        const POP = 0, DEC = 1, PLAN = 2, MOT = 3, FB = 4;
        const DEFAULTS = { sigma: 10, n: 6, c: 0.12, dec: 2, plan: 1, mot: 0.3, fb: 0.3, gain: 0.3 };
        const XMIN = -15, XMAX = 25, YLIM = 14;
        const BUDGET_MS = 8;

        const $ = s => root.querySelector(s);
        const readout = $('#demo-a13-readout');
        const runsH = w => w >= 640 ? 290 : 2 * 250 + 14;
        const cv = {
            runs: D.canvas($('#demo-a13-runs'), runsH),
            budget: D.canvas($('#demo-a13-budget'), w => budgetLayout(w).h),
        };
        const stats = { genMs: 0, computeMs: 0, drawMs: 0, frameMs: 0, frames: 0 };
        const P = { stim: 'hard', seed: 1, ...DEFAULTS };

        // ---- Controls
        const cm2 = v => `${v.toFixed(2)} cm`;
        const sl = {
            sigma: D.slider(root, 'demo-a13-sigma', v => `${v}°`, v => change('sigma', v)),
            n: D.slider(root, 'demo-a13-n', v => NS[v] === 1 ? '1 neuron' : `${NS[v].toLocaleString('en-US')} neurons`, v => change('n', v)),
            c: D.slider(root, 'demo-a13-c', v => v.toFixed(2), v => change('c', v)),
            dec: D.slider(root, 'demo-a13-dec', v => `${v.toFixed(1)}°`, v => change('dec', v)),
            plan: D.slider(root, 'demo-a13-plan', v => `${v.toFixed(1)} cm`, v => change('plan', v)),
            mot: D.slider(root, 'demo-a13-mot', cm2, v => change('mot', v)),
            fb: D.slider(root, 'demo-a13-fb', cm2, v => change('fb', v)),
            gain: D.slider(root, 'demo-a13-gain', v => v.toFixed(2), v => change('gain', v)),
        };
        for (const k in sl) P[k] = sl[k].value;
        const stimSeg = D.seg($('#demo-a13-stim'), v => {
            P.stim = v; announce = true; schedule();
        });
        P.stim = stimSeg.value || 'hard';
        $('#demo-a13-new').addEventListener('click', () => { P.seed++; announce = true; newDraws(); });
        $('#demo-a13-reset').addEventListener('click', () => {
            for (const k in DEFAULTS) { P[k] = DEFAULTS[k]; sl[k].set(DEFAULTS[k]); }
            announce = true; schedule();
        });

        let announce = false, sayTimer = 0;
        function change(key, v) {
            P[key] = v;
            // A slider moves many times a second; tell a screen reader the
            // result once the reader has paused.
            clearTimeout(sayTimer);
            sayTimer = setTimeout(() => { announce = true; schedule(); }, 700);
            schedule();
        }

        // ---- Random draws: standard normals, made once per seed, one
        // generator per stage and per kind (fresh runs, frozen copies).
        // Demo.rng is mulberry32, whose seeds are all starting points on one
        // cycle of 2^32 states, so two hashed seeds can land a few hundred
        // thousand draws apart and share numbers (seed 3 did: the fresh
        // population and the fresh feedback noise overlapped). So hash only the
        // figure's seed, and space the ten streams 2^26 steps apart on the
        // cycle, far more than any stage uses (about 0.5 million).
        const hash = (seed, src, kind) => {
            const base = Math.imul(seed, 0x9E3779B1) ^ 0x85EBCA77;
            return (base + Math.imul((kind * 5 + src) << 26, 0x6D2B79F5)) >>> 0;
        };
        function block(count) {
            return {
                shared: new Float64Array(count),                  // z0, the noise every neuron shares
                avg: new Float64Array(NS.length * count),         // mean of the first N private draws, N in NS
                dec: new Float64Array(count), plan: new Float64Array(count),
                mot: new Float64Array(count * STEPS), fb: new Float64Array(count * STEPS),
            };
        }
        let Z = null, pending = null;
        function newDraws() {
            const t0 = performance.now();
            const z = { fresh: block(RUNS), frozen: block(FROZEN) };
            for (const [kind, b, count] of [[0, z.fresh, RUNS], [1, z.frozen, FROZEN]]) {
                const g = src => D.gauss(D.rng(hash(P.seed, src, kind)));
                const gd = g(DEC), gp = g(PLAN), gm = g(MOT), gf = g(FB);
                for (let m = 0; m < count; m++) { b.dec[m] = gd(); b.plan[m] = gp(); }
                for (let i = 0; i < count * STEPS; i++) { b.mot[i] = gm(); b.fb[i] = gf(); }
            }
            // The population is the costly part (1000 private draws a run), so
            // it is filled in slices over frames; the old draws stay on screen.
            pending = { z, t0, kind: 0, m: 0, gen: [0, 1].map(k => D.gauss(D.rng(hash(P.seed, POP, k)))) };
            schedule();
        }
        function fillPopulation(deadline) {
            const p = pending;
            while (performance.now() < deadline) {
                const b = p.kind === 0 ? p.z.fresh : p.z.frozen, count = p.kind === 0 ? RUNS : FROZEN;
                const g = p.gen[p.kind];
                for (let r = 0; r < 20 && p.m < count; r++, p.m++) {
                    const m = p.m;
                    b.shared[m] = g();
                    let sum = 0, j = 0;
                    for (let k = 0; k < NS.length; k++) {
                        for (; j < NS[k]; j++) sum += g();
                        b.avg[k * count + m] = sum / NS[k];
                    }
                }
                if (p.m >= count) {
                    if (p.kind === 1) { Z = p.z; pending = null; stats.genMs = performance.now() - p.t0; resp = null; return true; }
                    p.kind = 1; p.m = 0;
                }
            }
            return false;
        }

        // ---- The loop's response to each source, stepped with unit noise.
        // resp.mot[m] = sum_j (1-L)^(49-j) z_mot[m,j], resp.fb[m] = -L sum_j (1-L)^(49-j) z_fb[m,j]
        let resp = null;
        function responses() {
            const L = P.gain, a = 1 - L;
            const one = (b, count) => {
                const mot = new Float64Array(count), fb = new Float64Array(count);
                for (let m = 0; m < count; m++) {
                    let em = 0, ef = 0;
                    const o = m * STEPS;
                    for (let j = 0; j < STEPS; j++) {
                        em = em - L * em + b.mot[o + j];                 // e_{n+1} = e_n - L(e_n + s_n) + eta_n, muscle part
                        ef = ef - L * (ef + b.fb[o + j]);                 // the sensed-noise part
                    }
                    mot[m] = em; fb[m] = ef;
                }
                return { mot, fb };
            };
            return { L, plan: Math.pow(a, STEPS), fresh: one(Z.fresh, RUNS), frozen: one(Z.frozen, FROZEN) };
        }

        // The loop stepped directly, every source at once, for the shown runs.
        function stepLoop(m) {
            const L = P.gain, b = Z.fresh, o = m * STEPS;
            let e = P.plan * b.plan[m];
            for (let j = 0; j < STEPS; j++) e = e - L * (e + P.fb * b.fb[o + j]) + P.mot * b.mot[o + j];
            return e;
        }

        // ---- Statistics and formulas
        const SQRT2 = Math.SQRT2;
        function erfc(x) {
            const z = Math.abs(x), t = 1 / (1 + 0.5 * z);
            const r = t * Math.exp(-z * z - 1.26551223 + t * (1.00002368 + t * (0.37409196 + t * (0.09678418 + t * (-0.18628806 + t * (0.27886807 + t * (-1.13520398 + t * (1.48851587 + t * (-0.82215223 + t * 0.17087277)))))))));
            return x >= 0 ? r : 2 - r;
        }
        const Phi = x => 0.5 * erfc(-x / SQRT2);
        const phi = x => Math.exp(-0.5 * x * x) / Math.sqrt(2 * Math.PI);
        function sampleVar(arr, n) {
            let s = 0; for (let i = 0; i < n; i++) s += arr[i];
            const mu = s / n; let v = 0;
            for (let i = 0; i < n; i++) { const d = arr[i] - mu; v += d * d; }
            return v / (n - 1);
        }
        // E over z ~ N(0,1) of q (1 - q), q = Phi(-(s + a z) / b): the variance
        // of the choice when the stage with SD b is fresh and the one with SD a
        // plays a frozen draw.
        function choiceVarFormula(s, a, b) {
            if (b <= 0) return 0;
            let sum = 0;
            for (let i = -400; i <= 400; i++) {
                const z = i * 0.02, q = Phi(-(s + a * z) / b);
                sum += q * (1 - q) * phi(z) * 0.02;
            }
            return sum;
        }
        function loopGain(L) { let g = 0, r = 1; const a2 = (1 - L) * (1 - L); for (let i = 0; i < STEPS; i++) { g += r; r *= a2; } return g; }
        function endpointSD(L) {
            const a = Math.pow(1 - L, 2 * STEPS);
            return Math.sqrt(a * P.plan * P.plan + (P.mot * P.mot + L * L * P.fb * P.fb) * loopGain(L));
        }

        // ---- One recompute: the shown runs and the budget.
        let res = null;
        function compute() {
            const t0 = performance.now();
            if (!resp || resp.L !== P.gain) resp = responses();
            const s = STIM[P.stim], k = P.n, N = NS[k], sc = Math.sqrt(P.c), sp = Math.sqrt(1 - P.c);
            const sig = P.sigma, F = Z.frozen, R = Z.fresh;
            const popNoise = (b, count, m) => sig * (sc * b.shared[m] + sp * b.avg[k * count + m]);
            const pop = (fresh, m, f) => fresh ? popNoise(R, RUNS, m) : popNoise(F, FROZEN, f);
            const dec = (fresh, m, f) => P.dec * (fresh ? R.dec[m] : F.dec[f]);
            const end = (fp, fm, ff, m, f) =>
                resp.plan * P.plan * (fp ? R.plan[m] : F.plan[f]) +
                P.mot * (fm ? resp.fresh.mot[m] : resp.frozen.mot[f]) +
                P.fb * (ff ? resp.fresh.fb[m] : resp.frozen.fb[f]);

            // Every stage fresh: the runs on screen.
            const sHat = new Float64Array(RUNS), wrong = new Float64Array(RUNS), err = new Float64Array(RUNS);
            let nWrong = 0, maxDiff = 0;
            for (let m = 0; m < RUNS; m++) {
                sHat[m] = s + pop(true, m, 0);
                wrong[m] = sHat[m] + dec(true, m, 0) > 0 ? 0 : 1;
                nWrong += wrong[m];
                err[m] = end(true, true, true, m, 0);
            }
            for (let m = 0; m < RUNS; m += 50) maxDiff = Math.max(maxDiff, Math.abs(stepLoop(m) - err[m]));
            const Vall = [sampleVar(wrong, RUNS), sampleVar(err, RUNS)];

            // The budget. Each source's contribution, fresh for every run and
            // frozen for every seed, then any mix of the two is a sum.
            const X = [0, 1, 2, 3, 4].map(() => ({ r: new Float64Array(RUNS), f: new Float64Array(FROZEN) }));
            for (let m = 0; m < RUNS; m++) {
                X[POP].r[m] = pop(true, m, 0); X[DEC].r[m] = dec(true, m, 0);
                X[PLAN].r[m] = resp.plan * P.plan * R.plan[m]; X[MOT].r[m] = P.mot * resp.fresh.mot[m]; X[FB].r[m] = P.fb * resp.fresh.fb[m];
            }
            for (let f = 0; f < FROZEN; f++) {
                X[POP].f[f] = pop(false, 0, f); X[DEC].f[f] = dec(false, 0, f);
                X[PLAN].f[f] = resp.plan * P.plan * F.plan[f]; X[MOT].f[f] = P.mot * resp.frozen.mot[f]; X[FB].f[f] = P.fb * resp.frozen.fb[f];
            }
            // fresh[i] says whether source i is fresh; frozen sources play draw f.
            // The choice: the fraction of runs on the wrong side of the bound.
            function choiceVar(fresh, f) {
                if (!fresh[POP] && !fresh[DEC]) return 0;
                const a = fresh[POP] ? X[POP].r : null, b = fresh[DEC] ? X[DEC].r : null;
                const ca = s + (a ? 0 : X[POP].f[f]) + (b ? 0 : X[DEC].f[f]);
                let w = 0;
                for (let m = 0; m < RUNS; m++) if (ca + (a ? a[m] : 0) + (b ? b[m] : 0) <= 0) w++;
                return w * (RUNS - w) / (RUNS * (RUNS - 1));
            }
            // The endpoint is a sum, so a frozen source only shifts every run by
            // the same amount and leaves the variance alone: only the fresh
            // sources matter, and the frozen seed does not.
            function endVar(fresh) {
                const src = [PLAN, MOT, FB].filter(i => fresh[i]).map(i => X[i].r);
                if (!src.length) return 0;
                const e = new Float64Array(RUNS);
                for (const x of src) for (let m = 0; m < RUNS; m++) e[m] += x[m];
                return sampleVar(e, RUNS);
            }
            // Likewise the choice depends on the frozen seed only when one of
            // the sensors and the decision is frozen and the other fresh.
            function choiceAvg(fresh) {
                if (fresh[POP] === fresh[DEC]) return choiceVar(fresh, 0);
                let v = 0;
                for (let f = 0; f < FROZEN; f++) v += choiceVar(fresh, f);
                return v / FROZEN;
            }
            const only = [], minus = [];
            for (let st = 0; st < 5; st++) {
                const fo = [0, 1, 2, 3, 4].map(i => i === st), fm = [0, 1, 2, 3, 4].map(i => i !== st);
                only.push([choiceAvg(fo), endVar(fo)]);
                minus.push([choiceAvg(fm), endVar(fm)]);
            }

            // Formulas.
            const sdPop = sig * Math.sqrt(P.c + (1 - P.c) / N);
            const sdIn = Math.hypot(sdPop, P.dec);
            const pWrong = sdIn > 0 ? Phi(-s / sdIn) : 0;
            const vPop = choiceVarFormula(s, P.dec, sdPop), vDec = choiceVarFormula(s, sdPop, P.dec);
            const L = P.gain, G = loopGain(L), a2n = Math.pow(1 - L, 2 * STEPS);
            const vPlan = a2n * P.plan * P.plan, vMot = P.mot * P.mot * G, vFb = L * L * P.fb * P.fb * G;
            const vEnd = vPlan + vMot + vFb, vChoice = pWrong * (1 - pWrong);
            const formula = {
                all: [vChoice, vEnd],
                only: [[vPop, 0], [vDec, 0], [0, vPlan], [0, vMot], [0, vFb]],
                own: [[vChoice - vDec, 0], [vChoice - vPop, 0], [0, vPlan], [0, vMot], [0, vFb]],
            };
            // The decision's average gain at the stimulus: d/ds_hat of the
            // expected landing point 10 (2 Phi(s_hat / sd_dec) - 1).
            const decGain = P.dec > 0 ? 2 * TARGET * phi(s / P.dec) / P.dec : 0;

            res = {
                s, N, sHat, wrong, err, nWrong, Vall, only, minus, formula, maxDiff,
                sdPop, sdPopSim: Math.sqrt(sampleVar(sHat, RUNS)), floor: sig * Math.sqrt(P.c), sdIn, pWrong, decGain,
                sdEnd: Math.sqrt(vEnd), sdEndSim: Math.sqrt(Vall[1]),
            };
            stats.computeMs = performance.now() - t0;
        }

        // ---- Drawing
        const fmtAxis = v => (v < 0 ? '−' : '') + Math.abs(+v.toFixed(3));
        function title(ctx, c, text, x, y) {
            ctx.save(); ctx.font = `600 12px ${getComputedStyle(document.documentElement).getPropertyValue('--sans') || 'system-ui, sans-serif'}`;
            ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'top'; ctx.fillText(text, x, y); ctx.restore();
        }

        function drawRuns() {
            const { ctx, w, h } = cv.runs, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            if (!res) return;
            const wide = w >= 640;
            const boxA = wide ? { x: 40, y: 24, w: Math.round(w * 0.58) - 52, h: h - 24 - 40 } : { x: 40, y: 24, w: w - 50, h: 250 - 24 - 40 };
            const offB = wide ? { x: Math.round(w * 0.58) + 44, y: 24 } : { x: 40, y: 250 + 14 + 24 };
            const boxB = { x: offB.x, y: offB.y, w: wide ? w - offB.x - 10 : w - 50, h: boxA.h };

            // A: where each run landed against what the sensors reported.
            title(ctx, c, 'Each run: endpoint against the sensory estimate', 0, 0);
            const xt = []; for (let v = XMIN; v <= XMAX; v += boxA.w < 300 ? 10 : 5) xt.push(v);
            // Widen the endpoint axis when the reach is very noisy, so the dots
            // are not piled up at the edges.
            const yraw = TARGET + 3.5 * res.sdEndSim, ylim = yraw <= YLIM ? YLIM : Math.min(60, Math.ceil(yraw / 5) * 5);
            const ytk = ylim <= 15 ? [-10, -5, 0, 5, 10] : ylim <= 30 ? [-20, -10, 0, 10, 20] : [-40, -20, 0, 20, 40].filter(v => Math.abs(v) <= ylim);
            const A = D.axes(ctx, boxA, { xmin: XMIN, xmax: XMAX, ymin: -ylim, ymax: ylim, xticks: xt, yticks: ytk, xfmt: fmtAxis, yfmt: fmtAxis });
            ctx.save();
            ctx.font = c.font; ctx.fillStyle = c.muted;
            ctx.textAlign = 'center'; ctx.textBaseline = 'top';
            ctx.fillText('average of the sensory neurons (degrees)', boxA.x + boxA.w / 2, boxA.y + boxA.h + 20);
            ctx.textAlign = 'left'; ctx.fillText('endpoint (cm)', boxA.x + 4, boxA.y - 2);
            // targets and the decision bound
            ctx.strokeStyle = c.line; ctx.setLineDash([4, 3]); ctx.lineWidth = 1;
            for (const t of [-TARGET, TARGET]) { ctx.beginPath(); ctx.moveTo(boxA.x, A.y(t)); ctx.lineTo(boxA.x + boxA.w, A.y(t)); ctx.stroke(); }
            ctx.strokeStyle = c.muted;
            ctx.beginPath(); ctx.moveTo(A.x(0), boxA.y); ctx.lineTo(A.x(0), boxA.y + boxA.h); ctx.stroke();
            ctx.setLineDash([]);
            // the stimulus
            ctx.strokeStyle = c.third; ctx.lineWidth = 2;
            ctx.beginPath(); ctx.moveTo(A.x(res.s), boxA.y + boxA.h - 8); ctx.lineTo(A.x(res.s), boxA.y + boxA.h); ctx.stroke();
            // the decision's average transfer: expected endpoint for each estimate
            ctx.strokeStyle = c.muted; ctx.lineWidth = 1.25; ctx.globalAlpha = 0.8; ctx.beginPath();
            for (let i = 0; i <= 200; i++) {
                const x = XMIN + (XMAX - XMIN) * i / 200;
                const y = P.dec > 0 ? TARGET * (2 * Phi(x / P.dec) - 1) : (x > 0 ? TARGET : -TARGET);
                i ? ctx.lineTo(A.x(x), A.y(y)) : ctx.moveTo(A.x(x), A.y(y));
            }
            ctx.stroke(); ctx.globalAlpha = 1;
            // the runs
            for (let m = 0; m < RUNS; m++) {
                const xv = Math.min(XMAX, Math.max(XMIN, res.sHat[m]));
                const yv = Math.min(ylim, Math.max(-ylim, (res.wrong[m] ? -TARGET : TARGET) + res.err[m]));
                ctx.fillStyle = res.wrong[m] ? c.second : c.accent;
                ctx.globalAlpha = 0.55;
                ctx.beginPath(); ctx.arc(A.x(xv), A.y(yv), 2.2, 0, 2 * Math.PI); ctx.fill();
            }
            ctx.globalAlpha = 1;
            // labels on the plot
            ctx.font = c.font; ctx.textBaseline = 'bottom';
            ctx.fillStyle = c.muted; ctx.textAlign = 'right';
            ctx.fillText('right target', boxA.x + boxA.w - 2, A.y(TARGET) - 3);
            ctx.fillText('left target', boxA.x + boxA.w - 2, A.y(-TARGET) - 3);
            ctx.textAlign = 'left'; ctx.textBaseline = 'top';
            ctx.fillText('bound', A.x(0) + 4, A.y(ylim) + 2);
            ctx.fillStyle = c.third; ctx.textBaseline = 'bottom';
            ctx.fillText('stimulus', A.x(res.s) + 5, A.y(-ylim) - 1);
            ctx.textBaseline = 'top'; ctx.textAlign = 'left';
            ctx.fillStyle = c.accent; ctx.fillText(`● correct ${RUNS - res.nWrong}`, boxA.x + 6, A.y(5));
            ctx.fillStyle = c.second; ctx.fillText(`● wrong ${res.nWrong}`, boxA.x + 6, A.y(5) + 14);
            ctx.restore();

            // B: endpoint spread against the feedback gain.
            title(ctx, c, 'Endpoint error against feedback gain', offB.x - 40, offB.y - 24);
            const curve = []; let cmax = 0, cmin = Infinity, best = 0;
            for (let i = 0; i <= 190; i++) {
                const L = i / 100, v = endpointSD(L);
                curve.push(v); cmax = Math.max(cmax, v);
                if (v < cmin) { cmin = v; best = L; }
            }
            const lim = Math.max(cmin * 4, res.sdEndSim * 1.3, 0.1);
            // With every reach noise at zero the curve is flat at 0: keep a
            // small axis rather than a zero range (which drew nothing).
            const ymaxRaw = Math.max(0.1, Math.min(cmax, lim) * 1.05);
            const step = niceStep(ymaxRaw / 4), ymax = Math.max(step, Math.ceil(ymaxRaw / step) * step);
            const yt = []; for (let v = 0; v <= ymax + 1e-9; v += step) yt.push(+v.toFixed(6));
            const B = D.axes(ctx, boxB, { xmin: 0, xmax: 1.9, ymin: 0, ymax, xticks: [0, 0.5, 1, 1.5], yticks: yt, yfmt: v => fmtAxis(v) });
            ctx.save();
            ctx.font = c.font; ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'top';
            ctx.fillText('feedback gain L', boxB.x + boxB.w / 2, boxB.y + boxB.h + 20);
            ctx.textAlign = 'left'; ctx.textBaseline = 'top'; ctx.fillText('SD (cm)', boxB.x + 4, boxB.y - 2);
            ctx.beginPath(); ctx.rect(boxB.x, boxB.y - 1, boxB.w + 1, boxB.h + 1); ctx.clip();
            ctx.strokeStyle = c.ink; ctx.lineWidth = 1.5; ctx.beginPath();
            curve.forEach((v, i) => { const x = B.x(i / 100), y = B.y(Math.min(v, ymax * 1.2)); i ? ctx.lineTo(x, y) : ctx.moveTo(x, y); });
            ctx.stroke();
            // best gain
            if (cmax > 0) {
            ctx.strokeStyle = c.muted; ctx.setLineDash([3, 3]); ctx.lineWidth = 1;
            ctx.beginPath(); ctx.moveTo(B.x(best), B.y(cmin)); ctx.lineTo(B.x(best), boxB.y + boxB.h); ctx.stroke(); ctx.setLineDash([]);
            }
            // the simulated spread at the current gain, with its standard error
            const se = res.sdEndSim / Math.sqrt(2 * (RUNS - 1));
            const xL = B.x(P.gain);
            ctx.strokeStyle = c.accent; ctx.fillStyle = c.accent; ctx.lineWidth = 1.5;
            ctx.beginPath(); ctx.moveTo(xL, B.y(res.sdEndSim - 2 * se)); ctx.lineTo(xL, B.y(res.sdEndSim + 2 * se)); ctx.stroke();
            ctx.beginPath(); ctx.arc(xL, B.y(Math.min(res.sdEndSim, ymax * 1.2)), 4, 0, 2 * Math.PI); ctx.fill();
            ctx.restore();
            ctx.save(); ctx.font = c.font; ctx.textBaseline = 'top';
            const lx = boxB.x + boxB.w - 4;
            ctx.textAlign = 'right';
            const fw = ctx.measureText('formula').width;
            ctx.fillStyle = c.ink; ctx.fillText('formula', lx, boxB.y + 2);
            ctx.strokeStyle = c.ink; ctx.lineWidth = 1.5;
            ctx.beginPath(); ctx.moveTo(lx - fw - 18, boxB.y + 8); ctx.lineTo(lx - fw - 4, boxB.y + 8); ctx.stroke();
            ctx.fillStyle = c.accent; ctx.fillText(`● ${RUNS} runs, ±2 SE`, lx, boxB.y + 16);
            ctx.fillStyle = c.muted; ctx.fillText(cmax > 0 ? `best L ${best.toFixed(2)}` : 'no reach noise', lx, boxB.y + 30);
            ctx.restore();
        }
        function niceStep(x) {
            const p = Math.pow(10, Math.floor(Math.log10(x))), r = x / p;
            return (r <= 1 ? 1 : r <= 2 ? 2 : r <= 2.5 ? 2.5 : r <= 5 ? 5 : 10) * p;
        }

        function budgetLayout(w) {
            const wide = w >= 600;
            const legendH = wide ? 20 : w >= 470 ? 36 : 52;
            const rowH = 26, colH = 18 + 16 + 5 * rowH + 22 + 18;
            return { wide, legendH, rowH, colH, h: legendH + 8 + (wide ? colH : 2 * colH + 16) };
        }

        function drawBudget() {
            const { ctx, w } = cv.budget, c = D.colors(), lay = budgetLayout(w);
            ctx.clearRect(0, 0, w, lay.h);
            if (!res) return;
            ctx.save(); ctx.font = c.font; ctx.textBaseline = 'middle';
            // legend
            const items = [
                ['bar', c.accent, 'only this stage fresh (with interactions)'],
                ['thin', c.second, 'on its own (all fresh minus this one frozen)'],
                ['tick', c.ink, 'formula'],
            ];
            let lx = 0, ly = 8;
            for (const [kind, col, label] of items) {
                const tw = 16 + ctx.measureText(label).width + 16;
                if (lx + tw > w && lx > 0) { lx = 0; ly += 16; }
                ctx.fillStyle = col; ctx.strokeStyle = col;
                if (kind === 'bar') ctx.fillRect(lx, ly - 4, 12, 8);
                else if (kind === 'thin') ctx.fillRect(lx, ly - 2, 12, 4);
                else { ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(lx + 6, ly - 6); ctx.lineTo(lx + 6, ly + 6); ctx.stroke(); }
                ctx.fillStyle = c.muted; ctx.textAlign = 'left'; ctx.fillText(label, lx + 16, ly);
                lx += tw;
            }
            ctx.restore();

            const colW = lay.wide ? (w - 24) / 2 : w;
            const pct = v => `${Math.round(v * 100)}%`;
            const columns = [
                { out: 0, title: 'Choice: variance of a wrong choice',
                  sub: `all fresh: ${res.Vall[0].toFixed(3)} (${(100 * res.nWrong / RUNS).toFixed(1)}% wrong)` },
                { out: 1, title: 'Endpoint error from the chosen target',
                  sub: `all fresh: ${res.Vall[1].toFixed(3)} cm² (SD ${(10 * res.sdEndSim).toFixed(1)} mm)` },
            ];
            columns.forEach((col, i) => {
                const x0 = lay.wide ? i * (colW + 24) : 0;
                const y0 = lay.legendH + 8 + (lay.wide ? 0 : i * (lay.colH + 16));
                title(ctx, c, col.title, x0, y0);
                ctx.save(); ctx.font = c.font; ctx.fillStyle = c.muted; ctx.textBaseline = 'top'; ctx.textAlign = 'left';
                ctx.fillText(col.sub, x0, y0 + 17);
                const labW = 64, valW = 64;
                const bx = x0 + labW, bw = Math.max(60, colW - labW - valW), top = y0 + 36;
                const V = res.Vall[col.out], Vf = res.formula.all[col.out];
                const few = col.out === 0 && res.nWrong < 10;
                // grid at 0, 50, 100%
                ctx.strokeStyle = c.line; ctx.lineWidth = 1;
                for (const g of [0, 0.5, 1]) {
                    const x = Math.round(bx + g * bw) + 0.5;
                    ctx.beginPath(); ctx.moveTo(x, top - 2); ctx.lineTo(x, top + 5 * lay.rowH); ctx.stroke();
                    ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'top';
                    ctx.fillText(pct(g), Math.min(x, bx + bw - 12), top + 5 * lay.rowH + 3);
                }
                ctx.textAlign = 'right'; ctx.fillText('of V all', bx + bw + valW - 2, top + 5 * lay.rowH + 3);
                let sumOnly = 0, sumOwn = 0;
                for (let st = 0; st < 5; st++) {
                    const y = top + st * lay.rowH;
                    const vOnly = V > 0 ? res.only[st][col.out] / V : 0;
                    const vOwn = V > 0 ? (V - res.minus[st][col.out]) / V : 0;
                    sumOnly += vOnly; sumOwn += vOwn;
                    ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                    ctx.fillText(STAGES[st], x0, y + 8);
                    const clip = v => Math.max(0, Math.min(1.05, v)) * bw;
                    // With a handful of wrong choices the shares are mostly
                    // noise: draw them faintly, under the note that says so.
                    ctx.globalAlpha = few ? 0.3 : 1;
                    ctx.fillStyle = c.accent; ctx.fillRect(bx, y + 3, clip(vOnly), 9);
                    ctx.fillStyle = c.second; ctx.fillRect(bx, y + 14, clip(vOwn), 4);
                    ctx.globalAlpha = 1;
                    if (Vf > 0) {
                        ctx.strokeStyle = c.ink; ctx.lineWidth = 2;
                        for (const [fv, yy] of [[res.formula.only[st][col.out] / Vf, y + 1], [res.formula.own[st][col.out] / Vf, y + 12]]) {
                            const x = bx + clip(fv);
                            ctx.beginPath(); ctx.moveTo(x, yy); ctx.lineTo(x, yy + 8); ctx.stroke();
                        }
                    }
                    ctx.fillStyle = V > 0 ? c.ink : c.muted; ctx.textAlign = 'right';
                    ctx.fillText(V > 0 ? `${pct(vOnly)} / ${pct(Math.max(0, vOwn))}` : '0', bx + bw + valW - 2, y + 10);
                }
                ctx.textAlign = 'left'; ctx.textBaseline = 'top';
                ctx.fillStyle = few ? c.warn : c.muted;
                const note = V <= 0 ? 'No variance at all: every run gives the same answer.'
                    : few ? `Only ${res.nWrong} wrong choices: too few to budget.`
                    : `Sums: ${pct(sumOnly)} with interactions, ${pct(sumOwn)} on their own.`;
                ctx.fillText(note, x0, top + 5 * lay.rowH + 20);
                ctx.restore();
            });
        }

        // ---- Text
        const mm = v => `${(10 * v).toFixed(1)} mm`;
        const dg = v => `${v.toFixed(v < 10 ? 2 : 1)}°`;
        function biggest(out) {
            const V = res.Vall[out];
            if (V <= 0) return null;
            let best = -1, bv = -Infinity;
            for (let st = 0; st < 5; st++) if (res.only[st][out] > bv) { bv = res.only[st][out]; best = st; }
            return STAGES[best].toLowerCase();
        }
        function summary() {
            const r = res, name = P.stim === 'hard' ? 'Hard' : 'Easy';
            let t = `${name} stimulus, ${r.s}° from the boundary, ${RUNS} runs. `;
            t += `The average of ${r.N.toLocaleString('en-US')} neuron${r.N > 1 ? 's' : ''} misjudges it by ${dg(r.sdPopSim)} (SD; formula ${dg(r.sdPop)}, correlation floor ${dg(r.floor)}). `;
            t += `Noise referred to the stimulus at the decision: ${dg(r.sdIn)}. `;
            t += `Wrong choices: ${(100 * r.nWrong / RUNS).toFixed(1)}% (formula ${(100 * r.pWrong).toFixed(1)}%), each 20 cm off. `;
            t += `Slope of the decision's average curve at this stimulus (decision noise alone): ${r.decGain < 0.01 ? 'under 0.01' : r.decGain.toFixed(2)} cm per degree. `;
            t += `Endpoint error from the chosen target: SD ${mm(r.sdEndSim)} (formula ${mm(r.sdEnd)}). `;
            const bc = biggest(0), be = biggest(1);
            if (bc && r.nWrong >= 10) t += `Most choice variance: ${bc}. `;
            else if (bc) t += `Too few wrong choices to budget the choice. `;
            if (be) t += `Most endpoint variance: ${be}.`;
            return t.trim();
        }

        // ---- Scheduling: one recompute per frame, generation in slices.
        let frame = 0, visible = true;
        function schedule() { if (!frame) frame = requestAnimationFrame(tick); }
        function tick() {
            frame = 0;
            const t0 = performance.now();
            if (pending) {
                if (!visible || document.hidden) return;
                if (!fillPopulation(t0 + BUDGET_MS)) { schedule(); return; }
            }
            if (!Z) return;
            compute();
            const td = performance.now();
            drawRuns(); drawBudget();
            stats.drawMs = performance.now() - td;
            const text = summary();
            readout.textContent = text;
            if (announce) { announce = false; clearTimeout(sayTimer); D.say(root, text); }
            stats.frameMs = performance.now() - t0; stats.frames++;
        }
        if ('IntersectionObserver' in window) {
            new IntersectionObserver(es => { visible = es[0].isIntersecting; if (visible && pending) schedule(); }, { rootMargin: '200px' }).observe(root);
        }
        document.addEventListener('visibilitychange', () => { if (!document.hidden && pending) schedule(); });
        D.onChange(() => { if (res) { drawRuns(); drawBudget(); } });

        readout.textContent = 'Running the system 400 times…';
        newDraws();

        // For checking from the console or a test.
        window.demoA13 = {
            stats, P, get res() { return res; }, endpointSD, choiceVarFormula, Phi, stepLoop,
            recompute: () => { const t = performance.now(); compute(); drawRuns(); drawBudget(); return performance.now() - t; },
        };
    }
})();
