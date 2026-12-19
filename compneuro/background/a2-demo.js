/*
 * A2 "Try it": a Hodgkin-Huxley patch whose gates are a finite number of
 * random ion channels, run 20 times through the assignment's protocol
 * (50 ms at zero current, then a step for 100 ms).
 *
 * The model is the page's: c_m dV/dt = -I_Na - I_K - I_L + I(t), with the
 * squid-axon rate functions (rest at -65 mV), 60 sodium and 18 potassium
 * channels per square micrometer, and dt = 0.01 ms. Each potassium channel
 * is in one of 5 states (0 to 4 open n gates), each sodium channel in one of
 * 8 (0 to 3 open m gates, h open or shut). Every step, the number of channels
 * leaving each state is a binomial draw from its count, split among the
 * neighboring states in proportion to their rates (together, one multinomial
 * draw), all computed from the counts at the start of the step; then the
 * voltage is stepped with the new open fractions. The deterministic
 * reference uses the same order (gates first, then voltage), so the two
 * agree when the patch is large.
 *
 * Shortcuts for speed, none of which changes the statistics noticeably:
 *  - rates are read from a table at 0.05 mV spacing with linear interpolation;
 *  - a state whose expected number of departures in a step is small keeps an
 *    exponential "budget" and is only sampled in the steps where it runs out
 *    (exact: the chance of no departure is still (1 - p)^count);
 *  - binomial draws with variance above 9 use a normal approximation, from
 *    a table of the inverse normal distribution.
 * Starting counts are drawn from the resting probabilities at -65 mV.
 *
 * A run of 20 trials is 300,000 steps, a few hundred milliseconds of work,
 * so it is spread over animation frames (about 10 ms of work per frame), all
 * 20 trials advancing together. When it is done, the jitter at other patch
 * sizes is filled in the same way for the lower panel, stopping each trial
 * at its first spike after the step. Work pauses while the figure is off
 * screen or the tab is hidden.
 */
