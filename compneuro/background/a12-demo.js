/*
 * A12 "Try it": the whole loop on the page, run for 200 trials.
 *
 * The decision: x_(n+1) = x_n + v dt + s sqrt(dt) xi_n, s = 0.1, started at
 * a/2; x reaching a chooses the right-hand target, 0 the left. The correct
 * target is picked at random on each trial and the drift takes its sign.
 * Then a latency T0 = 0.2 s, then the reach.
 *
 * The body: a point mass m with damping b, stepped with semi-implicit Euler,
 * q += dt/m (F - b q), p += dt q. The plan is the minimum-jerk path of
 * signed distance D = +-A over a duration T; the command is
 * u = m^ (dq*)/dt + b^ q* with m^ = 1 kg, b = b^ = 5 N s/m, and the muscle
 * delivers F = u (1 + k xi_j), xi_j drawn once per 10 ms piece and held.
 * A trial succeeds if the choice was right and the hand ends within 1 cm of
 * the target (at +-10 cm) at t0 + T.
 *
 * Between trials (outcome feedback):
 *   amplitude  A_(n+1) = A_n - beta e_n, e_n the signed error along the reach,
 *              measured from the target the hand went to, on every trial;
 *   bound      a_(n+1) = a_n + rho (a0 - a_n) + da E_n, rho = 0.2, da = 0.01,
 *              E_n = 1 after a wrong choice, or (wrong credit) after any miss.
 * During the reach (online feedback, the stretch): u gains
 * Kp (p* - p^) + Kd (q* - q^), Kp = 100 N/m, Kd = 10 N s/m, with p^, q^ the
 * hand's position and velocity tau seconds ago plus sensory noise (1 mm and
 * 1 cm/s, held for 5 ms), or that plus a Smith predictor: a noise-free copy
 * of the body (with m^, b^) run on u, p^ = y + p_model(t) - p_model(t - tau).
 *
 * Every random number comes from its own seeded stream per trial (target,
 * evidence, muscle, senses), so the run with the between-trial updates and
 * the run without them see the same noise, as the page asks.
 *
 * Without online feedback the arm is linear, so a reach's endpoint is
 * D (mu1 + k sum_j c_j xi_j), with mu1 the noise-free endpoint of a unit
 * plan and c_j the endpoint's response to the j-th noise piece. That is the
 * same number the 0.1 ms stepping gives (checked in testing to 1e-12 m), at
 * a fraction of the cost, and it also gives the endpoint spread exactly,
 * which the reward-rate curves use. Reaches with online feedback are stepped.
 *
 * The run is computed a few trials per frame; the top panel replays the
 * trials one by one at their real speed.
 *
 * Plain canvas, no libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a12', init);

    function init(root, D) {
        // ---- Constants (SI units)
        const DT = 1e-4, SQDT = Math.sqrt(DT), S = 0.1, T0 = 0.2, T_ITI = 1;
        const M_HAT = 1, B = 5, B_HAT = 5, TARGET = 0.10, WIN = 0.01, A_START = 0.10;
        const PIECE = 100, SENSE = 50;                 // steps: 10 ms motor pieces, 5 ms sensory pieces
        const KP = 100, KD = 10, SIG_Y = 0.001, SIG_Q = 0.01;
        const RHO = 0.2, DA = 0.01, DEC_CAP = Math.round(5 / DT);
        const NTR = 200, BLOCK = 20, LAST = 100;
        const RING = 4096, MASK = RING - 1;             // history for delays up to 0.4 s
        const HOLD_MS = 450, FRAME_BUDGET = 10;

        const $ = s => root.querySelector(s);
        const readout = $('#demo-a12-readout');
        const pauseBtn = $('#demo-a12-pause');
        const cv = {
            trial: D.canvas($('#demo-a12-trial'), w => w < 520 ? 250 : 260),
            runs: D.canvas($('#demo-a12-runs'), w => w < 520 ? 400 : 380),
            budget: D.canvas($('#demo-a12-budget'), w => w < 560 ? 400 : 230),
        };
        const P = { amp: 'learn', bound: 'fixed', online: 'none', v: 0.2, a0: 0.12, T: 0.5, m: 1.2, k: 0.2, beta: 0.2, tau: 0.1, seed: 1 };
        const stats = { lastJobMs: 0, lastJobFrames: 0, computeMs: 0, maxChunkMs: 0, maxDrawMs: 0, budgetMs: 0, jobs: 0 };

        // ---- Number formats
        const minus = s => String(s).replace(/-/g, '−');
        const fx = (v, d) => { const r = v.toFixed(d); return +r === 0 ? (0).toFixed(d) : minus(r); };
        const pc = v => Math.round(100 * v) + '%';
        const mm = v => fx(v * 1000, Math.abs(v) < 0.01 ? 1 : 0) + ' mm';

        // ---- Controls
        const segAmp = D.seg($('#demo-a12-amp'), v => { P.amp = v; sync(); schedule(true); });
        const segBound = D.seg($('#demo-a12-bound'), v => { P.bound = v; schedule(true); });
        const segOnline = D.seg($('#demo-a12-online'), v => { P.online = v; sync(); schedule(true); });
        const sl = {
            v: D.slider(root, 'demo-a12-v', v => v.toFixed(2) + ' per s', v => { P.v = v; schedule(true); }),
            a0: D.slider(root, 'demo-a12-a', v => v.toFixed(2), v => { P.a0 = v; schedule(true); }),
            T: D.slider(root, 'demo-a12-T', v => v.toFixed(2) + ' s', v => { P.T = v; schedule(true); }),
            m: D.slider(root, 'demo-a12-m', v => v.toFixed(2) + ' kg' + (Math.abs(v - M_HAT) < 1e-9 ? ' (as assumed)' : ''), v => { P.m = v; schedule(true); }),
            k: D.slider(root, 'demo-a12-k', v => v === 0 ? 'off' : v.toFixed(2), v => { P.k = v; schedule(true); }),
            beta: D.slider(root, 'demo-a12-beta', v => P.amp === 'learn' ? v.toFixed(2) : 'not learning', v => { P.beta = v; schedule(true); }),
            tau: D.slider(root, 'demo-a12-tau', v => P.online === 'none' ? 'no online feedback' : Math.round(v) + ' ms', v => { P.tau = v / 1000; schedule(true); }),
        };
        P.amp = segAmp.value || 'learn'; P.bound = segBound.value || 'fixed'; P.online = segOnline.value || 'none';
        for (const k of Object.keys(sl)) P[k] = sl[k].value;
        P.tau = sl.tau.value / 1000;
        function sync() {
            sl.beta.input.disabled = P.amp !== 'learn';
            sl.tau.input.disabled = P.online === 'none';
            sl.beta.set(sl.beta.value); sl.tau.set(sl.tau.value);
        }
        sync();
        $('#demo-a12-new').addEventListener('click', () => { P.seed++; replay.n = 0; replay.t0 = null; schedule(true); });
        let paused = false;
        pauseBtn.addEventListener('click', () => {
            paused = !paused;
            pauseBtn.textContent = paused ? 'Play' : 'Pause';
            if (paused) { replay.t0 = null; drawTrial(); } else kick();
        });

        // ---- Random streams: one generator per trial and purpose
        function seedOf(a, b, c) {
            let h = 2166136261 >>> 0;
            for (const x of [a, b, c]) { h ^= x >>> 0; h = Math.imul(h, 16777619) >>> 0; h ^= h >>> 13; }
            return h;
        }
        const stream = (n, which) => D.rng(seedOf(P.seed * 7919 + 17, n + 1, which));

        // ---- Normal distribution and the A7 formulas
        function phi(z) {           // standard normal CDF (Abramowitz and Stegun 7.1.26 on erf)
            const x = Math.abs(z) / Math.SQRT2, t = 1 / (1 + 0.3275911 * x);
            const y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * Math.exp(-x * x);
            return z >= 0 ? 0.5 * (1 + y) : 0.5 * (1 - y);
        }
        function ddm(v, a) {        // accuracy and mean decision time for a start at a/2
            const z = v * a / (S * S);
            if (Math.abs(z) < 1e-9) return { pc: 0.5, dt: a * a / (4 * S * S) };
            return { pc: 1 / (1 + Math.exp(-z)), dt: a / (2 * v) * Math.tanh(z / 2) };
        }

        // ---- The plan for a duration T (unit distance), cached
        const plans = new Map();
        function plan(T) {
            const key = T.toFixed(4);
            let p = plans.get(key);
            if (p) return p;
            const N = Math.round(T / DT), Pp = new Float64Array(N + 1), Qp = new Float64Array(N + 1), U = new Float64Array(N + 1);
            for (let i = 0; i <= N; i++) {
                const f = i * DT / T, f2 = f * f, f3 = f2 * f, f4 = f3 * f;
                Pp[i] = 10 * f3 - 15 * f4 + 6 * f4 * f;
                Qp[i] = (30 * f2 - 60 * f3 + 30 * f4) / T;
                U[i] = M_HAT * (60 * f - 180 * f2 + 120 * f3) / (T * T) + B_HAT * Qp[i];
            }
            p = { N, P: Pp, Q: Qp, U };
            if (plans.size > 80) plans.clear();
            plans.set(key, p);
            return p;
        }

        // Endpoint of the open-loop arm as a linear sum. h[n] is the position n
        // steps after a unit force on one step, so the endpoint's response to a
        // force at step i of N is h[N - i].
        const impulse = { m: -1, h: null };
        function impulseFor(m, N) {
            if (impulse.m !== m || impulse.h.length < N + 1) {
                const n = Math.max(N + 1, 8001), h = new Float64Array(n);
                let q = DT / m, p = DT * q; h[1] = p;
                for (let j = 2; j < n; j++) { q += DT / m * (-B * q); p += DT * q; h[j] = p; }
                impulse.m = m; impulse.h = h;
            }
            return impulse.h;
        }
        function openLoop(T, m) {
            const pl = plan(T), N = pl.N, h = impulseFor(m, N), U = pl.U;
            const J = Math.ceil(N / PIECE), c = new Float64Array(J);
            let v = 0, p = 0;
            for (let j = 0; j < J; j++) {
                let s = 0;
                for (let i = j * PIECE, e = Math.min(N, i + PIECE); i < e; i++) s += U[i] * h[N - i];
                c[j] = s; v += s * s; p += s;
            }
            // p, the sum of every step's effect, is the noise-free endpoint
            return { mu1: p, c, sd1: Math.sqrt(v) };          // per unit distance; sd1 per unit k
        }

        // ---- One decision. Returns the choice (+1 right, -1 left), its time, and optionally the path.
        function decide(n, a, rec) {
            const right = stream(n, 1)() < 0.5;
            const vs = right ? P.v : -P.v, g = D.gauss(stream(n, 2));
            const drift = vs * DT, sd = S * SQDT;
            let x = a / 2, i = 0;
            if (rec) rec.x.push(x);
            while (i < DEC_CAP) {
                x += drift + sd * g(); i++;
                if (rec && i % 10 === 0) rec.x.push(x);
                if (x >= a || x <= 0) break;
            }
            if (rec) rec.x.push(Math.min(a, Math.max(0, x)));
            const choice = x >= a ? 1 : x <= 0 ? -1 : (x > a / 2 ? 1 : -1);
            return { right, choice, t: i * DT };
        }

        // ---- One reach of signed distance Dist, stepped. Returns the endpoint.
        const hist = { p: new Float64Array(RING), q: new Float64Array(RING), pm: new Float64Array(RING), qm: new Float64Array(RING) };
        function reachStepped(n, Dist, rec) {
            const pl = plan(P.T), N = pl.N, U = pl.U, PP = pl.P, QQ = pl.Q;
            const g = D.gauss(stream(n, 3));
            const mode = P.online === 'none' ? 0 : P.online === 'delay' ? 1 : 2;
            const gs = mode ? D.gauss(stream(n, 4)) : null;
            const lag = Math.round(P.tau / DT), m = P.m, k = P.k;
            const hp = hist.p, hq = hist.q, hpm = hist.pm, hqm = hist.qm;
            if (mode) { hp.fill(0); hq.fill(0); hpm.fill(0); hqm.fill(0); }
            let p = 0, q = 0, pm = 0, qm = 0, xi = 0, ey = 0, eq = 0;
            if (rec) rec.p.push(0);
            for (let i = 0; i < N; i++) {
                if (i % PIECE === 0) xi = g();
                let u = Dist * U[i];
                if (mode) {
                    const w = i & MASK;
                    hp[w] = p; hq[w] = q; hpm[w] = pm; hqm[w] = qm;
                    if (i % SENSE === 0) { ey = SIG_Y * gs(); eq = SIG_Q * gs(); }
                    const j = (i - lag) & MASK, old = i >= lag;
                    let ph = (old ? hp[j] : 0) + ey, qh = (old ? hq[j] : 0) + eq;
                    if (mode === 2) { ph += pm - (old ? hpm[j] : 0); qh += qm - (old ? hqm[j] : 0); }
                    u += KP * (Dist * PP[i] - ph) + KD * (Dist * QQ[i] - qh);
                    qm += DT / M_HAT * (u - B_HAT * qm); pm += DT * qm;
                }
                const F = u * (1 + k * xi);
                q += DT / m * (F - B * q); p += DT * q;
                if (rec && (i + 1) % 10 === 0) rec.p.push(p);
            }
            if (rec && N % 10) rec.p.push(p);
            return p;
        }

        // ---- The run: both loops (with and without the between-trial updates) on the same noise.
        let data = null, job = null;
        function newRun() {
            const mk = () => ({ A: new Float64Array(NTR), a: new Float64Array(NTR), err: new Float64Array(NTR), tdec: new Float64Array(NTR), correct: new Uint8Array(NTR), hit: new Uint8Array(NTR), ok: new Uint8Array(NTR), choice: new Int8Array(NTR), right: new Uint8Array(NTR) });
            return { P: { ...P }, done: 0, w: mk(), wo: mk(), ol: null, z: new Float64Array(NTR), zDone: new Uint8Array(NTR), complete: false, budget: null };
        }
        function trialEndpoint(d, n, Dist) {
            if (P.online === 'none') {
                if (!d.zDone[n]) {
                    const g = D.gauss(stream(n, 3)), c = d.ol.c;
                    let z = 0;
                    for (let j = 0; j < c.length; j++) z += c[j] * g();
                    d.z[n] = z; d.zDone[n] = 1;
                }
                return Dist * (d.ol.mu1 + P.k * d.z[n]);
            }
            return reachStepped(n, Dist);
        }
        function runTrial(d, r, n, st, cache) {
            r.A[n] = st.A; r.a[n] = st.a;
            let dec;
            if (cache && cache.a === st.a) dec = cache.dec;
            else dec = decide(n, st.a);
            if (cache && cache.a === undefined && st.a === P.a0) { cache.a = st.a; cache.dec = dec; }
            const Dist = dec.choice * st.A;
            let end;
            if (cache && cache.Dist === Dist) end = cache.end;
            else { end = trialEndpoint(d, n, Dist); if (cache && cache.Dist === undefined) { cache.Dist = Dist; cache.end = end; } }
            const e = dec.choice * end - TARGET;
            const correct = dec.choice === (dec.right ? 1 : -1);
            const hit = Math.abs(e) <= WIN;
            r.err[n] = e; r.tdec[n] = dec.t; r.correct[n] = correct; r.hit[n] = hit; r.ok[n] = correct && hit;
            r.choice[n] = dec.choice; r.right[n] = dec.right;
            return { e, correct, ok: correct && hit };
        }
        function* runGen(d) {
            d.ol = openLoop(P.T, P.m);
            const t0 = performance.now();
            d.budget = budgetCurves();
            stats.budgetMs = performance.now() - t0;
            const sw = { A: A_START, a: P.a0 }, so = { A: A_START, a: P.a0 };
            for (let n = 0; n < NTR; n++) {
                const cache = {};
                const rw = runTrial(d, d.w, n, sw, cache);
                runTrial(d, d.wo, n, so, cache);
                if (P.amp === 'learn') sw.A = Math.min(0.2, Math.max(0.02, sw.A - P.beta * rw.e));
                if (P.bound !== 'fixed') {
                    const E = P.bound === 'choice' ? !rw.correct : !rw.ok;
                    sw.a = sw.a + RHO * (P.a0 - sw.a) + (E ? DA : 0);
                }
                d.done = n + 1;
                yield;
            }
            d.complete = true;
        }

        // ---- Reward-rate curves: exact for the arm without online feedback,
        // at steady state (amplitude learned, with the extra spread its
        // trial-to-trial corrections add, or fixed at 10 cm), bound at rest.
        function budgetCurves() {
            const steady = T => {
                const o = T === P.T && data && data.ol ? data.ol : openLoop(T, P.m);
                const A = P.amp === 'learn' ? TARGET / o.mu1 : A_START;
                const bias = A * o.mu1 - TARGET;
                let sd = A * P.k * o.sd1;
                if (P.amp === 'learn') {
                    // A_n itself jitters as it chases each noisy error. With
                    // A_n = A* + d_n and r = beta mu1, d_(n+1) = (1 - r) d_n - beta (noise),
                    // so the stationary var(d) = beta^2 sd^2 / (1 - (1 - r)^2 - c) and the
                    // endpoint variance gains mu1^2 var(d) (c, the noise's own scaling with A, is tiny).
                    const r = P.beta * o.mu1, ks = P.k * o.sd1, c = P.beta * P.beta * ks * ks;
                    const vd = P.beta * P.beta * sd * sd / Math.max(1e-12, 1 - (1 - r) * (1 - r) - c);
                    sd = Math.sqrt(sd * sd + (o.mu1 * o.mu1 + ks * ks) * vd);
                }
                sd = Math.max(1e-9, sd);
                return phi((WIN - bias) / sd) - phi((-WIN - bias) / sd);
            };
            const rr = (a, T, ph) => { const d = ddm(P.v, a); return { rr: d.pc * ph / (T0 + d.dt + T + T_ITI), pc: d.pc, dt: d.dt, ph }; };
            const Ts = [], As = [];
            for (let T = 0.2; T <= 0.8 + 1e-9; T += 0.02) { const t = Math.round(T * 100) / 100; Ts.push({ x: t, ...rr(P.a0, t, steady(t)) }); }
            const phNow = steady(P.T);
            for (let a = 0.04; a <= 0.24 + 1e-9; a += 0.004) { const x = Math.round(a * 1000) / 1000; As.push({ x, ...rr(x, P.T, phNow) }); }
            const best = arr => arr.reduce((b, c) => c.rr > b.rr ? c : b);
            return { Ts, As, now: rr(P.a0, P.T, phNow), bestT: best(Ts), bestA: best(As) };
        }

        // ---- Scheduling: one restart per frame, then the run a few trials per frame
        let restart = false, announce = false, rafJob = 0;
        function schedule(user) {
            restart = true; announce = announce || !!user;
            if (!rafJob) rafJob = requestAnimationFrame(pump);
        }
        let jobStart = 0, jobFrames = 0;
        function pump() {
            rafJob = 0;
            const t0 = performance.now();
            if (restart) {
                restart = false;
                data = newRun(); job = runGen(data);
                jobStart = t0; jobFrames = 0; stats.maxChunkMs = 0; stats.computeMs = 0; stats.maxDrawMs = 0; stats.jobs++;
            }
            if (job) {
                jobFrames++;
                while (performance.now() - t0 < FRAME_BUDGET) {
                    if (job.next().done) { job = null; break; }
                }
                const used = performance.now() - t0;
                stats.maxChunkMs = Math.max(stats.maxChunkMs, used); stats.computeMs += used;
                if (!job) {
                    stats.lastJobMs = performance.now() - jobStart; stats.lastJobFrames = jobFrames;
                    finish();
                } else rafJob = requestAnimationFrame(pump);
            }
            const t1 = performance.now();
            drawRuns(); drawBudget();
            if (!replay.raf) drawTrial();
            stats.maxDrawMs = Math.max(stats.maxDrawMs, performance.now() - t1);
            kick();
        }

        // ---- Summaries
        function summary(r, from, to) {
            let ok = 0, cor = 0, hit = 0, td = 0, se = 0, se2 = 0, nc = 0;
            for (let n = from; n < to; n++) {
                ok += r.ok[n]; cor += r.correct[n]; td += r.tdec[n];
                if (r.correct[n]) { nc++; hit += r.hit[n]; }
                se += r.err[n]; se2 += r.err[n] * r.err[n];
            }
            const N = to - from, me = se / N;
            const pOk = ok / N, mdt = td / N;
            return { N, pOk, pc: cor / N, ph: nc ? hit / nc : 0, mdt, me, sde: Math.sqrt(Math.max(0, se2 / N - me * me)), rr: pOk / (T0 + mdt + data.P.T + T_ITI) };
        }
        function describe() {
            const d = data, p = d.P;
            const all = summary(d.w, 0, NTR), last = summary(d.w, NTR - LAST, NTR), lastWo = summary(d.wo, NTR - LAST, NTR);
            const f = ddm(p.v, p.a0);
            const upd = p.amp === 'learn' || p.bound !== 'fixed';
            let t = `Choices correct ${pc(all.pc)} (the A7 formula gives ${pc(f.pc)} at the resting bound), mean decision time ${all.mdt.toFixed(2)} s (formula ${f.dt.toFixed(2)} s). `;
            t += `Over the last ${LAST} trials: ${pc(last.ph)} of correct choices hit, success ${pc(last.pOk)}`;
            t += upd ? `, against ${pc(lastWo.pOk)} without the between-trial updates on the same noise. ` : ' (no between-trial updates are on). ';
            t += `Endpoint error ${mm(last.me)} on average, spread (SD) ${mm(last.sde)}. `;
            if (p.amp === 'learn') t += `Learned amplitude ${(d.w.A[NTR - 1] * 100).toFixed(1)} cm. `;
            if (p.bound !== 'fixed') {
                let ma = 0; for (let n = NTR - LAST; n < NTR; n++) ma += d.w.a[n];
                t += `Mean bound ${(ma / LAST).toFixed(3)} (resting ${p.a0.toFixed(2)}). `;
            }
            t += `Reward rate ${last.rr.toFixed(2)} successes per second.`;
            const short = `Success ${pc(last.pOk)} over the last ${LAST} trials` + (upd ? `, ${pc(lastWo.pOk)} without the updates` : '') + `; reward rate ${last.rr.toFixed(2)} per second.`;
            return { t, short, last };
        }
        function finish() {
            const r = describe();
            readout.textContent = r.t;
            if (announce) D.say(root, r.short);
            announce = false;
        }

        // ---- The replay of one trial, recorded on demand from its stored state
        const replay = { n: 0, t0: null, raf: 0, rec: null, recKey: '', holdUntil: 0 };
        function record(n) {
            const d = data, key = d.P.seed + ':' + JSON.stringify(d.P) + ':' + n;
            if (replay.recKey === key) return replay.rec;
            const r = d.w, rec = { x: [], p: [] };
            decide(n, r.a[n], rec);
            const Dist = r.choice[n] * r.A[n];
            const end = reachStepped(n, Dist, rec);
            replay.rec = { ...rec, n, a: r.a[n], Dist, tdec: r.tdec[n], end, err: r.err[n], ok: r.ok[n], correct: r.correct[n], hit: r.hit[n], right: r.right[n], T: d.P.T };
            replay.recKey = key;
            return replay.rec;
        }
        // The previous few trials' endpoints, drawn faintly behind the current one.
        const ghosts = n => {
            const out = [], r = data.w;
            for (let j = Math.max(0, n - 6); j < n && j < data.done; j++) {
                out.push({ t: r.tdec[j] + T0 + data.P.T, e: r.choice[j] * (TARGET + r.err[j]), hit: r.hit[j], correct: r.correct[j] });
            }
            return out;
        };
        const animating = () => !paused && visible && !document.hidden && !D.reduceMotion;
        function kick() { if (!replay.raf && animating() && data) replay.raf = requestAnimationFrame(tick); }
        function tick(now) {
            replay.raf = 0;
            if (!animating() || !data) { drawTrial(); return; }
            if (!data.done) { replay.raf = requestAnimationFrame(tick); return; }
            if (replay.n >= data.done) replay.n = data.done - 1;
            if (replay.t0 === null) {
                if (now < replay.holdUntil) { replay.raf = requestAnimationFrame(tick); return; }
                replay.t0 = now;
            }
            const rec = record(replay.n);
            const total = rec.tdec + T0 + rec.T;
            const t = (now - replay.t0) / 1000;
            drawTrial(t);
            if (t >= total) {
                replay.t0 = null; replay.holdUntil = now + HOLD_MS;
                replay.n = (replay.n + 1) % NTR;
                if (replay.n >= data.done) replay.n = 0;
                drawRuns();
            }
            replay.raf = requestAnimationFrame(tick);
        }
        let visible = true;
        if ('IntersectionObserver' in window) new IntersectionObserver(es => { visible = es[0].isIntersecting; kick(); }).observe(root);
        document.addEventListener('visibilitychange', kick);

        // ---- Drawing helpers
        function text(ctx, s, x, y, align, base, color) {
            ctx.textAlign = align || 'left'; ctx.textBaseline = base || 'alphabetic';
            if (color) ctx.fillStyle = color;
            ctx.fillText(s, x, y);
        }
        function vlabel(ctx, s, x, y) {
            ctx.save(); ctx.translate(x, y); ctx.rotate(-Math.PI / 2); ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(s, 0, 0); ctx.restore();
        }
        function dot(ctx, x, y, r, fill, stroke) {
            ctx.beginPath(); ctx.arc(x, y, r, 0, 2 * Math.PI);
            if (fill) { ctx.fillStyle = fill; ctx.fill(); }
            if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = 1.3; ctx.stroke(); ctx.lineWidth = 1; }
        }
        const outcomeColor = (c, correct, hit) => !correct ? c.third : hit ? c.accent : c.second;
        function legend(ctx, c, items, x, y, maxX) {
            ctx.font = c.font; ctx.textBaseline = 'middle'; ctx.textAlign = 'left';
            let cx = x, cy = y;
            for (const it of items) {
                const w = 14 + ctx.measureText(it.label).width + 12;
                if (cx + w > maxX && cx > x) { cx = x; cy += 15; }
                it.mark(cx + 5, cy);
                ctx.fillStyle = c.muted; ctx.fillText(it.label, cx + 13, cy);
                cx += w;
            }
            return cy;
        }

        // ---- Top panel: one trial in time
        function drawTrial(t) {
            const { ctx, w, h } = cv.trial, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            ctx.font = c.font;
            if (!data || !data.done) { text(ctx, 'Running the trials…', w / 2, h / 2, 'center', 'middle', c.muted); return; }
            const n = D.reduceMotion ? data.done - 1 : Math.min(replay.n, data.done - 1);
            const rec = record(n);
            const total = rec.tdec + T0 + rec.T;
            if (t === undefined || t > total || !animating()) t = total;
            const tEnd = Math.max(1.6, Math.ceil((total + 0.05) * 5) / 5);
            const narrow = w < 560;
            const L = 50, R = 12, top = narrow ? 38 : 24, bot = h - 24, gap = 16;
            const hx = Math.round((bot - top - gap) * 0.36);
            const xb = { x: L, y: top, w: w - L - R, h: hx }, pb = { x: L, y: top + hx + gap, w: w - L - R, h: bot - top - hx - gap };
            const X = s => xb.x + s / tEnd * xb.w;
            // header
            const tag = !rec.correct ? 'wrong choice' : rec.hit ? 'hit' : 'correct choice, missed';
            const head = `Trial ${n + 1} of ${NTR}: the ${rec.right ? 'right' : 'left'} target is correct`;
            text(ctx, head, narrow ? 4 : L, 9, 'left', 'middle', c.ink);
            // phases: shade latency
            const td = rec.tdec;
            ctx.fillStyle = c.soft;
            ctx.fillRect(X(td), top, X(td + T0) - X(td), bot - top);
            if (xb.w > 300) text(ctx, 'latency', (X(td) + X(td + T0)) / 2, top + 9, 'center', 'middle', c.muted);
            // decision strip
            const a = rec.a, yx = v => xb.y + xb.h - (v + 0.06 * a) / (1.12 * a) * xb.h;
            ctx.strokeStyle = c.line; ctx.setLineDash([4, 3]);
            for (const v of [0, a]) { ctx.beginPath(); ctx.moveTo(xb.x, yx(v)); ctx.lineTo(xb.x + xb.w, yx(v)); ctx.stroke(); }
            ctx.beginPath(); ctx.moveTo(xb.x, yx(a / 2)); ctx.lineTo(X(td), yx(a / 2)); ctx.globalAlpha = 0.5; ctx.stroke(); ctx.globalAlpha = 1;
            ctx.setLineDash([]);
            ctx.fillStyle = c.muted;
            text(ctx, a.toFixed(Math.abs(a * 100 - Math.round(a * 100)) < 1e-6 ? 2 : 3), L - 4, yx(a), 'right', 'middle');
            text(ctx, '0', L - 4, yx(0), 'right', 'middle');
            ctx.save(); ctx.font = c.font; ctx.fillStyle = c.muted; vlabel(ctx, 'evidence x', 10, xb.y + xb.h / 2); ctx.restore();
            if (xb.w > 330) { text(ctx, 'choose right', xb.x + xb.w - 2, yx(a) + 8, 'right', 'middle', c.muted); text(ctx, 'choose left', xb.x + xb.w - 2, yx(0) - 7, 'right', 'middle', c.muted); }
            const nx = rec.x.length;
            const showX = Math.min(nx, Math.floor(Math.min(t, td) / 0.001) + 1);
            ctx.strokeStyle = c.accent; ctx.lineWidth = 1.2; ctx.beginPath();
            for (let i = 0; i < showX; i++) {
                const s = i === nx - 1 ? td : i * 0.001;
                const xx = X(s), yy = yx(rec.x[i]);
                if (i === 0) ctx.moveTo(xx, yy); else ctx.lineTo(xx, yy);
            }
            if (t >= td) { ctx.lineTo(X(td), yx(rec.x[nx - 1])); }
            ctx.stroke(); ctx.lineWidth = 1;
            // hand strip
            // The hand's scale grows when a delayed loop flings it past the targets.
            let big = Math.abs(rec.Dist);
            for (const v of rec.p) big = Math.max(big, Math.abs(v));
            const PMAX = Math.max(0.16, Math.ceil(big * 1.1 / 0.05) * 0.05);
            const yp = v => pb.y + pb.h / 2 - Math.max(-PMAX, Math.min(PMAX, v)) / PMAX * (pb.h / 2);
            for (const s of [-1, 1]) {
                const good = (s === 1) === rec.right;
                ctx.fillStyle = good ? c.accent : c.soft;
                if (good) ctx.globalAlpha = c.dark ? 0.28 : 0.18;
                ctx.fillRect(pb.x, yp(s * TARGET + WIN), pb.w, yp(s * TARGET - WIN) - yp(s * TARGET + WIN));
                ctx.globalAlpha = 1;
            }
            ctx.strokeStyle = c.line;
            ctx.beginPath(); ctx.moveTo(pb.x, yp(0)); ctx.lineTo(pb.x + pb.w, yp(0)); ctx.stroke();
            ctx.fillStyle = c.muted;
            const pstep = PMAX > 0.45 ? 0.2 : 0.1;
            for (let v = -Math.floor(PMAX / pstep + 1e-9) * pstep; v <= PMAX + 1e-9; v += pstep) text(ctx, minus(String(Math.round(v * 100))), L - 4, yp(v), 'right', 'middle');
            ctx.save(); ctx.fillStyle = c.muted; vlabel(ctx, 'hand (cm)', 10, pb.y + pb.h / 2); ctx.restore();
            if (pb.w > 300) {
                text(ctx, 'right target', pb.x + 4, yp(TARGET + WIN) - 6, 'left', 'middle', c.muted);
                text(ctx, 'left target', pb.x + 4, yp(-TARGET - WIN) + 7, 'left', 'middle', c.muted);
            }
            // the last few trials' endpoints, faint
            for (const gh of ghosts(n)) {
                const col = outcomeColor(c, gh.correct, gh.hit);
                ctx.globalAlpha = 0.45; dot(ctx, X(gh.t), yp(gh.e), 2.6, col); ctx.globalAlpha = 1;
            }
            // planned path
            const tm = td + T0, pl = plan(rec.T);
            ctx.strokeStyle = c.muted; ctx.setLineDash([3, 3]); ctx.beginPath();
            const steps = 60;
            for (let i = 0; i <= steps; i++) {
                const s = tm + rec.T * i / steps, v = rec.Dist * pl.P[Math.round(i / steps * pl.N)];
                if (i === 0) ctx.moveTo(X(s), yp(v)); else ctx.lineTo(X(s), yp(v));
            }
            ctx.stroke(); ctx.setLineDash([]);
            // actual hand
            ctx.strokeStyle = c.ink; ctx.lineWidth = 1.6; ctx.beginPath();
            ctx.moveTo(X(0), yp(0)); ctx.lineTo(X(Math.min(t, tm)), yp(0));
            if (t > tm) {
                const np = rec.p.length, upto = Math.min(np, Math.floor((t - tm) / 0.001) + 1);
                for (let i = 0; i < upto; i++) ctx.lineTo(X(Math.min(tm + i * 0.001, total)), yp(rec.p[i]));
            }
            ctx.stroke(); ctx.lineWidth = 1;
            if (t >= total) {
                const col = outcomeColor(c, rec.correct, rec.hit);
                dot(ctx, X(total), yp(rec.end), 4, col);
                const msg = `${tag}, ${rec.err >= 0 ? 'long by' : 'short by'} ${fx(Math.abs(rec.err) * 1000, 1)} mm`;
                if (narrow) text(ctx, msg, 4, 24, 'left', 'middle', col);
                else text(ctx, msg, w - R, 9, 'right', 'middle', col);
            }
            // time axis
            ctx.strokeStyle = c.muted; ctx.beginPath(); ctx.moveTo(L, bot + 0.5); ctx.lineTo(w - R, bot + 0.5); ctx.stroke();
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'top';
            const step = tEnd > 2.4 ? 0.5 : (xb.w < 360 ? 0.4 : 0.2);
            for (let s = 0; s <= tEnd + 1e-9; s += step) {
                const xx = X(s);
                ctx.beginPath(); ctx.moveTo(xx, bot); ctx.lineTo(xx, bot + 4); ctx.stroke();
                const last = s + step > tEnd + 1e-9;
                ctx.textAlign = last ? 'right' : 'center';
                ctx.fillText(s.toFixed(1) + (last ? ' s' : ''), last ? Math.min(xx + 8, w - 1) : xx, bot + 6);
            }
            if (t < total) {
                ctx.strokeStyle = c.accent; ctx.globalAlpha = 0.4;
                ctx.beginPath(); ctx.moveTo(X(t), top); ctx.lineTo(X(t), bot); ctx.stroke(); ctx.globalAlpha = 1;
            }
        }

        // ---- Middle panel: the run, trial by trial
        function drawRuns() {
            const { ctx, w, h } = cv.runs, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            ctx.font = c.font;
            if (!data) return;
            const d = data, p = d.P, L = 50, R = 12;
            const pw = w - L - R;
            // legend on top
            let y = legend(ctx, c, [
                { label: 'hit', mark: (x, y) => dot(ctx, x, y, 3, c.accent) },
                { label: 'correct choice, missed', mark: (x, y) => dot(ctx, x, y, 3, c.second) },
                { label: 'wrong choice', mark: (x, y) => dot(ctx, x, y, 3, null, c.third) },
            ], L, 8, w - R);
            const top = y + 12, bot = h - 24, gap = 14;
            const H = bot - top - 3 * gap;
            const hE = Math.round(H * 0.36), hA = Math.round(H * 0.18), hB = Math.round(H * 0.18), hS = H - hE - hA - hB;
            const boxes = [];
            let yy = top;
            for (const hh of [hE, hA, hB, hS]) { boxes.push({ x: L, y: yy, w: pw, h: hh }); yy += hh + gap; }
            const X = n => L + (n + 0.5) / NTR * pw;
            const frame = (b, label) => {
                ctx.strokeStyle = c.line; ctx.strokeRect(b.x + 0.5, b.y + 0.5, b.w - 1, b.h - 1);
                ctx.save(); ctx.fillStyle = c.muted; vlabel(ctx, label, 10, b.y + b.h / 2); ctx.restore();
            };
            // (1) endpoint errors
            const bE = boxes[0], EM = 0.03;
            const yE = v => bE.y + bE.h / 2 - Math.max(-EM, Math.min(EM, v)) / EM * (bE.h / 2 - 3);
            ctx.fillStyle = c.soft; ctx.fillRect(bE.x, yE(WIN), bE.w, yE(-WIN) - yE(WIN));
            frame(bE, 'error (mm)');
            ctx.strokeStyle = c.line; ctx.beginPath(); ctx.moveTo(bE.x, yE(0)); ctx.lineTo(bE.x + bE.w, yE(0)); ctx.stroke();
            ctx.fillStyle = c.muted;
            for (const v of [-20, -10, 0, 10, 20]) text(ctx, minus(String(v)), L - 4, yE(v / 1000), 'right', 'middle');
            if (pw > 330) { text(ctx, 'long', bE.x + bE.w - 3, bE.y + 8, 'right', 'middle', c.muted); text(ctx, 'short', bE.x + bE.w - 3, bE.y + bE.h - 8, 'right', 'middle', c.muted); }
            const r = d.w;
            for (let n = 0; n < d.done; n++) {
                const col = outcomeColor(c, r.correct[n], r.hit[n]);
                if (r.correct[n]) dot(ctx, X(n), yE(r.err[n]), 2.2, col);
                else dot(ctx, X(n), yE(r.err[n]), 2.4, null, col);
            }
            // (2) amplitude
            const bA = boxes[1];
            let aLo = 0.095, aHi = 0.105;
            const need = p.online === 'none' ? TARGET / d.ol.mu1 : null;
            for (let n = 0; n < d.done; n++) { aLo = Math.min(aLo, r.A[n]); aHi = Math.max(aHi, r.A[n]); }
            if (need) { aLo = Math.min(aLo, need); aHi = Math.max(aHi, need); }
            const padA = (aHi - aLo) * 0.15; aLo -= padA; aHi += padA;
            const yA = v => bA.y + bA.h - (v - aLo) / (aHi - aLo) * bA.h;
            frame(bA, 'A (cm)');
            if (need) {
                ctx.strokeStyle = c.muted; ctx.setLineDash([4, 3]); ctx.beginPath(); ctx.moveTo(bA.x, yA(need)); ctx.lineTo(bA.x + bA.w, yA(need)); ctx.stroke(); ctx.setLineDash([]);
                if (pw > 330) {
                    const lab = 'needed ' + (need * 100).toFixed(1), ly = yA(need) + (yA(need) > bA.y + bA.h / 2 ? -7 : 8);
                    const lw = ctx.measureText(lab).width;
                    ctx.fillStyle = c.surface; ctx.fillRect(bA.x + bA.w - lw - 6, ly - 7, lw + 5, 14);
                    text(ctx, lab, bA.x + bA.w - 3, ly, 'right', 'middle', c.muted);
                }
            }
            ctx.strokeStyle = c.accent; ctx.lineWidth = 1.4; ctx.beginPath();
            for (let n = 0; n < d.done; n++) { if (n === 0) ctx.moveTo(X(n), yA(r.A[n])); else ctx.lineTo(X(n), yA(r.A[n])); }
            ctx.stroke(); ctx.lineWidth = 1;
            ctx.fillStyle = c.muted;
            text(ctx, (aHi * 100).toFixed(1), L - 4, bA.y + 5, 'right', 'middle');
            text(ctx, (aLo * 100).toFixed(1), L - 4, bA.y + bA.h - 5, 'right', 'middle');
            // (3) bound
            const bB = boxes[2];
            let bLo = p.a0 - 0.005, bHi = p.a0 + 0.02;
            for (let n = 0; n < d.done; n++) bHi = Math.max(bHi, r.a[n] + 0.003);
            const yB = v => bB.y + bB.h - (v - bLo) / (bHi - bLo) * bB.h;
            frame(bB, 'bound a');
            ctx.strokeStyle = c.muted; ctx.setLineDash([4, 3]); ctx.beginPath(); ctx.moveTo(bB.x, yB(p.a0)); ctx.lineTo(bB.x + bB.w, yB(p.a0)); ctx.stroke(); ctx.setLineDash([]);
            ctx.strokeStyle = c.third; ctx.lineWidth = 1.3; ctx.beginPath();
            for (let n = 0; n < d.done; n++) { if (n === 0) ctx.moveTo(X(n), yB(r.a[n])); else ctx.lineTo(X(n), yB(r.a[n])); }
            ctx.stroke(); ctx.lineWidth = 1;
            ctx.fillStyle = c.muted;
            text(ctx, bHi.toFixed(2), L - 4, bB.y + 5, 'right', 'middle');
            text(ctx, p.a0.toFixed(2), L - 4, yB(p.a0), 'right', 'middle');
            if (p.bound === 'fixed' && pw > 300) text(ctx, 'held at rest', bB.x + bB.w - 3, bB.y + 8, 'right', 'middle', c.muted);
            // (4) success in blocks
            const bS = boxes[3];
            const yS = v => bS.y + bS.h - v * bS.h;
            frame(bS, 'success');
            ctx.strokeStyle = c.line; ctx.globalAlpha = 0.6;
            for (const v of [0.5]) { ctx.beginPath(); ctx.moveTo(bS.x, yS(v)); ctx.lineTo(bS.x + bS.w, yS(v)); ctx.stroke(); }
            ctx.globalAlpha = 1;
            ctx.fillStyle = c.muted;
            text(ctx, '100%', L - 4, yS(1) + 5, 'right', 'middle'); text(ctx, '50%', L - 4, yS(0.5), 'right', 'middle'); text(ctx, '0', L - 4, yS(0) - 4, 'right', 'middle');
            const blocks = Math.floor(d.done / BLOCK);
            const series = [[d.wo, c.muted, true], [d.w, c.accent, false]];
            let nLow = 0, nHigh = 0;            // where the legend would cover fewest points
            for (const [rr, col, dash] of series) {
                ctx.strokeStyle = col; ctx.fillStyle = col; ctx.setLineDash(dash ? [4, 3] : []); ctx.lineWidth = dash ? 1.2 : 1.6;
                ctx.beginPath();
                const pts = [];
                for (let b = 0; b < blocks; b++) {
                    let s = 0; for (let n = b * BLOCK; n < (b + 1) * BLOCK; n++) s += rr.ok[n];
                    const xx = X(b * BLOCK + BLOCK / 2 - 0.5), v = s / BLOCK;
                    if (v < 0.3) nLow++; else if (v > 0.7) nHigh++;
                    pts.push([xx, yS(v)]);
                    if (b === 0) ctx.moveTo(xx, yS(v)); else ctx.lineTo(xx, yS(v));
                }
                ctx.stroke(); ctx.setLineDash([]); ctx.lineWidth = 1;
                for (const [xx, v] of pts) { if (dash) dot(ctx, xx, v, 2.6, c.surface, col); else dot(ctx, xx, v, 3, col); }
            }
            // legend inside the success strip
            ctx.font = c.font;
            const lx = bS.x + 6, ly = nLow > nHigh ? bS.y + 9 : bS.y + bS.h - 9;
            if (bS.h > 40) {
                const lw = 44 + ctx.measureText('with updates').width + ctx.measureText('without, same noise').width;
                ctx.globalAlpha = 0.85; ctx.fillStyle = c.surface; ctx.fillRect(lx - 3, ly - 7, lw + 6, 14); ctx.globalAlpha = 1;
                ctx.fillStyle = c.accent; ctx.fillRect(lx, ly - 1, 14, 2);
                text(ctx, 'with updates', lx + 18, ly, 'left', 'middle', c.muted);
                const x2 = lx + 26 + ctx.measureText('with updates').width;
                ctx.strokeStyle = c.muted; ctx.setLineDash([4, 3]); ctx.beginPath(); ctx.moveTo(x2, ly); ctx.lineTo(x2 + 14, ly); ctx.stroke(); ctx.setLineDash([]);
                text(ctx, 'without, same noise', x2 + 18, ly, 'left', 'middle', c.muted);
            }
            // replay marker and x axis
            if (!D.reduceMotion && replay.n < d.done) {
                ctx.strokeStyle = c.ink; ctx.globalAlpha = 0.35;
                ctx.beginPath(); ctx.moveTo(X(replay.n) + 0.5, top); ctx.lineTo(X(replay.n) + 0.5, bot); ctx.stroke(); ctx.globalAlpha = 1;
            }
            ctx.strokeStyle = c.muted; ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'top';
            for (let n = 0; n <= NTR; n += (pw < 330 ? 50 : 20)) {
                const xx = L + n / NTR * pw;
                ctx.beginPath(); ctx.moveTo(xx, bot); ctx.lineTo(xx, bot + 4); ctx.stroke();
                ctx.fillText(String(n), xx, bot + 6);
            }
            text(ctx, 'trial', L + pw - 16, bot + 6, 'right', 'top', c.muted);
        }

        // ---- Bottom panel: the time budget
        function drawBudget() {
            const { ctx, w, h } = cv.budget, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            ctx.font = c.font;
            if (!data || !data.budget) return;
            const bd = data.budget, p = data.P;
            const side = w >= 560;
            const L = 46, R = 12, gapX = 40, gapY = 56;
            ctx.font = c.font;
            const legY = legend(ctx, c, [
                { label: 'exact, no online feedback, steady state', mark: (x, y) => { ctx.fillStyle = c.accent; ctx.fillRect(x - 6, y - 1, 13, 2); } },
                { label: 'this run, last 100 trials', mark: (x, y) => dot(ctx, x, y, 3.2, c.surface, c.ink) },
            ], L, 9, w - R);
            const top = legY + 26;
            const pw = side ? (w - L - R - gapX) / 2 : w - L - R;
            const ph = side ? h - top - 34 : (h - top - gapY - 34) / 2;
            const boxes = side
                ? [{ x: L, y: top, w: pw, h: ph }, { x: L + pw + gapX, y: top, w: pw, h: ph }]
                : [{ x: L, y: top, w: pw, h: ph }, { x: L, y: top + ph + gapY, w: pw, h: ph }];
            let ymax = 0;
            for (const s of bd.Ts.concat(bd.As)) ymax = Math.max(ymax, s.rr);
            const meas = data.complete ? describe().last : null;
            if (meas) ymax = Math.max(ymax, meas.rr + 0.06);
            ymax = Math.max(0.1, Math.ceil(ymax * 10 + 0.5) / 10);
            const yt = []; const ys = ymax > 0.6 ? 0.2 : 0.1; for (let v = 0; v <= ymax + 1e-9; v += ys) yt.push(Math.round(v * 10) / 10);
            const panels = [
                { arr: bd.As, xmin: 0.04, xmax: 0.24, xticks: [0.04, 0.08, 0.12, 0.16, 0.20, 0.24], xfmt: v => v.toFixed(2), xlabel: 'resting bound a', now: p.a0, best: bd.bestA, bfmt: v => v.toFixed(3) },
                { arr: bd.Ts, xmin: 0.2, xmax: 0.8, xticks: [0.2, 0.4, 0.6, 0.8], xfmt: v => v.toFixed(1), xlabel: 'movement T (s)', now: p.T, best: bd.bestT, bfmt: v => v.toFixed(2) + ' s' },
            ];
            panels.forEach((pn, i) => {
                const b = boxes[i];
                const ax = D.axes(ctx, b, { xmin: pn.xmin, xmax: pn.xmax, ymin: 0, ymax, xticks: pn.xticks, yticks: yt, xfmt: pn.xfmt, yfmt: v => v.toFixed(1), grid: true });
                ctx.fillStyle = c.muted; ctx.font = c.font;
                text(ctx, pn.xlabel, b.x + b.w, b.y + b.h + 20, 'right', 'top');
                text(ctx, 'successes per s', b.x + 4, b.y - 4, 'left', 'bottom');
                ctx.strokeStyle = c.accent; ctx.lineWidth = 1.8; ctx.beginPath();
                pn.arr.forEach((s, j) => { const xx = ax.x(s.x), yy = ax.y(s.rr); if (j === 0) ctx.moveTo(xx, yy); else ctx.lineTo(xx, yy); });
                ctx.stroke(); ctx.lineWidth = 1;
                // best
                const bx = ax.x(pn.best.x), by = ax.y(pn.best.rr);
                ctx.strokeStyle = c.accent; ctx.setLineDash([2, 3]); ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(bx, b.y + b.h); ctx.stroke(); ctx.setLineDash([]);
                const lab = 'best ' + pn.bfmt(pn.best.x);
                const tw = ctx.measureText(lab).width;
                const lx = Math.max(b.x + tw / 2 + 2, Math.min(b.x + b.w - tw / 2 - 2, bx));
                ctx.fillStyle = c.surface; ctx.fillRect(lx - tw / 2 - 2, b.y + b.h - 20, tw + 4, 15);
                text(ctx, lab, lx, b.y + b.h - 6, 'center', 'bottom', c.accent);
                // current setting on the exact curve
                dot(ctx, ax.x(pn.now), ax.y(bd.now.rr), 3.5, c.accent);
                // measured, with a 95% interval
                if (meas) {
                    const se = Math.sqrt(Math.max(meas.pOk * (1 - meas.pOk), 1e-6) / LAST) / (T0 + meas.mdt + p.T + T_ITI);
                    const mx = ax.x(pn.now) + 7;
                    ctx.strokeStyle = c.ink; ctx.beginPath(); ctx.moveTo(mx, ax.y(Math.max(0, meas.rr - 1.96 * se))); ctx.lineTo(mx, ax.y(Math.min(ymax, meas.rr + 1.96 * se))); ctx.stroke();
                    dot(ctx, mx, ax.y(meas.rr), 3.2, c.surface, c.ink);
                }
            });
        }

        // ---- Redraw on size or color changes
        D.onChange(() => {
            pauseBtn.hidden = D.reduceMotion;
            drawRuns(); drawBudget();
            if (!replay.raf) drawTrial();
            kick();
        });
        pauseBtn.hidden = D.reduceMotion;

        // ---- Start
        schedule(false);

        // For checking from the console or a test.
        window.A12Demo = {
            stats, get data() { return data; }, P,
            openLoop, ddm, decide, reachStepped, plan, describe: () => describe(),
            get replay() { return { n: replay.n, raf: !!replay.raf }; },
        };
    }
})();
