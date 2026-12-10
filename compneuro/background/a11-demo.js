/*
 * A11 "Try it": decoding simulated center-out reaches with a Kalman filter and
 * with linear regression.
 *
 * The simulation is the page's "Building it" recipe:
 *   bins of dt = 50 ms; 200 reaches of 10 cm to 8 targets, half for training
 *   minimum-jerk paths, p0 + (p_end - p0)(10 s^3 - 15 s^4 + 6 s^5), s = t / T_reach,
 *     T_reach drawn from 0.45 to 0.55 s, 0.3 s of stillness before (onset
 *     jittered by up to 50 ms) and after: 22 scored bins a reach
 *   100 neurons: b_i from 5 to 20 spikes/s, m_i from 0.2 to 0.6 (spikes/s) per
 *     (cm/s), preferred direction theta_i uniform; the demo uses the first N
 *   lambda_i = max[0, b_i + m_i (v_x cos theta_i + v_y sin theta_i)], with the
 *     velocity averaged over the bin and taken 100 ms later (the neural lead);
 *     count ~ Poisson(lambda_i dt)
 *   hand state x_k = [p_x, p_y, v_x, v_y]: position at the end of bin k, velocity
 *     averaged over bin k
 *
 * Kalman filter, as on the page: means subtracted over the training bins;
 * A = X1 X0' (X0 X0')^-1 and W from the residuals, built trial by trial;
 * H = Y X' (X X')^-1; Q the residual covariance, kept diagonal (the page's
 * safer choice). The state for bin k is paired with the counts lagBins earlier.
 * The filter starts from the training mean state with P0 = 0.01 I. Its gain
 *   K = Pp H' (H Pp H' + Q)^-1,  P = (I - K H) Pp
 * is computed in the equivalent form P = Pp (I + G Pp)^-1, K = P H' Q^-1 with
 * G = H' Q^-1 H, so only a 4 by 4 matrix is inverted whatever N is (checked
 * against the direct form to 1e-14). Every reach has the same length and the
 * same start, so the gain sequence is computed once per fit.
 * "A = I, large W" is the page's weakened movement model: A = I and W = 10
 * times the covariance of the bin-to-bin change of the state.
 *
 * Regression (the "Wiener filter"): velocity from the counts of the current
 * bin and the 4 before it (0 to 200 ms) plus a 1, B = V Y~' (Y~ Y~' + alpha I)^-1,
 * with alpha fixed at 100; position is the integrated velocity from the
 * reach's start. The page suggests 10 to 20 lags and alpha chosen on
 * validation trials; 5 lags and a fixed alpha keep a refit fast.
 *
 * Speed. Per data set, once: Y~ Y~' and V Y~' (kept after every 10 training
 * reaches, for the training slider), and every sum the Kalman fit needs (kept
 * after every 5 reaches, per lag and per neuron), so a Kalman fit for any N,
 * lag or training set is O(N). The regression features are ordered offset
 * first and then neuron by neuron, so the first N neurons are a leading block
 * whose Cholesky factor is the leading block of the full one; the factor is
 * built row by row only as far as needed. Both fits were checked against a
 * direct dense implementation of the page's formulas (agreement to 1e-12).
 * A slider refit takes about 4 to 13 ms on a laptop (up to 20 ms for a new
 * training set size, which needs a new factorization). A new data set (New
 * trials) is computed in slices across animation frames, and so is the R^2
 * against N curve (the first N of 5 random orders of the neurons), only while
 * the figure is on screen and the tab is visible; with reduced motion the
 * curve is drawn only when finished. Nothing here animates.
 *
 * Scores are on the 100 test reaches: velocity R^2 for x and y, averaged;
 * the mean distance between decoded and true hand; the distance at the end.
 * Plain canvas, no libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a11', init);

    function init(root, D) {
        // ---- Constants: the page's starting values
        const DT = 0.05, NMAX = 100, TRIALS = 200, NTRAIN = 100, LEAD = 0.1, DIST = 10;
        const PRE = 0.3, REACH = 0.5, POST = 0.3;
        const NB = Math.round((PRE + REACH + POST) / DT);     // 22 scored bins a reach
        const HIST = 4, NBH = NB + HIST;                       // plus 4 bins of counts before, for lags
        const LREG = 5, DREG = NMAX * LREG + 1, ALPHA = 100;  // regression lags (0 to 200 ms), features, ridge
        const P0 = 0.01, WEAK = 10;
        const CURVE_N = [5, 10, 20, 30, 50, 70, 100], CURVE_ORDERS = 5, CURVE_SUBSETS = n => n >= NMAX ? 1 : CURVE_ORDERS;
        const BUDGET = 10;                                     // ms of background work per frame
        const PADT = 16;                                       // space above the second and third plots
        const ARROWS = ['→', '↗', '↑', '↖', '←', '↙', '↓', '↘'];

        const $ = s => root.querySelector(s);
        const readout = $('#demo-a11-readout');
        const cv = {
            paths: D.canvas($('#demo-a11-paths'), pathsHeight),
            vel: D.canvas($('#demo-a11-vel'), w => PADT + (w < 480 ? 300 : 290)),
            curve: D.canvas($('#demo-a11-curve'), w => PADT + (w < 480 ? 300 : 280)),
        };
        const P = { n: 50, train: 100, lag: 50, model: 'fitted', seed: 1 };
        const stats = { fitMs: 0, drawMs: 0, frameMs: 0, dataMs: 0, curveMs: 0, frames: 0 };

        // ---- Number formats (a real minus sign)
        const minus = s => s.replace(/-/g, '−');
        const fx = (v, d) => minus((Math.abs(v) < 0.5 * Math.pow(10, -d) ? 0 : v).toFixed(d));

        // ---- Controls
        const sl = {
            n: D.slider(root, 'demo-a11-n', v => `${v}`, v => { P.n = v; schedule('fit'); }),
            train: D.slider(root, 'demo-a11-train', v => `${v} reaches`, v => { P.train = v; schedule('fit', true); }),
            lag: D.slider(root, 'demo-a11-lag', v => `${v} ms`, v => { P.lag = v; schedule('fit', true); }),
        };
        const modelSeg = D.seg($('#demo-a11-model'), v => { P.model = v; schedule('fit'); });
        $('#demo-a11-new').addEventListener('click', () => { P.seed++; newData(true); });
        P.n = sl.n.value; P.train = sl.train.value; P.lag = sl.lag.value; P.model = modelSeg.value || 'fitted';

        // =====================================================================
        // Simulation
        // =====================================================================
        const minjerk = s => { s = s < 0 ? 0 : s > 1 ? 1 : s; return s * s * s * (10 - 15 * s + 6 * s * s); };

        function* simulateGen(seed, out) {
            const rand = D.rng(seed * 2654435761 + 11);
            const b = new Float64Array(NMAX), m = new Float64Array(NMAX), th = new Float64Array(NMAX);
            for (let i = 0; i < NMAX; i++) { b[i] = 5 + 15 * rand(); m[i] = 0.2 + 0.4 * rand(); th[i] = 2 * Math.PI * rand(); }
            const cth = th.map(Math.cos), sth = th.map(Math.sin);
            const target = new Uint8Array(TRIALS), dur = new Float64Array(TRIALS);
            const X = new Float64Array(TRIALS * NB * 4), Y = new Uint8Array(TRIALS * NBH * NMAX);
            const perm = [0, 1, 2, 3, 4, 5, 6, 7];
            for (let tr = 0; tr < TRIALS; tr++) {
                // each block of 8 reaches visits every target once, in a random order
                if (tr % 8 === 0) for (let i = 7; i > 0; i--) { const j = Math.floor(rand() * (i + 1)); const t = perm[i]; perm[i] = perm[j]; perm[j] = t; }
                const dir = perm[tr % 8], ang = dir * Math.PI / 4, ux = Math.cos(ang), uy = Math.sin(ang);
                const T = REACH * (0.9 + 0.2 * rand()), on = PRE + 0.1 * (rand() - 0.5);
                target[tr] = dir; dur[tr] = T;
                const pos = t => DIST * minjerk((t - on) / T);
                for (let k = 0; k < NB; k++) {
                    const s0 = pos(k * DT), s1 = pos((k + 1) * DT), o = (tr * NB + k) * 4, v = (s1 - s0) / DT;
                    X[o] = s1 * ux; X[o + 1] = s1 * uy; X[o + 2] = v * ux; X[o + 3] = v * uy;
                }
                for (let j = 0; j < NBH; j++) {
                    const t0 = (j - HIST) * DT + LEAD, v = (pos(t0 + DT) - pos(t0)) / DT;
                    const vx = v * ux, vy = v * uy, o = (tr * NBH + j) * NMAX;
                    for (let i = 0; i < NMAX; i++) {
                        const lam = b[i] + m[i] * (vx * cth[i] + vy * sth[i]);
                        Y[o + i] = lam > 0 ? D.poisson(rand, lam * DT) : 0;
                    }
                }
                if (tr % 10 === 9) yield;
            }
            Object.assign(out, { seed, b, m, th, target, dur, X, Y });
        }

        // Y~ Y~' and V Y~' over the training reaches, upper triangle packed by rows,
        // kept after every 10 reaches. Counts are small integers, so Float32 is exact.
        const rowStart = new Int32Array(DREG);
        for (let i = 0, s = 0; i < DREG; i++) { rowStart[i] = s - i; s += DREG - i; }
        const TRI = DREG * (DREG + 1) / 2;
        function* gramGen(sim, out) {
            const G = new Float64Array(TRI), VY = new Float64Array(2 * DREG);
            const idx = new Int32Array(DREG), val = new Float64Array(DREG), snaps = [];
            for (let tr = 0; tr < NTRAIN; tr++) {
                for (let k = 0; k < NB; k++) {
                    let n = 0;
                    for (let lag = 0; lag < LREG; lag++) {
                        const o = (tr * NBH + HIST + k - lag) * NMAX;
                        for (let i = 0; i < NMAX; i++) { const y = sim.Y[o + i]; if (y) { idx[n] = lag * NMAX + i; val[n] = y; n++; } }
                    }
                    idx[n] = DREG - 1; val[n] = 1; n++;
                    for (let a = 0; a < n; a++) {
                        const va = val[a], rs = rowStart[idx[a]];
                        for (let c = a; c < n; c++) G[rs + idx[c]] += va * val[c];
                    }
                    const xo = (tr * NB + k) * 4, vx = sim.X[xo + 2], vy = sim.X[xo + 3];
                    for (let a = 0; a < n; a++) { VY[idx[a]] += vx * val[a]; VY[DREG + idx[a]] += vy * val[a]; }
                }
                if ((tr + 1) % 10 === 0) snaps.push({ G: Float32Array.from(G), VY: VY.slice() });
                yield;
            }
            out.snaps = snaps;
        }

        // =====================================================================
        // Sufficient statistics for the Kalman fit
        // =====================================================================
        // Every sum the least-squares fit needs, over the training reaches in
        // chunks of CH, kept as running totals after each chunk. A fit on the
        // chunks [c0, c1) takes the difference of two totals, so any number of
        // neurons, lag or training set costs O(N), not a pass over the data.
        //   state: bins M, pairs, sum x, sum x x', and over pairs within a reach
        //          sum x_(k-1), sum x_k, sum x_(k-1) x_(k-1)', x_k x_(k-1)', x_k x_k'
        //   per lag and neuron: sum y, sum y^2, sum y x' (y the count lag bins earlier)
        const CH = 5, NCH = NTRAIN / CH;
        const ST_LEN = { M: 1, pairs: 1, sx: 4, sxx: 16, s0: 4, s1: 4, S00: 16, S10: 16, S11: 16 };
        function* statsGen(sim, out) {
            const X = sim.X, Y = sim.Y;
            const run = {}, st = {};
            for (const k in ST_LEN) { run[k] = new Float64Array(ST_LEN[k]); st[k] = new Float64Array((NCH + 1) * ST_LEN[k]); }
            const nrun = [], neur = [];
            for (let lag = 0; lag < LREG; lag++) {
                nrun.push({ sy: new Float64Array(NMAX), syy: new Float64Array(NMAX), syx: new Float64Array(NMAX * 4) });
                neur.push({ sy: new Float64Array((NCH + 1) * NMAX), syy: new Float64Array((NCH + 1) * NMAX), syx: new Float64Array((NCH + 1) * NMAX * 4) });
            }
            for (let tr = 0; tr < NTRAIN; tr++) {
                for (let k = 0; k < NB; k++) {
                    const o = (tr * NB + k) * 4;
                    run.M[0]++;
                    for (let i = 0; i < 4; i++) {
                        run.sx[i] += X[o + i];
                        for (let j = 0; j < 4; j++) run.sxx[i * 4 + j] += X[o + i] * X[o + j];
                    }
                    if (k > 0) {           // pairs within one reach only
                        run.pairs[0]++;
                        for (let i = 0; i < 4; i++) {
                            run.s0[i] += X[o - 4 + i]; run.s1[i] += X[o + i];
                            for (let j = 0; j < 4; j++) {
                                run.S00[i * 4 + j] += X[o - 4 + i] * X[o - 4 + j];
                                run.S10[i * 4 + j] += X[o + i] * X[o - 4 + j];
                                run.S11[i * 4 + j] += X[o + i] * X[o + j];
                            }
                        }
                    }
                    const x0 = X[o], x1 = X[o + 1], x2 = X[o + 2], x3 = X[o + 3];
                    for (let lag = 0; lag < LREG; lag++) {
                        const r = nrun[lag], yo = (tr * NBH + HIST + k - lag) * NMAX;
                        for (let i = 0; i < NMAX; i++) {
                            const y = Y[yo + i];
                            if (!y) continue;
                            r.sy[i] += y; r.syy[i] += y * y;
                            const h = i * 4;
                            r.syx[h] += y * x0; r.syx[h + 1] += y * x1; r.syx[h + 2] += y * x2; r.syx[h + 3] += y * x3;
                        }
                    }
                }
                if ((tr + 1) % CH === 0) {
                    const c = (tr + 1) / CH;
                    for (const k in ST_LEN) st[k].set(run[k], c * ST_LEN[k]);
                    for (let lag = 0; lag < LREG; lag++) {
                        neur[lag].sy.set(nrun[lag].sy, c * NMAX); neur[lag].syy.set(nrun[lag].syy, c * NMAX); neur[lag].syx.set(nrun[lag].syx, c * NMAX * 4);
                    }
                    yield;
                }
            }
            out.state = st; out.neur = neur;
        }

        // =====================================================================
        // Decoders
        // =====================================================================
        // 4 by 4 matrix helpers (row-major arrays of 16)
        const I4 = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
        function inv4(m) {
            const a = Array.from(m), r = I4.slice();
            for (let c = 0; c < 4; c++) {
                let p = c;
                for (let i = c + 1; i < 4; i++) if (Math.abs(a[i * 4 + c]) > Math.abs(a[p * 4 + c])) p = i;
                if (p !== c) for (let k = 0; k < 4; k++) { let t = a[c * 4 + k]; a[c * 4 + k] = a[p * 4 + k]; a[p * 4 + k] = t; t = r[c * 4 + k]; r[c * 4 + k] = r[p * 4 + k]; r[p * 4 + k] = t; }
                const piv = a[c * 4 + c] || 1e-12;
                for (let k = 0; k < 4; k++) { a[c * 4 + k] /= piv; r[c * 4 + k] /= piv; }
                for (let i = 0; i < 4; i++) if (i !== c) { const f = a[i * 4 + c]; if (f) for (let k = 0; k < 4; k++) { a[i * 4 + k] -= f * a[c * 4 + k]; r[i * 4 + k] -= f * r[c * 4 + k]; } }
            }
            return r;
        }
        function mul4(a, b) {
            const o = new Array(16);
            for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) o[i * 4 + j] = a[i * 4] * b[j] + a[i * 4 + 1] * b[4 + j] + a[i * 4 + 2] * b[8 + j] + a[i * 4 + 3] * b[12 + j];
            return o;
        }
        const tr4 = a => [0, 4, 8, 12, 1, 5, 9, 13, 2, 6, 10, 14, 3, 7, 11, 15].map(i => a[i]);

        // The Kalman filter fit on training chunks [c0, c1), the state of bin k
        // paired with the counts lagBins earlier.
        function fitKalman(neurons, c0, c1, lagBins, weak) {
            const N = neurons.length, st = data.stats.state, ne = data.stats.neur[lagBins];
            const g = (arr, len, i) => arr[c1 * len + i] - arr[c0 * len + i];
            const M = g(st.M, 1, 0), pairs = g(st.pairs, 1, 0);
            const mx = [0, 1, 2, 3].map(i => g(st.sx, 4, i) / M);
            const s0 = [0, 1, 2, 3].map(i => g(st.s0, 4, i)), s1 = [0, 1, 2, 3].map(i => g(st.s1, 4, i));
            // sums of products of the mean-subtracted state
            const Sxx = [], S00 = [], S10 = [], S11 = [];
            for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) {
                const q = i * 4 + j, mm = mx[i] * mx[j];
                Sxx[q] = g(st.sxx, 16, q) - M * mm;
                S00[q] = g(st.S00, 16, q) - mx[i] * s0[j] - s0[i] * mx[j] + pairs * mm;
                S10[q] = g(st.S10, 16, q) - mx[i] * s0[j] - s1[i] * mx[j] + pairs * mm;
                S11[q] = g(st.S11, 16, q) - mx[i] * s1[j] - s1[i] * mx[j] + pairs * mm;
            }
            let A, W;
            if (weak) {
                // A = I, W = WEAK times the covariance of the bin-to-bin change
                A = I4.slice();
                W = S11.map((v, q) => WEAK * (v - S10[q] - S10[(q % 4) * 4 + ((q / 4) | 0)] + S00[q]) / pairs);
            } else {
                // A = X1 X0' (X0 X0')^-1; W = (X1 - A X0)(X1 - A X0)' / pairs = (S11 - A S10') / pairs
                A = mul4(S10, inv4(S00));
                const AS = mul4(A, tr4(S10));
                W = S11.map((v, q) => (v - AS[q]) / pairs);
            }
            // H = Y X' (X X')^-1 and a diagonal Q, from the mean-subtracted counts
            const Sxi = inv4(Sxx), H = new Float64Array(N * 4), Qi = new Float64Array(N), my = new Float64Array(N);
            const syx = [0, 0, 0, 0];
            for (let a = 0; a < N; a++) {
                const i = neurons[a], m = g(ne.sy, NMAX, i) / M;
                my[a] = m;
                for (let j = 0; j < 4; j++) syx[j] = g(ne.syx, NMAX * 4, i * 4 + j) - M * m * mx[j];
                let q = g(ne.syy, NMAX, i) - M * m * m;
                for (let j = 0; j < 4; j++) {
                    const h = syx[0] * Sxi[j] + syx[1] * Sxi[4 + j] + syx[2] * Sxi[8 + j] + syx[3] * Sxi[12 + j];
                    H[a * 4 + j] = h;
                    q -= h * syx[j];
                }
                Qi[a] = 1 / Math.max(q / M, 1e-3);           // diagonal Q, inverted
            }
            const G = new Array(16).fill(0);
            for (let a = 0; a < N; a++) for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) G[i * 4 + j] += H[a * 4 + i] * Qi[a] * H[a * 4 + j];
            // The covariance and gain do not depend on the counts, so one sequence serves every reach.
            const At = tr4(A), Ps = [];
            let Pk = [P0, 0, 0, 0, 0, P0, 0, 0, 0, 0, P0, 0, 0, 0, 0, P0];
            for (let k = 0; k < NB; k++) {
                const Pp = mul4(mul4(A, Pk), At).map((v, i) => v + W[i]);
                Pk = mul4(Pp, inv4(mul4(G, Pp).map((v, i) => v + I4[i])));
                Pk = Pk.map((v, i) => 0.5 * (v + Pk[(i % 4) * 4 + ((i / 4) | 0)]));
                Ps.push(Pk);
            }
            return { neurons, lagBins, mx, my, A, W, H, Qi, G, Ps };
        }
        function decodeKalman(kf, tr, out) {
            const { neurons, lagBins, mx, my, A, H, Qi, G, Ps } = kf, N = neurons.length, Y = data.sim.Y;
            let x0 = 0, x1 = 0, x2 = 0, x3 = 0;       // the training mean state, centered
            for (let k = 0; k < NB; k++) {
                // predict
                const p0 = A[0] * x0 + A[1] * x1 + A[2] * x2 + A[3] * x3;
                const p1 = A[4] * x0 + A[5] * x1 + A[6] * x2 + A[7] * x3;
                const p2 = A[8] * x0 + A[9] * x1 + A[10] * x2 + A[11] * x3;
                const p3 = A[12] * x0 + A[13] * x1 + A[14] * x2 + A[15] * x3;
                // correct: K (y - H xp) = P (H' Q^-1 y - G xp)
                let z0 = 0, z1 = 0, z2 = 0, z3 = 0;
                const yo = (tr * NBH + HIST + k - lagBins) * NMAX;
                for (let a = 0; a < N; a++) {
                    const y = (Y[yo + neurons[a]] - my[a]) * Qi[a], h = a * 4;
                    z0 += H[h] * y; z1 += H[h + 1] * y; z2 += H[h + 2] * y; z3 += H[h + 3] * y;
                }
                const r0 = z0 - (G[0] * p0 + G[1] * p1 + G[2] * p2 + G[3] * p3);
                const r1 = z1 - (G[4] * p0 + G[5] * p1 + G[6] * p2 + G[7] * p3);
                const r2 = z2 - (G[8] * p0 + G[9] * p1 + G[10] * p2 + G[11] * p3);
                const r3 = z3 - (G[12] * p0 + G[13] * p1 + G[14] * p2 + G[15] * p3);
                const Pk = Ps[k];
                x0 = p0 + Pk[0] * r0 + Pk[1] * r1 + Pk[2] * r2 + Pk[3] * r3;
                x1 = p1 + Pk[4] * r0 + Pk[5] * r1 + Pk[6] * r2 + Pk[7] * r3;
                x2 = p2 + Pk[8] * r0 + Pk[9] * r1 + Pk[10] * r2 + Pk[11] * r3;
                x3 = p3 + Pk[12] * r0 + Pk[13] * r1 + Pk[14] * r2 + Pk[15] * r3;
                const o = k * 4;
                out[o] = x0 + mx[0]; out[o + 1] = x1 + mx[1]; out[o + 2] = x2 + mx[2]; out[o + 3] = x3 + mx[3];
            }
            return out;
        }

        // Regression. The features are ordered offset first, then neuron by
        // neuron (its 5 lags together) in the order `perm`. The first N neurons
        // are then the leading block of Y~ Y~' + alpha I, and the Cholesky factor
        // of a leading block is the leading block of the full factor, so one
        // factorization per training set and neuron order serves every N.
        function makeChol(perm, nTrain, gram = data.gram) {
            const snap = gram.snaps[nTrain / 10 - 1], d = DREG;
            const feats = new Int32Array(d);
            feats[0] = DREG - 1;
            let q = 1;
            for (const i of perm) for (let lag = 0; lag < LREG; lag++) feats[q++] = lag * NMAX + i;
            const L = new Float64Array(d * d), rhs = new Float64Array(2 * d);
            for (let a = 0; a < d; a++) {                     // lower triangle only
                const fa = feats[a], ra = a * d;
                for (let c = 0; c <= a; c++) { const fc = feats[c]; L[ra + c] = fa <= fc ? snap.G[rowStart[fa] + fc] : snap.G[rowStart[fc] + fa]; }
                L[ra + a] += ALPHA;
                rhs[a] = snap.VY[fa]; rhs[d + a] = snap.VY[DREG + fa];
            }
            return { feats, L, rhs, rows: 0 };
        }
        // Factor row by row (row i needs only rows 0 to i - 1), so the factor
        // is only ever built as far as the largest N asked for, and grows later.
        function* extendGen(ch, dN) {
            const d = DREG, L = ch.L;
            while (ch.rows < dN) {
                const i = ch.rows, ri = i * d;
                for (let j = 0; j < i; j++) {
                    const rj = j * d;
                    let t = L[ri + j];
                    for (let k = 0; k < j; k++) t -= L[ri + k] * L[rj + k];
                    L[ri + j] = t / L[rj + j];
                }
                let s = L[ri + i];
                for (let k = 0; k < i; k++) s -= L[ri + k] * L[ri + k];
                L[ri + i] = Math.sqrt(Math.max(s, 1e-12));
                ch.rows = i + 1;
                if ((i & 15) === 15) yield;
            }
        }
        const drain = g => { while (!g.next().done); };
        // B for the first N neurons of a factorization: two triangular solves.
        function solveReg(ch, N) {
            const d = DREG, dN = 1 + LREG * N, L = ch.L, B = new Float64Array(2 * dN);
            drain(extendGen(ch, dN));
            for (let r = 0; r < 2; r++) {
                const o = r * dN;
                for (let i = 0; i < dN; i++) { let t = ch.rhs[r * d + i]; const ri = i * d; for (let k = 0; k < i; k++) t -= L[ri + k] * B[o + k]; B[o + i] = t / L[ri + i]; }
                for (let i = dN - 1; i >= 0; i--) { let t = B[o + i]; for (let k = i + 1; k < dN; k++) t -= L[k * d + i] * B[o + k]; B[o + i] = t / L[i * d + i]; }
            }
            // where each feature's count sits relative to the current bin's row
            const off = new Int32Array(dN - 1);
            for (let a = 1; a < dN; a++) { const f = ch.feats[a], lag = Math.floor(f / NMAX); off[a - 1] = -lag * NMAX + (f - lag * NMAX); }
            return { off, B, dN };
        }
        function decodeReg(fit, tr, out) {
            const { off, B, dN } = fit, Y = data.sim.Y, n = dN - 1;
            let px = 0, py = 0;
            for (let k = 0; k < NB; k++) {
                let vx = B[0], vy = B[dN];
                const base = (tr * NBH + HIST + k) * NMAX;
                for (let a = 0; a < n; a++) { const y = Y[base + off[a]]; vx += B[a + 1] * y; vy += B[dN + a + 1] * y; }
                px += vx * DT; py += vy * DT;
                const o = k * 4; out[o] = px; out[o + 1] = py; out[o + 2] = vx; out[o + 3] = vy;
            }
            return out;
        }

        // R^2 of x and y velocity (and their mean), mean and final position error.
        const scratch = new Float64Array(NB * 4);
        function score(trials, decode) {
            const X = data.sim.X;
            let s0 = 0, s1 = 0, q0 = 0, q1 = 0, e0 = 0, e1 = 0, perr = 0, endErr = 0, M = 0;
            for (const tr of trials) {
                decode(tr, scratch);
                for (let k = 0; k < NB; k++) {
                    const o = (tr * NB + k) * 4, d = k * 4, vx = X[o + 2], vy = X[o + 3];
                    s0 += vx; q0 += vx * vx; e0 += (vx - scratch[d + 2]) ** 2;
                    s1 += vy; q1 += vy * vy; e1 += (vy - scratch[d + 3]) ** 2;
                    perr += Math.hypot(scratch[d] - X[o], scratch[d + 1] - X[o + 1]);
                    M++;
                }
                const o = (tr * NB + NB - 1) * 4, d = (NB - 1) * 4;
                endErr += Math.hypot(scratch[d] - X[o], scratch[d + 1] - X[o + 1]);
            }
            const rx = 1 - e0 / (q0 - s0 * s0 / M), ry = 1 - e1 / (q1 - s1 * s1 / M);
            return { rx, ry, r2: (rx + ry) / 2, perr: perr / M, endErr: endErr / trials.length };
        }

        const range = (a, b) => Array.from({ length: b - a }, (_, i) => a + i);
        const TEST = range(NTRAIN, TRIALS), IDENT = range(0, NMAX);

        // =====================================================================
        // State and work
        // =====================================================================
        let data = null;          // { sim, gram, stats, chol } of the current data set
        let res = null;           // fits and scores for the current settings
        let curve = null;         // the R^2 against N curve
        let dataJob = null, curveJob = null, workRaf = 0, visible = true;
        let announce = false;

        function newData(user) {
            const out = { sim: {}, gram: {}, stats: {}, chol: new Map() };
            const t0 = performance.now(), nTrain = P.train;
            dataJob = (function* () {
                yield* simulateGen(P.seed, out.sim);
                yield* gramGen(out.sim, out.gram);
                yield* statsGen(out.sim, out.stats);
                const ch = makeChol(IDENT, nTrain, out.gram);
                out.chol.set(nTrain, ch);
                yield* extendGen(ch, DREG);
                data = out;              // only now, so a redraw never mixes two data sets
                stats.dataMs = performance.now() - t0;
                curve = null; curveJob = null;
                schedule('fit', true, !!user);
            })();
            if (user) D.say(root, 'Simulating new reaches.');
            kickWork();
        }
        // The factorization for the figure's own neurons (the first N), cached
        // for the last few training set sizes.
        function cholFor(nTrain) {
            let ch = data.chol.get(nTrain);
            if (!ch) {
                ch = makeChol(IDENT, nTrain);
                data.chol.set(nTrain, ch);
                if (data.chol.size > 3) data.chol.delete(data.chol.keys().next().value);
            }
            return ch;
        }

        // The fits a student would make for the current settings.
        function fitCurrent() {
            const t0 = performance.now();
            const neurons = range(0, P.n), train = range(0, P.train), nCh = P.train / CH, lagBins = Math.round(P.lag / (DT * 1000));
            const weak = P.model === 'weak';
            const kf = fitKalman(neurons, 0, nCh, lagBins, weak);
            const reg = solveReg(cholFor(P.train), P.n);
            const sk = score(TEST, (tr, o) => decodeKalman(kf, tr, o));
            const sr = score(TEST, (tr, o) => decodeReg(reg, tr, o));
            const skTrain = score(train, (tr, o) => decodeKalman(kf, tr, o));
            const srTrain = score(train, (tr, o) => decodeReg(reg, tr, o));
            // the lag a student would pick: fit on the first 80% of the training
            // reaches, score the rest, for each lag from 0 to 200 ms
            const vCh = Math.max(1, Math.round(nCh / 5)), valPart = range((nCh - vCh) * CH, P.train);
            const valR2 = [0, 1, 2, 3, 4].map(l => { const f = fitKalman(neurons, 0, nCh - vCh, l, weak); return score(valPart, (tr, o) => decodeKalman(f, tr, o)).r2; });
            let best = 0;
            valR2.forEach((v, i) => { if (v > valR2[best]) best = i; });
            // the 8 reaches drawn: the first test reach to each target
            const shown = [];
            for (let dir = 0; dir < 8; dir++) {
                const tr = TEST.find(t => data.sim.target[t] === dir);
                shown.push({ tr, dir, kal: decodeKalman(kf, tr, new Float64Array(NB * 4)), reg: decodeReg(reg, tr, new Float64Array(NB * 4)) });
            }
            // the filter's own expected end error: the mean distance of a 2D
            // Gaussian with the final position variance, sigma sqrt(pi / 2)
            const Pend = kf.Ps[NB - 1];
            const endPred = Math.sqrt((Pend[0] + Pend[5]) / 2) * Math.sqrt(Math.PI / 2);
            res = { p: { ...P }, kf, sk, sr, skTrain, srTrain, valR2, bestLag: best * DT * 1000, shown, endPred };
            stats.fitMs = performance.now() - t0;
        }

        // The R^2 against N curve: 5 random orders of the 100 neurons (the
        // first is the figure's own), each decoder refit on the first N of each
        // order and scored on the test reaches.
        function startCurve() {
            const key = `${data.sim.seed}|${P.train}|${P.lag}`;
            if (curve && curve.key === key) return;
            curve = { key, pts: [], done: false, total: CURVE_N.reduce((s, n) => s + CURVE_SUBSETS(n), 0) };
            const c = curve, nTrain = P.train, nCh = nTrain / CH, lagBins = Math.round(P.lag / (DT * 1000));
            const rand = D.rng(data.sim.seed * 7919 + nTrain * 31 + lagBins);
            const t0 = performance.now();
            curveJob = (function* () {
                for (let s = 0; s < CURVE_ORDERS; s++) {
                    let perm = IDENT, ch;
                    if (s === 0) ch = cholFor(nTrain);
                    else {
                        perm = IDENT.slice();
                        for (let i = NMAX - 1; i > 0; i--) { const j = Math.floor(rand() * (i + 1)); const t = perm[i]; perm[i] = perm[j]; perm[j] = t; }
                        ch = makeChol(perm, nTrain);
                        yield;
                    }
                    const nTop = CURVE_N.filter(n => s < CURVE_SUBSETS(n)).pop();
                    yield* extendGen(ch, 1 + LREG * nTop);
                    for (const n of CURVE_N) {
                        if (s >= CURVE_SUBSETS(n)) continue;
                        const neurons = perm.slice(0, n);
                        const kf = fitKalman(neurons, 0, nCh, lagBins, false), kw = fitKalman(neurons, 0, nCh, lagBins, true);
                        const reg = solveReg(ch, n);
                        c.pts.push({
                            n, kal: score(TEST, (tr, o) => decodeKalman(kf, tr, o)).r2, weak: score(TEST, (tr, o) => decodeKalman(kw, tr, o)).r2,
                            reg: score(TEST, (tr, o) => decodeReg(reg, tr, o)).r2,
                        });
                        if (!D.reduceMotion) needDraw.curve = true;
                        yield;
                    }
                }
                c.done = true;
                stats.curveMs = performance.now() - t0;
                needDraw.curve = true;
                readout.textContent = summary();
            })();
            kickWork();
        }

        // Background work: a slice per frame, while the figure is on screen and
        // the tab is visible (the first data set is made regardless).
        const needDraw = { curve: false };
        const canWork = () => !document.hidden && (visible || !data);
        function kickWork() { if (!workRaf && (dataJob || curveJob) && canWork()) workRaf = requestAnimationFrame(work); }
        function work() {
            workRaf = 0;
            if (!canWork()) return;
            const t0 = performance.now();
            while ((dataJob || curveJob) && performance.now() - t0 < BUDGET) {
                if (dataJob) { if (dataJob.next().done) dataJob = null; }
                else if (curveJob.next().done) curveJob = null;
            }
            if (needDraw.curve) { needDraw.curve = false; drawCurve(); }
            kickWork();
        }
        if ('IntersectionObserver' in window) {
            new IntersectionObserver(es => { visible = es[es.length - 1].isIntersecting; kickWork(); }).observe(root);
        }
        document.addEventListener('visibilitychange', kickWork);

        // ---- Scheduling: one refit per animation frame at most.
        let raf = 0, dirtyFit = false, restartCurve = false;
        function schedule(what, curveToo, user = true) {
            if (what === 'fit') dirtyFit = true;
            if (curveToo) restartCurve = true;
            if (user) announce = true;
            if (!raf) raf = requestAnimationFrame(frame);
        }
        function frame() {
            raf = 0;
            if (!data) { drawWaiting(); return; }
            const t0 = performance.now();
            if (dirtyFit) { fitCurrent(); dirtyFit = false; }
            if (restartCurve || !curve) { restartCurve = false; startCurve(); }
            const td = performance.now();
            drawAll();
            stats.drawMs = performance.now() - td;
            const text = summary();
            readout.textContent = text;
            if (announce) { announce = false; D.say(root, text); }
            stats.frameMs = performance.now() - t0;
            stats.frames++;
        }
        D.onChange(() => { if (res) drawAll(); else drawWaiting(); });

        // =====================================================================
        // Text
        // =====================================================================
        function n80(key) {
            // the number of neurons at which the mean curve first reaches R^2 = 0.8
            const m = CURVE_N.map(n => { const ps = curve.pts.filter(p => p.n === n); return ps.reduce((s, p) => s + p[key], 0) / ps.length; });
            for (let i = 0; i < m.length; i++) if (m[i] >= 0.8) {
                if (i === 0) return `${CURVE_N[0]} or fewer`;
                const f = (0.8 - m[i - 1]) / (m[i] - m[i - 1]);
                return `about ${Math.round(CURVE_N[i - 1] + f * (CURVE_N[i] - CURVE_N[i - 1]))}`;
            }
            return null;
        }
        function summary() {
            if (!res) return 'Simulating reaches.';
            const r = res, p = r.p, k = r.sk, g = r.sr;
            const model = p.model === 'weak' ? 'with the weakened movement model (A = I, large W)' : 'with its fitted movement model';
            let t = `${p.n} neurons, ${p.train} training reaches, scored on ${TEST.length} test reaches. `;
            t += `Velocity R² (x and y averaged): Kalman filter ${fx(k.r2, 2)} ${model}, linear regression ${fx(g.r2, 2)}. `;
            t += `On their own training reaches: ${fx(r.skTrain.r2, 2)} and ${fx(r.srTrain.r2, 2)}. `;
            t += `Mean distance from the true hand: Kalman ${k.perr.toFixed(1)} cm, regression ${g.perr.toFixed(1)} cm; at the end of the reach ${k.endErr.toFixed(1)} cm and ${g.endErr.toFixed(1)} cm (the filter's own covariance predicts ${r.endPred.toFixed(1)} cm). `;
            t += `Kalman lag ${p.lag} ms; on validation reaches the best lag is ${r.bestLag} ms. `;
            if (curve && curve.done) {
                const a = n80('kal'), b = n80('reg');
                const kn = p.model === 'weak' ? 'the Kalman filter with its fitted movement model' : 'the Kalman filter';
                if (a && b) t += `On the curve, R² reaches 0.8 at ${a} neurons for ${kn} and ${b} for regression.`;
                else if (a || b) t += `On the curve, R² reaches 0.8 at ${a || b} neurons for ${a ? kn : 'regression'} but stays below it up to 100 neurons for ${a ? 'regression' : kn}.`;
                else t += 'On the curve, R² stays below 0.8 up to 100 neurons for both decoders.';
            }
            return t;
        }

        // =====================================================================
        // Drawing
        // =====================================================================
        function pathsHeight(w) {
            if (w < 560) { const s = Math.min(w - 52, 340); return 2 * (s + 64) + 40; }
            const s = Math.min((w - 28) / 2 - 52, 360);
            return s + 64 + 22;
        }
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
                ctx.strokeStyle = it.color; ctx.fillStyle = it.color; ctx.lineWidth = it.lw || 1.6; ctx.globalAlpha = it.alpha || 1;
                ctx.setLineDash(it.dash || []);
                if (it.dot) { ctx.beginPath(); ctx.arc(cx + 9, my, 3, 0, 2 * Math.PI); ctx.fill(); }
                else if (it.ring) { ctx.beginPath(); ctx.arc(cx + 9, my, 5, 0, 2 * Math.PI); ctx.stroke(); }
                else { ctx.beginPath(); ctx.moveTo(cx, my); ctx.lineTo(cx + 18, my); ctx.stroke(); }
                ctx.restore();
                ctx.fillStyle = c.muted; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                ctx.fillText(it.text, cx + 22, my);
                cx += w;
            }
            return cy + lh - y;
        }
        function drawWaiting() {
            const c = D.colors();
            for (const k of ['paths', 'vel', 'curve']) {
                const { ctx, w, h } = cv[k];
                ctx.clearRect(0, 0, w, h);
                ctx.font = c.font; ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
                ctx.fillText('Simulating reaches…', w / 2, h / 2);
            }
        }
        function drawAll() { drawPaths(); drawVel(); drawCurve(); }

        // ---- The decoded and true paths of 8 test reaches, one panel per decoder
        function drawPaths() {
            const { ctx, w, h } = cv.paths, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            const kalCol = c.accent, regCol = c.second;
            const lh = legend(ctx, c, [
                { color: c.ink, lw: 1.2, alpha: 0.55, text: 'true path' },
                { color: kalCol, lw: 2, text: 'Kalman filter' },
                { color: regCol, lw: 2, text: 'regression' },
                { color: c.muted, ring: true, lw: 1.2, text: 'target, 10 cm out' },
            ], 4, 2, w - 8);
            const stacked = w < 560;
            const s = stacked ? Math.min(w - 52, 340) : Math.min((w - 28) / 2 - 52, 360);
            const y0 = lh + 10;
            const panels = [
                { key: 'kal', col: kalCol, title: res.p.model === 'weak' ? 'Kalman filter, A = I, large W' : 'Kalman filter', sc: res.sk },
                { key: 'reg', col: regCol, title: 'Regression, velocity summed to position', sc: res.sr },
            ];
            panels.forEach((pn, i) => {
                const x0 = stacked ? (w - s) / 2 + 18 : i * (w / 2) + (w / 2 - s) / 2 + 18;
                const top = stacked ? y0 + i * (s + 64 + 10) : y0;
                const box = { x: x0, y: top + 20, w: s, h: s };
                ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                ctx.fillText(pn.title, box.x, top + 8);
                ctx.fillStyle = c.muted; ctx.textAlign = 'right';
                ctx.fillText(`R² ${fx(pn.sc.r2, 2)}`, box.x + box.w, top + 8);
                const A = D.axes(ctx, box, {
                    xmin: -13, xmax: 13, ymin: -13, ymax: 13, grid: true,
                    xticks: [-10, -5, 0, 5, 10], yticks: [-10, -5, 0, 5, 10], xfmt: v => fx(v, 0), yfmt: v => fx(v, 0),
                });
                ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'top';
                ctx.fillText('x (cm)', box.x + box.w / 2, box.y + box.h + 20);
                ylabel(ctx, c, 'y (cm)', box.x - 36, box.y + box.h / 2);
                ctx.save();
                ctx.beginPath(); ctx.rect(box.x + 1, box.y, box.w - 1, box.h); ctx.clip();
                // targets
                ctx.strokeStyle = c.muted; ctx.lineWidth = 1.2;
                const rPx = Math.abs(A.x(1) - A.x(0));
                for (let d = 0; d < 8; d++) {
                    const a = d * Math.PI / 4;
                    ctx.beginPath(); ctx.arc(A.x(DIST * Math.cos(a)), A.y(DIST * Math.sin(a)), rPx, 0, 2 * Math.PI); ctx.stroke();
                }
                ctx.lineJoin = 'round'; ctx.lineCap = 'round';
                for (const sh of res.shown) {
                    const X = data.sim.X, o = sh.tr * NB * 4;
                    ctx.strokeStyle = c.ink; ctx.globalAlpha = 0.55; ctx.lineWidth = 1.2;
                    ctx.beginPath(); ctx.moveTo(A.x(0), A.y(0));
                    for (let k = 0; k < NB; k++) ctx.lineTo(A.x(X[o + k * 4]), A.y(X[o + k * 4 + 1]));
                    ctx.stroke();
                    ctx.globalAlpha = 1;
                    const dd = sh[pn.key];
                    ctx.strokeStyle = pn.col; ctx.lineWidth = 2;
                    ctx.beginPath(); ctx.moveTo(A.x(0), A.y(0));
                    for (let k = 0; k < NB; k++) ctx.lineTo(A.x(dd[k * 4]), A.y(dd[k * 4 + 1]));
                    ctx.stroke();
                    ctx.fillStyle = pn.col;
                    ctx.beginPath(); ctx.arc(A.x(dd[(NB - 1) * 4]), A.y(dd[(NB - 1) * 4 + 1]), 3, 0, 2 * Math.PI); ctx.fill();
                }
                ctx.restore();
                ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'bottom'; ctx.font = c.font;
                ctx.fillText(`mean error ${pn.sc.perr.toFixed(1)} cm`, box.x + box.w - 4, box.y + box.h - 4);
            });
        }

        // ---- x and y velocity against time for the same 8 reaches, one after another
        function drawVel() {
            const { ctx, w } = cv.vel, c = D.colors(), h = cv.vel.h - PADT;
            ctx.clearRect(0, 0, w, cv.vel.h);
            ctx.save(); ctx.translate(0, PADT);
            const x0 = 48, x1 = w - 8;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(w < 520 ? 'Velocity, the 8 test reaches in a row' : 'Velocity against time, the same 8 test reaches one after another', x0, 8);
            const lh = legend(ctx, c, [
                { color: c.ink, lw: 1.4, text: 'true' },
                { color: c.accent, lw: 1.6, text: 'Kalman filter' },
                { color: c.second, lw: 1.6, text: 'regression' },
            ], x0, 18, x1 - x0);
            const top = 18 + lh + 18, bottom = h - 34, gap = 14;
            const sh = (bottom - top - gap) / 2, Ttot = 8 * NB * DT;
            const X = data.sim.X;
            ['x', 'y'].forEach((ax, i) => {
                const box = { x: x0, y: top + i * (sh + gap), w: x1 - x0, h: sh };
                const A = D.axes(ctx, box, {
                    xmin: 0, xmax: Ttot, ymin: -50, ymax: 50, grid: true,
                    xticks: i === 1 ? (box.w < 360 ? [0, 2, 4, 6, 8] : [0, 1, 2, 3, 4, 5, 6, 7, 8]) : [],
                    yticks: [-40, 0, 40], yfmt: v => fx(v, 0),
                });
                ylabel(ctx, c, `v${ax} (cm/s)`, 10, box.y + box.h / 2);
                // reach boundaries and target arrows
                ctx.strokeStyle = c.line; ctx.lineWidth = 1;
                for (let r = 1; r < 8; r++) { const x = Math.round(A.x(r * NB * DT)) + 0.5; ctx.beginPath(); ctx.moveTo(x, box.y); ctx.lineTo(x, box.y + box.h); ctx.stroke(); }
                if (i === 0) {
                    ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom'; ctx.font = c.font;
                    res.shown.forEach((s, r) => ctx.fillText(ARROWS[s.dir], A.x((r + 0.5) * NB * DT), box.y - 2));
                }
                ctx.save();
                ctx.beginPath(); ctx.rect(box.x + 1, box.y, box.w - 1, box.h); ctx.clip();
                ctx.lineJoin = 'round';
                const series = [
                    { col: c.second, lw: 1.4, get: (s, k) => s.reg[k * 4 + 2 + i] },
                    { col: c.accent, lw: 1.6, get: (s, k) => s.kal[k * 4 + 2 + i] },
                    { col: c.ink, lw: 1.4, get: (s, k) => X[(s.tr * NB + k) * 4 + 2 + i] },
                ];
                for (const se of series) {
                    ctx.strokeStyle = se.col; ctx.lineWidth = se.lw;
                    res.shown.forEach((s, r) => {
                        ctx.beginPath();
                        for (let k = 0; k < NB; k++) { const x = A.x((r * NB + k + 0.5) * DT), y = A.y(se.get(s, k)); if (k) ctx.lineTo(x, y); else ctx.moveTo(x, y); }
                        ctx.stroke();
                    });
                }
                ctx.restore();
            });
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom'; ctx.font = c.font;
            ctx.fillText('time (s), 1.1 s per reach', x0 + (x1 - x0) / 2, h - 1);
            ctx.restore();
        }

        // ---- Test R^2 against the number of neurons
        function drawCurve() {
            const { ctx, w } = cv.curve, c = D.colors(), h = cv.curve.h - PADT;
            ctx.clearRect(0, 0, w, cv.curve.h);
            if (!curve) return;
            ctx.save(); ctx.translate(0, PADT);
            const x0 = 48, x1 = w - 12;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(w < 520 ? 'Test velocity R² against neurons' : 'Test velocity R² against the number of neurons (random subsets)', x0, 8);
            const items = [
                { color: c.accent, lw: 2, text: 'Kalman filter' },
                { color: c.third, lw: 1.6, dash: [5, 3], text: 'Kalman, A = I, large W' },
                { color: c.second, lw: 2, text: 'regression' },
            ];
            const lh = legend(ctx, c, items, x0, 18, x1 - x0);
            const box = { x: x0, y: 18 + lh + 12, w: x1 - x0, h: 0 };
            box.h = h - 34 - box.y;
            const show = curve.done || !D.reduceMotion;
            const pts = show ? curve.pts : [];
            let lo = 0;
            for (const p of pts) lo = Math.min(lo, p.kal, p.weak, p.reg);
            const ymin = Math.max(-1, Math.floor(lo * 5) / 5);
            const yt = []; for (let v = ymin; v <= 1.0001; v += 0.2) yt.push(+v.toFixed(1));
            const A = D.axes(ctx, box, {
                xmin: 0, xmax: NMAX, ymin, ymax: 1, grid: true,
                xticks: [0, 20, 40, 60, 80, 100], yticks: yt, yfmt: v => fx(v, 1),
            });
            ylabel(ctx, c, 'velocity R²', 10, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('neurons N', box.x + box.w / 2, h - 1);
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y - 3, box.w + 4, box.h + 6); ctx.clip();
            // the current N
            const xs = Math.round(A.x(P.n)) + 0.5;
            ctx.strokeStyle = c.ink; ctx.globalAlpha = 0.5; ctx.lineWidth = 1; ctx.setLineDash([2, 3]);
            ctx.beginPath(); ctx.moveTo(xs, box.y); ctx.lineTo(xs, box.y + box.h); ctx.stroke();
            ctx.setLineDash([]); ctx.globalAlpha = 1;
            const keys = [['weak', c.third, [5, 3], 1.6], ['reg', c.second, [], 2], ['kal', c.accent, [], 2]];
            for (const [key, col, dash, lw] of keys) {
                ctx.fillStyle = col; ctx.globalAlpha = 0.45;
                for (const p of pts) { ctx.beginPath(); ctx.arc(A.x(p.n), A.y(Math.max(ymin, p[key])), 2.2, 0, 2 * Math.PI); ctx.fill(); }
                ctx.globalAlpha = 1;
                const means = [];
                for (const n of CURVE_N) { const ps = pts.filter(p => p.n === n); if (ps.length === CURVE_SUBSETS(n)) means.push([n, ps.reduce((s, p) => s + p[key], 0) / ps.length]); }
                ctx.strokeStyle = col; ctx.lineWidth = lw; ctx.setLineDash(dash); ctx.lineJoin = 'round';
                ctx.beginPath();
                means.forEach(([n, v], i) => { const x = A.x(n), y = A.y(Math.max(ymin, v)); if (i) ctx.lineTo(x, y); else ctx.moveTo(x, y); });
                ctx.stroke(); ctx.setLineDash([]);
            }
            ctx.restore();
            // this figure's own fits, at the current N
            if (res) {
                ctx.lineWidth = 1.5;
                for (const [v, col] of [[res.sk.r2, res.p.model === 'weak' ? c.third : c.accent], [res.sr.r2, c.second]]) {
                    ctx.strokeStyle = col; ctx.fillStyle = c.surface;
                    ctx.beginPath(); ctx.arc(A.x(P.n), A.y(Math.max(ymin, v)), 4.5, 0, 2 * Math.PI); ctx.fill(); ctx.stroke();
                }
            }
            if (!curve.done) {
                ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'bottom';
                ctx.fillText(`fitting subsets, ${curve.pts.length} of ${curve.total}`, box.x + box.w - 4, box.y + box.h - 4);
            }
            ctx.restore();
        }

        drawWaiting();
        newData(false);

        // For checking from the console or a test.
        window.demoA11 = {
            stats, P, get res() { return res; }, get curve() { return curve; }, get data() { return data; },
            fitKalman, decodeKalman, score, summary, TEST, NB, solveReg, cholFor, decodeReg, fitCurrent: () => fitCurrent(),
        };
    }
})();