(function () {
    'use strict';

    // ---- Model constants (the page's table)
    const CM = 1, GNA = 120, ENA = 50, GK = 36, EK = -77, GL = 0.3, EL = -54.4;
    const RHO_NA = 60, RHO_K = 18;              // channels per square micrometer
    const DT = 0.01, T_HOLD = 50, T_END = 150;  // ms
    const NSTEP = Math.round(T_END / DT), STEP_ON = Math.round(T_HOLD / DT);
    const TRIALS = 20, V_REST = -65, V_REARM = -20;
    // The voltage panel shows 40 to 80 ms; only that stretch of each trace is kept.
    const WIN0 = 40, WIN1 = 80, I0 = Math.round(WIN0 / DT), I1 = Math.round(WIN1 / DT);
    const AREAS = [1, 2, 3, 5, 10, 20, 30, 50, 100, 200, 300, 500, 1000, 2000, 3000, 5000, 10000, 20000, 30000, 50000, 100000];
    const SWEEP = [12, 16, 4, 20, 0, 8, 10, 14, 6, 18, 2];   // indices into AREAS (1, 3, 10, ... 100,000 square micrometers)
    const MODES = { both: 0, na: 1, k: 2 };

    // ---- Rate functions (per ms, V in mV), with the 0/0 points caught
    const an = V => { const x = V + 55; return Math.abs(x) < 1e-7 ? 0.1 : 0.01 * x / (1 - Math.exp(-0.1 * x)); };
    const bn = V => 0.125 * Math.exp(-0.0125 * (V + 65));
    const am = V => { const x = V + 40; return Math.abs(x) < 1e-7 ? 1 : 0.1 * x / (1 - Math.exp(-0.1 * x)); };
    const bm = V => 4 * Math.exp(-0.0556 * (V + 65));
    const ah = V => 0.07 * Math.exp(-0.05 * (V + 65));
    const bh = V => 1 / (1 + Math.exp(-0.1 * (V + 35)));
    function steady(V) {
        const a = an(V), b = bn(V), c = am(V), d = bm(V), e = ah(V), f = bh(V);
        return { n: a / (a + b), m: c / (c + d), h: e / (e + f) };
    }

    // Table, per voltage: 0-5 the six rates times dt; 6-10 the chance a
    // potassium channel in state k leaves it in one step; 11-18 the same for
    // the 8 sodium states (index = open m gates + 4 * h); 19-31 the matching
    // hazards, -log(1 - p).
    const NC = 32, VLO = -120, VHI = 80, VRES = 0.05, NT = Math.round((VHI - VLO) / VRES) + 1;
    const TAB = new Float64Array(NT * NC);
    for (let i = 0; i < NT; i++) {
        const V = VLO + i * VRES, o = i * NC;
        const r = [an(V), bn(V), am(V), bm(V), ah(V), bh(V)].map(x => x * DT);
        for (let k = 0; k < 6; k++) TAB[o + k] = r[k];
        for (let k = 0; k < 5; k++) { const p = (4 - k) * r[0] + k * r[1]; TAB[o + 6 + k] = p; TAB[o + 19 + k] = -Math.log1p(-p); }
        for (let j = 0; j < 8; j++) {
            const k = j & 3, h = j >> 2;
            const p = (3 - k) * r[2] + k * r[3] + (h ? r[5] : r[4]);
            TAB[o + 11 + j] = p; TAB[o + 24 + j] = -Math.log1p(-p);
        }
    }
    const P = new Float64Array(NC);
    function look(V) {
        let f = (V - VLO) / VRES;
        if (!(f > 0)) f = 0; else if (f > NT - 1.0001) f = NT - 1.0001;
        const i = f | 0, w = f - i, o = i * NC;
        for (let k = 0; k < NC; k++) { const x = TAB[o + k]; P[k] = x + w * (TAB[o + NC + k] - x); }
    }

    // Inverse normal distribution (Acklam's approximation), tabulated once.
    function qnorm(p) {
        const a = [-39.69683028665376, 220.9460984245205, -275.9285104469687, 138.3577518672690, -30.66479806614716, 2.506628277459239];
        const b = [-54.47609879822406, 161.5858368580409, -155.6989798598866, 66.80131188771972, -13.28068155288572];
        const c = [-0.007784894002430293, -0.3223964580411365, -2.400758277161838, -2.549732539343734, 4.374664141464968, 2.938163982698783];
        const d = [0.007784695709041462, 0.3224671290700398, 2.445134137142996, 3.754408661907416];
        const tail = q => (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1);
        if (p < 0.02425) return tail(Math.sqrt(-2 * Math.log(p)));
        if (p > 0.97575) return -tail(Math.sqrt(-2 * Math.log(1 - p)));
        const q = p - 0.5, r = q * q;
        return (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * q / (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r + 1);
    }
    const QN = 8192, QT = new Float64Array(QN + 2);
    for (let i = 0; i <= QN; i++) QT[i] = qnorm((i + 0.5) / (QN + 1));
    QT[QN + 1] = QT[QN];

    // Binomial(n, p). P0 = (1 - p)^n if known (else pass -1). lo = 1 draws it
    // given that at least one event happened.
    function binomial(rand, n, p, P0, lo) {
        if (n <= 0 || p <= 0) return 0;
        if (p >= 1) return n;
        if (p > 0.5 && !lo) return n - binomial(rand, n, 1 - p, -1, 0);
        const np = n * p, v = np * (1 - p);
        if (v > 9) {
            const y = rand() * QN, i = y | 0;
            let x = Math.round(np + Math.sqrt(v) * (QT[i] + (y - i) * (QT[i + 1] - QT[i])));
            if (x < lo) x = lo;
            return x > n ? n : x;
        }
        if (P0 < 0) P0 = Math.exp(n * Math.log1p(-p));
        let u = rand();
        if (lo) u = P0 + u * (1 - P0);
        const s = p / (1 - p), a = (n + 1) * s;
        let r = P0, x = 0;
        while (u > r && x < n) { u -= r; x++; r *= a / x - s; }
        return x < lo ? lo : x;
    }
    function split(rand, out, q) {
        if (out < 10) { let u = 0; for (let i = 0; i < out; i++) if (rand() < q) u++; return u; }
        return binomial(rand, out, q, -1, 0);
    }
    function choose(n, k) { let c = 1; for (let i = 0; i < k; i++) c = c * (n - i) / (i + 1); return c; }

    // The deterministic model, same protocol and step order.
    function deterministic(amp) {
        const s = steady(V_REST);
        let V = V_REST, m = s.m, h = s.h, n = s.n, armed = true;
        const v = new Float32Array(I1 - I0), spikes = [];
        for (let i = 0; i < NSTEP; i++) {
            if (i >= I0 && i < I1) v[i - I0] = V;   // V at time i * DT
            look(V);
            m += P[2] * (1 - m) - P[3] * m; h += P[4] * (1 - h) - P[5] * h; n += P[0] * (1 - n) - P[1] * n;
            const I = i >= STEP_ON ? amp : 0;
            const Vn = V + DT * (-GNA * m * m * m * h * (V - ENA) - GK * n * n * n * n * (V - EK) - GL * (V - EL) + I) / CM;
            if (armed && V < 0 && Vn >= 0) { spikes.push((i + (0 - V) / (Vn - V)) * DT); armed = false; }
            if (Vn < V_REARM) armed = true;
            V = Vn;
        }
        return { v, spikes };
    }

    // One stochastic trial that can be advanced a few steps at a time.
    // mode 0: both kinds random; 1: sodium random, potassium smooth; 2: the reverse.
    function makeTrial(D, area, amp, mode, seed, keep, stopEarly) {
        const rand = D.rng(seed);
        const NNa = Math.round(RHO_NA * area), NK = Math.round(RHO_K * area);
        const s0 = steady(V_REST);
        const K = new Int32Array(5), Na = new Int32Array(8), dK = new Int32Array(5), dNa = new Int32Array(8);
        let left = NK, pl = 1;
        for (let k = 0; k < 5; k++) {
            const p = choose(4, k) * Math.pow(s0.n, k) * Math.pow(1 - s0.n, 4 - k);
            const c = k === 4 ? left : binomial(rand, left, Math.min(1, p / pl), -1, 0);
            K[k] = c; left -= c; pl -= p;
        }
        left = NNa; pl = 1;
        for (let j = 0; j < 8; j++) {
            const k = j & 3, h = j >> 2;
            const p = choose(3, k) * Math.pow(s0.m, k) * Math.pow(1 - s0.m, 3 - k) * (h ? s0.h : 1 - s0.h);
            const c = j === 7 ? left : binomial(rand, left, Math.min(1, p / pl), -1, 0);
            Na[j] = c; left -= c; pl -= p;
        }
        const BK = new Float64Array(5), BNa = new Float64Array(8);
        for (let k = 0; k < 5; k++) BK[k] = -Math.log(1 - rand());
        for (let j = 0; j < 8; j++) BNa[j] = -Math.log(1 - rand());
        const t = {
            i: 0, done: false, spikes: [], v: keep ? new Float32Array(I1 - I0) : null,
            V: V_REST, m: s0.m, h: s0.h, n: s0.n, armed: true,
        };
        t.advance = function (steps) {
            let V = t.V, m = t.m, h = t.h, n = t.n, armed = t.armed, i = t.i;
            const end = Math.min(NSTEP, i + steps), v = t.v, sp = t.spikes;
            for (; i < end; i++) {
                if (v && i >= I0 && i < I1) v[i - I0] = V;   // V at time i * DT
                look(V);
                const aN = P[0], bN = P[1], aM = P[2], bM = P[3], aH = P[4], bH = P[5];
                let fNa, fK;
                if (mode !== 2) {
                    let any = false;
                    for (let j = 0; j < 8; j++) {
                        const c = Na[j];
                        if (c === 0) continue;
                        const H = c * P[24 + j];
                        let out;
                        if (H < 3) {
                            BNa[j] -= H;
                            if (BNa[j] > 0) continue;
                            BNa[j] = -Math.log(1 - rand());
                            out = binomial(rand, c, P[11 + j], Math.exp(-H), 1);
                        } else {
                            out = binomial(rand, c, P[11 + j], Math.exp(-H), 0);
                            if (out === 0) continue;
                        }
                        if (!any) { dNa.fill(0); any = true; }
                        const k = j & 3, hj = j >> 2, pu = (3 - k) * aM, pd = k * bM, ph = hj ? bH : aH;
                        dNa[j] -= out;
                        if (pu > 0) { const u = split(rand, out, pu / (pu + pd + ph)); dNa[j + 1] += u; out -= u; }
                        if (pd > 0 && out > 0) { const d = split(rand, out, pd / (pd + ph)); dNa[j - 1] += d; out -= d; }
                        dNa[hj ? j - 4 : j + 4] += out;
                    }
                    if (any) for (let j = 0; j < 8; j++) Na[j] += dNa[j];
                    fNa = Na[7] / NNa;
                } else {
                    m += aM * (1 - m) - bM * m; h += aH * (1 - h) - bH * h; fNa = m * m * m * h;
                }
                if (mode !== 1) {
                    let any = false;
                    for (let k = 0; k < 5; k++) {
                        const c = K[k];
                        if (c === 0) continue;
                        const H = c * P[19 + k];
                        let out;
                        if (H < 3) {
                            BK[k] -= H;
                            if (BK[k] > 0) continue;
                            BK[k] = -Math.log(1 - rand());
                            out = binomial(rand, c, P[6 + k], Math.exp(-H), 1);
                        } else {
                            out = binomial(rand, c, P[6 + k], Math.exp(-H), 0);
                            if (out === 0) continue;
                        }
                        if (!any) { dK.fill(0); any = true; }
                        dK[k] -= out;
                        if (k === 0) dK[1] += out;
                        else if (k === 4) dK[3] += out;
                        else { const pu = (4 - k) * aN, u = split(rand, out, pu / (pu + k * bN)); dK[k + 1] += u; dK[k - 1] += out - u; }
                    }
                    if (any) for (let k = 0; k < 5; k++) K[k] += dK[k];
                    fK = K[4] / NK;
                } else {
                    n += aN * (1 - n) - bN * n; fK = n * n * n * n;
                }
                const I = i >= STEP_ON ? amp : 0;
                const Vn = V + DT * (-GNA * fNa * (V - ENA) - GK * fK * (V - EK) - GL * (V - EL) + I) / CM;
                if (armed && V < 0 && Vn >= 0) {
                    const ts = (i + (0 - V) / (Vn - V)) * DT;
                    sp.push(ts); armed = false;
                    if (stopEarly && ts >= T_HOLD) { i = NSTEP; V = Vn; break; }
                }
                if (Vn < V_REARM) armed = true;
                V = Vn;
            }
            t.V = V; t.m = m; t.h = h; t.n = n; t.armed = armed; t.i = i;
            if (i >= NSTEP) t.done = true;
            return t.done;
        };
        return t;
    }

    // ---- Statistics of the first spike after the step
    function quantile(sorted, q) {
        const x = q * (sorted.length - 1), i = Math.floor(x), j = Math.min(i + 1, sorted.length - 1);
        return sorted[i] + (x - i) * (sorted[j] - sorted[i]);
    }
    function sd(xs) {
        if (xs.length < 2) return null;
        const mu = xs.reduce((a, b) => a + b, 0) / xs.length;
        return Math.sqrt(xs.reduce((a, b) => a + (b - mu) * (b - mu), 0) / (xs.length - 1));
    }
    function summarize(trials) {
        const lat = [], quiet = [];
        let spontTrials = 0, spontSpikes = 0;
        for (const t of trials) {
            const before = t.spikes.filter(s => s < T_HOLD).length;
            const first = t.spikes.find(s => s >= T_HOLD);
            spontSpikes += before;
            if (before) spontTrials++;
            if (first !== undefined) { lat.push(first - T_HOLD); if (!before) quiet.push(first - T_HOLD); }
        }
        const sorted = lat.slice().sort((a, b) => a - b);
        return {
            fired: lat.length, spontTrials, spontSpikes, quietN: quiet.length,
            mean: lat.length ? lat.reduce((a, b) => a + b, 0) / lat.length : null,
            sd: sd(lat), quietSd: sd(quiet),
            robust: sorted.length >= 4 ? (quantile(sorted, 0.75) - quantile(sorted, 0.25)) / 1.35 : null,
            latencies: lat,
        };
    }

    // ---- Number formatting for the readout
    const fmtInt = x => Math.round(x).toLocaleString('en-US');
    const fmtMs = x => x === null ? 'n/a' : x >= 10 ? x.toFixed(0) : x >= 1 ? x.toFixed(1) : x >= 0.1 ? x.toFixed(2) : x.toFixed(3);
    const fmtN = x => x >= 1e6 ? (x / 1e6) + 'M' : x >= 1e3 ? (x / 1e3) + 'k' : String(x);
    const minus = s => String(s).replace(/-/g, '−');

    function init(root, D) {
        const $ = s => root.querySelector(s);
        const readout = $('#demo-a2-readout');
        const cvV = D.canvas($('#demo-a2-v'), w => Math.min(316, Math.max(226, w * 0.42 + 16)));
        const cvR = D.canvas($('#demo-a2-r'), w => Math.min(230, Math.max(170, w * 0.3)));
        const cvJ = D.canvas($('#demo-a2-j'), w => Math.min(300, Math.max(220, w * 0.42)));
        const newBtn = $('#demo-a2-new');

        let seed = 1, mode = 0, visible = !('IntersectionObserver' in window), announce = false;
        const area = D.slider(root, 'demo-a2-area', i => AREAS[i].toLocaleString('en-US') + ' µm²', () => queue(false));
        const amp = D.slider(root, 'demo-a2-amp', x => x.toFixed(1) + ' µA/cm²', () => queue(false));
        // The area output also gives the channel counts, for screen readers too.
        const areaText = () => {
            const A = AREAS[area.value];
            area.input.setAttribute('aria-valuetext', `${A.toLocaleString('en-US')} square micrometers, ${fmtInt(RHO_NA * A)} sodium and ${fmtInt(RHO_K * A)} potassium channels`);
        };
        area.input.addEventListener('input', areaText); areaText();
        const ampWords = () => amp.input.setAttribute('aria-valuetext', `${amp.value.toFixed(1)} microamperes per square centimeter`);
        amp.input.addEventListener('input', ampWords); ampWords();
        const seg = D.seg(root, v => { mode = MODES[v]; queue(false); });
        mode = MODES[seg.value] || 0;
        newBtn.addEventListener('click', () => { seed++; queue(false); });

        // ---- Runs and the cache of results per patch size
        const detCache = new Map();
        const getDet = a => { if (!detCache.has(a)) detCache.set(a, deterministic(a)); return detCache.get(a); };
        const results = new Map();   // key -> Map(area index -> summary)
        const keyOf = () => `${amp.value}|${mode}|${seed}`;
        const trialSeed = (ai, k) => (seed * 1000003 + ai * 7919 + k * 104729 + 12345) >>> 0;
        let run = null, sweep = null;

        function startRun() {
            const ai = area.value, a = AREAS[ai], key = keyOf();
            if (!results.has(key)) results.set(key, new Map());
            run = {
                key, ai, area: a, amp: amp.value, mode, det: getDet(amp.value), step: 0, next: 0, done: false, stats: null,
                trials: Array.from({ length: TRIALS }, (_, k) => makeTrial(D, a, amp.value, mode, trialSeed(ai, k), true, false)),
            };
            sweep = null;
        }

        // Work for up to `ms` milliseconds: the current run first, then the sweep.
        const CHUNK = 100;
        function work(ms) {
            const stop = performance.now() + ms;
            while (performance.now() < stop) {
                if (run && !run.done) {
                    // One trial's chunk at a time, so a large patch cannot overrun the budget.
                    run.trials[run.next].advance(CHUNK);
                    if (++run.next === TRIALS) {
                        run.next = 0;
                        run.step = Math.min(NSTEP, run.step + CHUNK);
                        if (run.step >= NSTEP) finishRun();
                    }
                    continue;
                }
                const table = run && results.get(run.key);
                if (!table || run.amp === 0) return false;
                if (!sweep) {
                    const ai = SWEEP.find(i => !table.has(i));
                    if (ai === undefined) return false;
                    sweep = { ai, k: 0, trials: [], cur: null };
                }
                if (!sweep.cur) sweep.cur = makeTrial(D, AREAS[sweep.ai], run.amp, run.mode, trialSeed(sweep.ai, sweep.k), false, true);
                if (sweep.cur.advance(400)) {
                    sweep.trials.push(sweep.cur); sweep.cur = null; sweep.k++;
                    if (sweep.k === TRIALS) { table.set(sweep.ai, summarize(sweep.trials)); sweep = null; dirtyCurve = true; writeReadout(); }
                }
            }
            return true;
        }
        function finishRun() {
            run.done = true;
            run.stats = summarize(run.trials);
            results.get(run.key).set(run.ai, run.stats);
            dirtyCurve = true;
            const text = writeReadout();
            if (announce) { D.say(root, text); announce = false; }
        }
        const hasWork = () => {
            if (!run) return false;
            if (!run.done) return true;
            if (run.amp === 0) return false;
            const table = results.get(run.key);
            return !!sweep || SWEEP.some(i => !table.has(i));
        };

        // ---- Readout
        function curveSummary() {
            if (run.amp === 0) return '';
            const table = results.get(run.key);
            const pts = [...table.entries()].sort((a, b) => a[0] - b[0]);
            const parts = [];
            // Smallest area from which every run patch size up has SD under 1 ms.
            let from = null;
            for (let j = pts.length - 1; j >= 0; j--) {
                const s = pts[j][1].sd;
                if (s !== null && s < 1) from = AREAS[pts[j][0]]; else break;
            }
            if (pts.length >= 3 && from !== null) parts.push(`Of the ${pts.length} patch sizes run so far, the SD is under 1 ms from ${from.toLocaleString('en-US')} µm² up.`);
            // Slope of log robust spread against log N, where spontaneous spikes are rare.
            const fit = pts.filter(([i, s]) => AREAS[i] >= 300 && s.robust > 0);
            if (fit.length >= 3) {
                const xs = fit.map(([i]) => Math.log10(RHO_NA * AREAS[i])), ys = fit.map(([, s]) => Math.log10(s.robust));
                const mx = xs.reduce((a, b) => a + b, 0) / xs.length, my = ys.reduce((a, b) => a + b, 0) / ys.length;
                let sxy = 0, sxx = 0;
                xs.forEach((x, i) => { sxy += (x - mx) * (ys[i] - my); sxx += (x - mx) * (x - mx); });
                parts.push(`From 300 µm² up, the robust spread falls with slope ${minus((sxy / sxx).toFixed(2))} against the channel count on log axes (1/√N gives ${minus('-0.5')}).`);
            }
            return parts.join(' ');
        }
        function writeReadout() {
            if (!run || !run.done) { readout.textContent = `Running 20 trials of a ${run.area.toLocaleString('en-US')} µm² patch…`; return; }
            const s = run.stats, A = run.area;
            const kinds = ['both kinds random', 'sodium random, potassium smooth', 'potassium random, sodium smooth'][run.mode];
            let text = `${A.toLocaleString('en-US')} µm²: ${fmtInt(RHO_NA * A)} sodium and ${fmtInt(RHO_K * A)} potassium channels, ${kinds}. `;
            text += `${s.spontTrials} of ${TRIALS} trials fired on their own during the 50 ms hold${s.spontSpikes ? ` (${s.spontSpikes} spike${s.spontSpikes === 1 ? '' : 's'})` : ''}. `;
            const detFirst = run.det.spikes.find(t => t >= T_HOLD);
            if (run.amp === 0) {
                const all = run.trials.reduce((a, t) => a + t.spikes.length, 0);
                text += `With the step current at zero there is no step: ${all} spike${all === 1 ? '' : 's'} in all over the 150 ms, ${(all / TRIALS / (T_END / 1000)).toFixed(1)} spikes/s per trial, all of them spontaneous.`;
            } else if (s.fired < 2) {
                text += `Only ${s.fired} trial${s.fired === 1 ? '' : 's'} fired after the step, too few to measure jitter.`;
            } else {
                text += `After the step to ${run.amp.toFixed(1)} µA/cm², ${s.fired} of ${TRIALS} fired; first spike on average ${fmtMs(s.mean)} ms after onset`;
                text += detFirst !== undefined ? ` (deterministic model ${fmtMs(detFirst - T_HOLD)} ms). ` : ' (the deterministic model does not fire). ';
                text += `Jitter: SD ${fmtMs(s.sd)} ms, robust spread ${fmtMs(s.robust)} ms`;
                text += s.spontTrials && s.quietSd !== null ? `; SD over the ${s.quietN} trials quiet in the hold ${fmtMs(s.quietSd)} ms.` : '.';
            }
            const more = curveSummary();
            readout.textContent = more ? text + ' ' + more : text;
            return text;
        }

        // ---- Drawing
        const PAD = { l: 48, r: 12, t: 10, b: 40 };
        function yLabel(ctx, c, text, y0, y1) {
            ctx.save(); ctx.fillStyle = c.muted; ctx.font = c.font; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
            ctx.translate(11, (y0 + y1) / 2); ctx.rotate(-Math.PI / 2); ctx.fillText(text, 0, 0); ctx.restore();
        }
        function xLabel(ctx, c, text, box) {
            ctx.save(); ctx.fillStyle = c.muted; ctx.font = c.font; ctx.textAlign = 'center'; ctx.textBaseline = 'top';
            ctx.fillText(text, box.x + box.w / 2, box.y + box.h + 22); ctx.restore();
        }
        const legend = (ctx, c, items, x, y) => {
            // items: [label, draw(ctx, x, y)], right-aligned column at x.
            ctx.save(); ctx.font = c.font; ctx.textBaseline = 'middle'; ctx.textAlign = 'right';
            const wMax = Math.max(...items.map(([label]) => ctx.measureText(label).width)) + 30;
            ctx.fillStyle = c.surface; ctx.globalAlpha = 0.85;
            ctx.fillRect(x - wMax - 4, y - 9, wMax + 8, items.length * 15 + 3);
            ctx.globalAlpha = 1;
            items.forEach(([label, mark], i) => {
                const yy = y + i * 15;
                ctx.fillStyle = c.ink; ctx.fillText(label, x, yy);
                const tw = ctx.measureText(label).width;
                mark(ctx, x - tw - 20, yy);
            });
            ctx.restore();
        };

        // A one-line legend, right-aligned at xRight, above the plot so it hides no data.
        function legendRow(ctx, c, items, xRight, y) {
            ctx.save(); ctx.font = c.font; ctx.textBaseline = 'middle'; ctx.textAlign = 'left';
            const gap = 12, mark = 19, widths = items.map(([label]) => ctx.measureText(label).width);
            let x = xRight - widths.reduce((a, b) => a + b, 0) - items.length * mark - (items.length - 1) * gap;
            items.forEach(([label, draw], i) => {
                draw(ctx, x, y); x += mark;
                ctx.fillStyle = c.ink; ctx.fillText(label, x, y); x += widths[i] + gap;
            });
            ctx.restore();
            return x;
        }

        function drawTraces() {
            const { ctx, w, h } = cvV, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            const box = { x: PAD.l, y: PAD.t + 32, w: w - PAD.l - PAD.r, h: h - PAD.t - 32 - PAD.b };
            const VMIN = -85, VMAX = 55;
            const ax = D.axes(ctx, box, {
                xmin: WIN0, xmax: WIN1, ymin: VMIN, ymax: VMAX,
                xticks: w < 420 ? [40, 50, 60, 70, 80] : [40, 45, 50, 55, 60, 65, 70, 75, 80], yticks: [-80, -40, 0, 40],
                yfmt: minus,
            });
            xLabel(ctx, c, 'time (ms)', box);
            yLabel(ctx, c, 'V (mV)', box.y, box.y + box.h);
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y - 6, box.w, box.h + 6); ctx.clip();
            // Step onset
            const xs = ax.x(T_HOLD);
            ctx.strokeStyle = c.muted; ctx.setLineDash([3, 3]);
            ctx.beginPath(); ctx.moveTo(xs, box.y); ctx.lineTo(xs, box.y + box.h); ctx.stroke(); ctx.setLineDash([]);
            const n = I1 - I0, stride = Math.max(1, Math.floor(n / box.w));
            const line = (v, upto) => {
                ctx.beginPath();
                for (let i = 0; i < upto; i += stride) {
                    const x = ax.x(WIN0 + i * DT), y = ax.y(Math.max(VMIN - 5, Math.min(VMAX + 5, v[i])));
                    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                }
                ctx.stroke();
            };
            if (run) {
                const upto = Math.max(0, Math.min(n, run.step - I0));
                ctx.lineWidth = 1;
                for (const pass of [0, 1]) {
                    for (const t of run.trials) {
                        const spont = t.spikes.some(s => s < T_HOLD);
                        if ((pass === 1) !== spont) continue;
                        ctx.strokeStyle = spont ? c.second : c.ink;
                        ctx.globalAlpha = spont ? 0.8 : 0.3;
                        line(t.v, upto);
                    }
                }
                ctx.globalAlpha = 1; ctx.strokeStyle = c.accent; ctx.lineWidth = 2;
                line(run.det.v, n);
                ctx.lineWidth = 1;
            }
            ctx.restore();
            // Labels above the plot
            ctx.save(); ctx.font = c.font; ctx.fillStyle = c.muted; ctx.textBaseline = 'bottom'; ctx.textAlign = 'center';
            ctx.fillText('step on', xs, box.y - 3);
            ctx.restore();
            const mk = (col, lw, alpha) => (cx, x, y) => { cx.save(); cx.strokeStyle = col; cx.lineWidth = lw; cx.globalAlpha = alpha; cx.beginPath(); cx.moveTo(x, y); cx.lineTo(x + 14, y); cx.stroke(); cx.restore(); };
            ctx.font = c.font;
            const long = ctx.measureText('deterministic model trials fired during hold').width + 3 * 19 + 2 * 12;
            const narrow = long > box.w;
            legendRow(ctx, c, [
                [narrow ? 'deterministic' : 'deterministic model', mk(c.accent, 2, 1)],
                ['trials', mk(c.ink, 1, 0.6)],
                [narrow ? 'fired in hold' : 'fired during hold', mk(c.second, 1.5, 1)],
            ], box.x + box.w, PAD.t + 2);
        }

        function drawRaster() {
            const { ctx, w, h } = cvR, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            const box = { x: PAD.l, y: PAD.t + 16, w: w - PAD.l - PAD.r, h: h - PAD.t - 16 - PAD.b };
            const ax = D.axes(ctx, box, { xmin: 0, xmax: T_END, ymin: 0, ymax: 1, xticks: w < 420 ? [0, 50, 100, 150] : [0, 25, 50, 75, 100, 125, 150], yticks: [] });
            xLabel(ctx, c, 'time (ms)', box);
            yLabel(ctx, c, 'trial', box.y, box.y + box.h);
            const xs = ax.x(T_HOLD), rowH = box.h / TRIALS;
            ctx.save();
            ctx.fillStyle = c.soft; ctx.fillRect(box.x + 1, box.y, xs - box.x - 1, box.h);
            ctx.font = c.font; ctx.fillStyle = c.muted; ctx.textBaseline = 'bottom'; ctx.textAlign = 'center';
            const ampText = run ? run.amp.toFixed(1) : amp.value.toFixed(1);
            ctx.fillText(w < 420 ? 'hold' : 'hold, 0 µA/cm²', (box.x + xs) / 2, box.y - 3);
            ctx.fillText(`step, ${ampText} µA/cm²`, (xs + box.x + box.w) / 2, box.y - 3);
            ctx.textAlign = 'right'; ctx.textBaseline = 'middle';
            ctx.fillText('1', box.x - 6, box.y + rowH / 2); ctx.fillText(String(TRIALS), box.x - 6, box.y + box.h - rowH / 2);
            if (run) {
                // Deterministic spike times, faint, behind the trials
                ctx.strokeStyle = c.accent; ctx.globalAlpha = 0.35; ctx.lineWidth = 1;
                ctx.beginPath();
                for (const s of run.det.spikes) { const x = Math.round(ax.x(s)) + 0.5; ctx.moveTo(x, box.y); ctx.lineTo(x, box.y + box.h); }
                ctx.stroke(); ctx.globalAlpha = 1;
                const upto = run.step * DT;
                ctx.lineWidth = Math.max(1.2, Math.min(2, w / 400));
                run.trials.forEach((t, k) => {
                    const y0 = box.y + k * rowH + rowH * 0.12, y1 = box.y + (k + 1) * rowH - rowH * 0.12;
                    let firstSeen = false;
                    for (const s of t.spikes) {
                        if (s > upto) break;
                        let col = c.ink;
                        if (s < T_HOLD) col = c.second;
                        else if (!firstSeen) { col = c.accent; firstSeen = true; }
                        ctx.strokeStyle = col;
                        const x = ax.x(s);
                        ctx.beginPath(); ctx.moveTo(x, y0); ctx.lineTo(x, y1); ctx.stroke();
                    }
                });
                // Progress cursor while a run is under way
                if (!run.done) {
                    const x = ax.x(upto);
                    ctx.strokeStyle = c.accent; ctx.globalAlpha = 0.5; ctx.lineWidth = 1;
                    ctx.beginPath(); ctx.moveTo(x, box.y); ctx.lineTo(x, box.y + box.h); ctx.stroke(); ctx.globalAlpha = 1;
                }
            }
            ctx.restore();
        }

        function drawCurve() {
            const { ctx, w, h } = cvJ, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            const box = { x: PAD.l, y: PAD.t + 6, w: w - PAD.l - PAD.r, h: h - PAD.t - 6 - PAD.b };
            const LX0 = Math.log10(30), LX1 = Math.log10(1.2e7), LY0 = Math.log10(0.002), LY1 = Math.log10(30);
            const ax = D.axes(ctx, box, {
                xmin: LX0, xmax: LX1, ymin: LY0, ymax: LY1, grid: true,
                xticks: [2, 3, 4, 5, 6], yticks: [-2, -1, 0, 1],
                xfmt: v => fmtN(Math.pow(10, v)), yfmt: v => String(Math.pow(10, v)),
            });
            xLabel(ctx, c, 'sodium channels in the patch (log scale)', box);
            yLabel(ctx, c, 'first-spike jitter (ms)', box.y, box.y + box.h);
            const X = N => ax.x(Math.log10(N)), Y = s => ax.y(Math.max(LY0, Math.min(LY1, Math.log10(s))));
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y, box.w, box.h); ctx.clip();
            ctx.font = c.font;
            // 1 ms line
            ctx.strokeStyle = c.muted; ctx.setLineDash([2, 3]);
            ctx.beginPath(); ctx.moveTo(box.x, Y(1)); ctx.lineTo(box.x + box.w, Y(1)); ctx.stroke(); ctx.setLineDash([]);
            ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'bottom';
            ctx.fillText('1 ms', box.x + box.w - 4, Y(1) - 2);
            if (run && run.amp === 0) {
                ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
                ctx.fillText('No step, so no jitter to measure.', box.x + box.w / 2, box.y + box.h * 0.3);
            } else if (run) {
                const table = results.get(run.key) || new Map();
                const pts = [...table.entries()].sort((a, b) => a[0] - b[0]);
                // This patch
                const xc = X(RHO_NA * run.area);
                ctx.strokeStyle = c.accent; ctx.globalAlpha = 0.45; ctx.setLineDash([4, 3]);
                ctx.beginPath(); ctx.moveTo(xc, box.y); ctx.lineTo(xc, box.y + box.h); ctx.stroke(); ctx.setLineDash([]); ctx.globalAlpha = 1;
                ctx.fillStyle = c.accent; ctx.textBaseline = 'top';
                const leftSide = xc > box.x + box.w * 0.6;
                ctx.textAlign = leftSide ? 'right' : 'left';
                ctx.fillText('this patch', xc + (leftSide ? -4 : 4), box.y + 2);
                // Reference slope -1/2 through the robust spread at the anchor
                const anchor = table.get(12) || (pts.length ? pts[pts.length - 1][1] : null);
                const anchorN = table.get(12) ? RHO_NA * AREAS[12] : pts.length ? RHO_NA * AREAS[pts[pts.length - 1][0]] : 0;
                if (anchor && anchor.robust > 0) {
                    const f = N => anchor.robust * Math.sqrt(anchorN / N);
                    ctx.strokeStyle = c.muted; ctx.setLineDash([6, 4]);
                    ctx.beginPath(); ctx.moveTo(X(30), ax.y(Math.log10(f(30)))); ctx.lineTo(X(1.2e7), ax.y(Math.log10(f(1.2e7)))); ctx.stroke(); ctx.setLineDash([]);
                }
                // Points: SD over all trials (filled), robust spread (open)
                const dot = (N, s, filled, col) => {
                    if (s === null || !(s > 0)) return;
                    ctx.beginPath(); ctx.arc(X(N), Y(s), 4, 0, 2 * Math.PI);
                    if (filled) { ctx.fillStyle = col; ctx.fill(); } else { ctx.strokeStyle = col; ctx.lineWidth = 1.6; ctx.stroke(); ctx.lineWidth = 1; }
                };
                for (const [i, s] of pts) { dot(RHO_NA * AREAS[i], s.robust, false, c.third); dot(RHO_NA * AREAS[i], s.sd, true, c.accent); }
                const cur = table.get(run.ai);
                if (cur && cur.sd > 0) { ctx.strokeStyle = c.ink; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(xc, Y(cur.sd), 7, 0, 2 * Math.PI); ctx.stroke(); ctx.lineWidth = 1; }
            }
            ctx.restore();
            const mDot = (col, filled) => (cx, x, y) => { cx.save(); cx.beginPath(); cx.arc(x + 7, y, 4, 0, 2 * Math.PI); if (filled) { cx.fillStyle = col; cx.fill(); } else { cx.strokeStyle = col; cx.lineWidth = 1.6; cx.stroke(); } cx.restore(); };
            const mDash = (cx, x, y) => { cx.save(); cx.strokeStyle = c.muted; cx.setLineDash([6, 4]); cx.beginPath(); cx.moveTo(x - 2, y); cx.lineTo(x + 16, y); cx.stroke(); cx.restore(); };
            // Bottom left is empty: small patches have large jitter.
            const items = [['SD, all trials', mDot(c.accent, true)], ['robust spread', mDot(c.third, false)], ['slope −1/2', mDash]];
            ctx.font = c.font;
            const lw = Math.max(...items.map(([t]) => ctx.measureText(t).width)) + 30;
            legend(ctx, c, items, box.x + lw + 8, box.y + box.h - items.length * 15 + 4);
        }

        let dirtyCurve = true;
        function drawAll(full) {
            const still = D.reduceMotion && run && !run.done;
            if (!still || full) { drawTraces(); drawRaster(); }
            if (dirtyCurve || full) {
                if (!D.reduceMotion || !hasWork() || full) { drawCurve(); dirtyCurve = false; }
            }
        }

        // ---- Scheduling: one rAF loop does about 10 ms of work, then draws.
        let raf = 0, pending = false;
        const BUDGET = 10;
        const active = () => visible && !document.hidden;
        function frame() {
            raf = 0;
            if (pending) {
                pending = false;
                startRun();
                writeReadout();
                if (!D.reduceMotion) drawAll(false);
            }
            if (!active()) return;
            const wasDone = run && run.done;
            work(BUDGET);
            drawAll(run && run.done && !wasDone);
            if (hasWork()) raf = requestAnimationFrame(frame);
            else drawAll(true);
        }
        function kick() { if (!raf) raf = requestAnimationFrame(frame); }
        function queue() { pending = true; announce = true; kick(); }

        D.onChange(() => { drawTraces(); drawRaster(); drawCurve(); });
        if ('IntersectionObserver' in window) {
            new IntersectionObserver(es => { visible = es[es.length - 1].isIntersecting; if (visible) kick(); }).observe(root);
        }
        document.addEventListener('visibilitychange', () => { if (!document.hidden) kick(); });

        startRun();
        writeReadout();
        drawAll(true);
        kick();

        // For checking from the console or a test.
        window.A2Demo = {
            get run() { return run; }, get results() { return results.get(run.key); },
            deterministic, makeTrial: (a, amp, m, s, keep, stop) => makeTrial(D, a, amp, m, s, keep, stop), summarize, AREAS,
            busy: () => hasWork() || pending,
            redraw: () => { drawTraces(); drawRaster(); drawCurve(); },
        };
    }

    Demo.mount('demo-a2', init);
})();
