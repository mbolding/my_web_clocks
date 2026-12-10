/*
 * A8 "Try it": a simulated observer combining vision and hearing.
 *
 * The model on the page, with no prior:
 *   x_V ~ N(s_V, sigma_V^2), x_A ~ N(s_A, sigma_A^2), independent
 *   s_hat = w_V x_V + w_A x_A,  w_V = sigma_A^2 / (sigma_V^2 + sigma_A^2)
 *   sigma_VA^2 = sigma_V^2 sigma_A^2 / (sigma_V^2 + sigma_A^2)
 * Defaults are the worked example: sigma_A = 4 deg, sigma_V = 1, 4 or 8 deg.
 *
 * The simulated experiment follows "Building it": n trials of light alone and
 * of sound alone (both at the center), and n trials of both together at each
 * of seven conflicts s_V - s_A = -6 ... +6 deg, the light and the sound placed
 * symmetrically about the center. A response is the observer's estimate plus
 * optional response (click) noise, which does not combine. The observer
 * either weights by reliability or always reports the light ("vision always
 * wins"), the old capture account.
 *
 * Analysis, as a student would do it: each single-sense sigma is the standard
 * deviation of its responses; the combined sigma is pooled over the conflict
 * levels after subtracting each level's mean; the prediction uses the
 * measured single-sense sigmas; the empirical visual weight is the slope of
 * the mean response (measured from the sound) against the conflict. Every
 * interval is a 95% percentile interval from 1,000 bootstrap resamples within
 * each condition, computed in slices over animation frames.
 *
 * The standard normal draws are made once per seed and scaled, so moving a
 * slider changes the same simulated trials smoothly. Plain canvas, no
 * libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a8', init);

    function init(root, D) {
        const LEVELS = [-6, -4, -2, 0, 2, 4, 6], K = LEVELS.length;
        const NMAX = 240, BOOT = 1000, BIN = 1, XR = 16;
        const PRESETS = { 1: 'Sharp dot', 4: 'Blurred', 8: 'Very blurred' };
        const $ = s => root.querySelector(s);
        const readout = $('#demo-a8-readout');
        const cv = {
            dist: D.canvas($('#demo-a8-dist'), w => w < 480 ? 270 : Math.min(320, Math.max(270, w * 0.38))),
            plots: D.canvas($('#demo-a8-plots'), w => w < 560 ? 620 : Math.min(370, Math.max(320, w * 0.46))),
        };
        const P = { sv: 1, sa: 4, conflict: 4, n: 60, motor: 0, observer: 'optimal', seed: 1 };
        const stats = { simMs: 0, drawMs: 0, firstFrameMs: 0, bootMs: 0, frames: 0 };

        // ---- Number formats (a real minus sign, degrees)
        const minus = s => s.replace('-', '−');
        const fx = (v, d) => minus(v.toFixed(d));
        const degS = v => (v > 0 ? '+' : '') + fx(v, Number.isInteger(v) ? 0 : 1) + '°';
        const deg = v => (v < 10 ? v.toFixed(2) : v.toFixed(1)) + '°';
        const fmtSigma = v => (Number.isInteger(v) ? v.toFixed(0) : v.toFixed(v * 4 % 2 ? 2 : 1)) + '°';

        // ---- Controls
        const target = D.seg($('#demo-a8-target'), v => { svSlider.set(+v); P.sv = +v; schedule(); });
        const observer = D.seg($('#demo-a8-observer'), v => { P.observer = v; schedule(); });
        const targetBtns = [...$('#demo-a8-target').querySelectorAll('[data-value]')];
        function syncTarget() {
            const match = targetBtns.find(b => +b.dataset.value === P.sv);
            if (match) target.set(match.dataset.value);
            else targetBtns.forEach(b => b.setAttribute('aria-pressed', 'false'));
        }
        const svSlider = D.slider(root, 'demo-a8-sv', v => fmtSigma(v) + (PRESETS[v] ? ` (${PRESETS[v].toLowerCase()})` : ''), v => { P.sv = v; syncTarget(); schedule(); });
        D.slider(root, 'demo-a8-sa', fmtSigma, v => { P.sa = v; schedule(); });
        D.slider(root, 'demo-a8-conflict', v => v === 0 ? 'none' : degS(v), v => { P.conflict = v; schedule(); });
        D.slider(root, 'demo-a8-n', v => String(v), v => { P.n = v; schedule(); });
        D.slider(root, 'demo-a8-motor', v => v === 0 ? 'off' : fmtSigma(v), v => { P.motor = v; schedule(); });
        $('#demo-a8-new').addEventListener('click', () => { P.seed++; schedule(); });
        P.sv = +$('#demo-a8-sv').value; P.sa = +$('#demo-a8-sa').value; P.conflict = +$('#demo-a8-conflict').value;
        P.n = +$('#demo-a8-n').value; P.motor = +$('#demo-a8-motor').value; P.observer = observer.value || 'optimal';
        syncTarget();

        // ---- Standard normal draws for one seed, in separate streams so the
        // first n trials stay the same when n changes.
        let Z = null;
        function draws(seed) {
            if (Z && Z.seed === seed) return Z;
            const fill = (len, s) => { const g = D.gauss(D.rng(s)), a = new Float64Array(len); for (let i = 0; i < len; i++) a[i] = g(); return a; };
            const b = seed * 1000003;
            Z = {
                seed,
                v: fill(NMAX, b + 1), mv: fill(NMAX, b + 2), a: fill(NMAX, b + 3), ma: fill(NMAX, b + 4),
                cv: fill(K * NMAX, b + 5), ca: fill(K * NMAX, b + 6), cm: fill(K * NMAX, b + 7),
            };
            return Z;
        }

        // ---- Statistics helpers
        function meanVar(arr, off, n) {
            let s = 0; for (let i = 0; i < n; i++) s += arr[off + i];
            const m = s / n;
            let ss = 0; for (let i = 0; i < n; i++) { const d = arr[off + i] - m; ss += d * d; }
            return { m, ss };
        }
        const predSigma = (a, b) => Math.sqrt(a * a * b * b / (a * a + b * b));
        const predW = (a, b) => b * b / (a * a + b * b);
        let SXX = 0; for (const d of LEVELS) SXX += d * d;     // the levels are symmetric, so their mean is 0

        // ---- One simulated experiment
        let sim = null;
        function simulate() {
            const t0 = performance.now();
            const z = draws(P.seed), n = P.n, sv = P.sv, sa = P.sa, sm = P.motor, capture = P.observer === 'capture';
            const wV = predW(sv, sa), sVA = predSigma(sv, sa);
            const V = new Float64Array(n), A = new Float64Array(n), Y = new Float64Array(K * n);
            for (let i = 0; i < n; i++) { V[i] = sv * z.v[i] + sm * z.mv[i]; A[i] = sa * z.a[i] + sm * z.ma[i]; }
            for (let k = 0; k < K; k++) {
                const sV = LEVELS[k] / 2, sA = -LEVELS[k] / 2;
                for (let i = 0; i < n; i++) {
                    const j = k * NMAX + i;
                    const xV = sV + sv * z.cv[j], xA = sA + sa * z.ca[j];
                    const est = capture ? xV : wV * xV + (1 - wV) * xA;
                    Y[k * n + i] = est + sm * z.cm[j] - sA;        // response measured from the sound
                }
            }
            const pt = estimate(V, A, Y, n);
            sim = {
                p: { ...P }, n, V, A, Y, pt, model: { wV, sVA },
                boot: { rep: 0, done: false, rand: D.rng(P.seed * 7919 + 13), s: Array.from({ length: 6 + K }, () => new Float64Array(BOOT)), ci: null },
            };
            stats.simMs = performance.now() - t0;
        }

        // The analysis of one data set, or of one bootstrap resample (idx given).
        const meansBuf = new Float64Array(K);
        function estimate(V, A, Y, n) {
            const v = meanVar(V, 0, n), a = meanVar(A, 0, n);
            let ss = 0, sxy = 0;
            for (let k = 0; k < K; k++) { const r = meanVar(Y, k * n, n); meansBuf[k] = r.m; ss += r.ss; sxy += LEVELS[k] * r.m; }
            const sV = Math.sqrt(v.ss / (n - 1)), sA = Math.sqrt(a.ss / (n - 1));
            return { sV, sA, sVA: Math.sqrt(ss / (K * n - K)), pred: predSigma(sV, sA), wPred: predW(sV, sA), slope: sxy / SXX, means: Array.from(meansBuf) };
        }

        // Bootstrap: resample with replacement within each condition and each conflict level.
        function bootSlice(deadline) {
            const b = sim.boot, n = sim.n, rand = b.rand, V = sim.V, A = sim.A, Y = sim.Y;
            const resample = (arr, off) => {
                let s = 0, q = 0;
                for (let i = 0; i < n; i++) { const x = arr[off + ((rand() * n) | 0)]; s += x; q += x * x; }
                const m = s / n;
                return { m, ss: Math.max(0, q - n * m * m) };
            };
            while (b.rep < BOOT) {
                const v = resample(V, 0), a = resample(A, 0);
                let ss = 0, sxy = 0;
                const i = b.rep++;
                for (let k = 0; k < K; k++) { const r = resample(Y, k * n); ss += r.ss; sxy += LEVELS[k] * r.m; b.s[6 + k][i] = r.m; }
                const sV = Math.sqrt(v.ss / (n - 1)), sA = Math.sqrt(a.ss / (n - 1));
                b.s[0][i] = sV; b.s[1][i] = sA; b.s[2][i] = Math.sqrt(ss / (K * n - K));
                b.s[3][i] = predSigma(sV, sA); b.s[4][i] = predW(sV, sA); b.s[5][i] = sxy / SXX;
                if ((b.rep & 15) === 0 && performance.now() > deadline) break;
            }
            if (b.rep >= BOOT) {
                const pct = arr => { const s = arr.slice().sort(); return [s[Math.floor(0.025 * BOOT)], s[Math.ceil(0.975 * BOOT) - 1]]; };
                const c = b.s.map(pct);
                b.ci = { sV: c[0], sA: c[1], sVA: c[2], pred: c[3], wPred: c[4], slope: c[5], means: c.slice(6) };
                b.done = true;
                lastCI = { pt: sim.pt, ci: b.ci };
            }
            return b.done;
        }

        // While new intervals are being computed, the plots show the last ones,
        // moved to the new estimates and faded, so they do not flicker during a
        // drag. The readout gives only finished intervals.
        let lastCI = null;
        function plotCI() {
            if (sim.boot.ci) return { ci: sim.boot.ci, stale: false };
            if (!lastCI) return { ci: null, stale: true };
            const ci = {};
            const shift = (old, oldPt, newPt, floor) => { const d = newPt - oldPt; return [floor ? Math.max(0, old[0] + d) : old[0] + d, old[1] + d]; };
            for (const k of ['sV', 'sA', 'sVA', 'pred']) ci[k] = shift(lastCI.ci[k], lastCI.pt[k], sim.pt[k], true);
            for (const k of ['wPred', 'slope']) ci[k] = shift(lastCI.ci[k], lastCI.pt[k], sim.pt[k], false);
            ci.means = lastCI.ci.means.map((m, j) => shift(m, lastCI.pt.means[j], sim.pt.means[j], false));
            return { ci, stale: true };
        }

        // ---- Scheduling: input is coalesced to one update per animation
        // frame. The bootstrap runs in slices of about 6 ms, one per frame, and
        // only while the figure is on screen and the tab is visible.
        let raf = 0, visible = true, announce = false, dirty = true, workStart = 0;
        const working = () => visible && !document.hidden;
        function schedule(user = true) {
            if (user) { announce = true; dirty = true; }
            if (!raf) raf = requestAnimationFrame(step);
        }
        function step() {
            raf = 0;
            const t0 = performance.now();
            const fresh = dirty;
            if (dirty) { simulate(); dirty = false; workStart = t0; }
            if (!sim.boot.done && working()) bootSlice(performance.now() + 6);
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
        const range = (ci, f) => ci ? ` (${f(ci[0])} to ${f(ci[1])})` : '';
        const w2 = v => fx(v, 2);
        function summary() {
            const s = sim, p = s.p, pt = s.pt, ci = s.boot.ci, m = s.model;
            const lvl = LEVELS.indexOf(p.conflict);
            const click = p.motor > 0 ? ` (${deg(Math.hypot(m.sVA, p.motor))} with the click noise)` : '';
            let text = p.observer === 'capture'
                ? `This observer ignores the sound and reports the light. The reliability model would give a visual weight of ${m.wV.toFixed(2)} and a combined spread of ${deg(m.sVA)}${click}. `
                : `Model: visual weight ${m.wV.toFixed(2)}, combined spread ${deg(m.sVA)}${click}. `;
            text += `Measured from ${s.n} trials per condition: vision ${deg(pt.sV)}, hearing ${deg(pt.sA)}, both ${deg(pt.sVA)}${range(ci && ci.sVA, deg)}, predicted from the single senses ${deg(pt.pred)}${range(ci && ci.pred, deg)}. `;
            text += `Conflict slope ${w2(pt.slope)}${range(ci && ci.slope, w2)}, predicted visual weight ${w2(pt.wPred)}${range(ci && ci.wPred, w2)}. `;
            if (p.conflict === 0) text += 'With no conflict the responses center on the event, and the weights cannot be seen.';
            else {
                const y = pt.means[lvl];
                text += `At the ${Math.abs(p.conflict)}° conflict shown the responses land on average ${fx(y * Math.sign(p.conflict), 1)}° from the sound toward the light, ${Math.round(100 * y / p.conflict)}% of the way.`;
            }
            if (!ci) text += ' Computing bootstrap intervals...';
            return text;
        }

        // ---- Drawing helpers
        function ylabel(ctx, c, text, x, yMid) {
            ctx.save(); ctx.translate(x, yMid); ctx.rotate(-Math.PI / 2);
            ctx.fillStyle = c.muted; ctx.font = c.font; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
            ctx.fillText(text, 0, 0); ctx.restore();
        }
        // Legend items laid out left to right, wrapping. Returns the height used.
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
                if (it.kind === 'bar') { ctx.globalAlpha = 0.35; ctx.fillRect(cx + 2, my - 5, 14, 10); }
                else if (it.kind === 'dot') { ctx.beginPath(); ctx.arc(cx + 9, my, 3.5, 0, 2 * Math.PI); ctx.fill(); ctx.beginPath(); ctx.moveTo(cx + 9, my - 6); ctx.lineTo(cx + 9, my + 6); ctx.lineWidth = 1.2; ctx.stroke(); }
                else if (it.kind === 'vline') { ctx.setLineDash([2, 2]); ctx.beginPath(); ctx.moveTo(cx + 9, my - 6); ctx.lineTo(cx + 9, my + 6); ctx.stroke(); }
                else { ctx.setLineDash(it.dash || []); ctx.beginPath(); ctx.moveTo(cx, my); ctx.lineTo(cx + 18, my); ctx.stroke(); }
                ctx.restore();
                ctx.fillStyle = c.muted; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                ctx.fillText(it.text, cx + 22, my);
                cx += w;
            }
            return cy + lh - y;
        }
        const normPdf = (x, mu, s) => Math.exp(-0.5 * ((x - mu) / s) ** 2) / (s * Math.sqrt(2 * Math.PI));
        function niceStep(span, fit) {
            for (const v of [0.5, 1, 2, 5, 10, 20, 50, 100]) if (span / v <= fit) return v;
            return 200;
        }

        function drawAll() { drawDist(); drawPlots(); }

        // ---- Top: where the responses land at the conflict shown
        function drawDist() {
            const { ctx, w, h } = cv.dist, c = D.colors(), s = sim, p = s.p;
            ctx.clearRect(0, 0, w, h);
            const x0 = 44, x1 = w - 12;
            const sV = p.conflict / 2, sA = -p.conflict / 2, n = s.n, sm = p.motor;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(p.conflict === 0 ? 'Light and sound together, no conflict' : `Light and sound ${Math.abs(p.conflict)}° apart: where the responses land`, x0, 8);
            const items = [
                { kind: 'line', color: c.third, text: `light alone, at ${degS(sV)}` },
                { kind: 'line', color: c.second, text: `sound alone, at ${degS(sA)}` },
                { kind: 'line', color: c.accent, lw: 2.2, text: 'both, predicted' },
                { kind: 'bar', color: c.accent, text: `both, ${n} simulated trials` },
            ];
            const lh = legend(ctx, c, items, x0, 18, x1 - x0);
            const box = { x: x0, y: 18 + lh + 8, w: x1 - x0, h: 0 };
            box.h = h - 36 - box.y;

            // Histogram of the combined responses (absolute position) in 1 degree bins.
            const NB = 2 * XR / BIN, hist = new Float64Array(NB);
            const lvl = LEVELS.indexOf(p.conflict);
            let outside = 0;
            for (let i = 0; i < n; i++) {
                const r = s.Y[lvl * n + i] + sA, b = Math.floor((r + XR) / BIN);
                if (b >= 0 && b < NB) hist[b]++; else outside++;
            }
            const sVr = Math.hypot(p.sv, sm), sAr = Math.hypot(p.sa, sm), sCr = Math.hypot(s.model.sVA, sm);
            const muC = s.model.wV * sV + (1 - s.model.wV) * sA;
            const scale = n * BIN;
            let top = Math.max(...hist, scale * normPdf(0, 0, Math.min(sVr, sAr, sCr)));
            top *= 1.08;
            const fit = Math.max(2, Math.floor(box.h / 24));
            const ystep = niceStep(top, fit), ymax = Math.max(ystep, Math.ceil(top / ystep) * ystep);
            const yt = []; for (let v = 0; v <= ymax + 1e-9; v += ystep) yt.push(v);
            const narrow = box.w < 360;
            const xt = []; for (let v = -XR; v <= XR; v += narrow ? 8 : 4) xt.push(v);
            const Ax = D.axes(ctx, box, { xmin: -XR, xmax: XR, ymin: 0, ymax, xticks: xt, yticks: yt, grid: true, xfmt: v => minus(v + '°'), yfmt: v => String(v) });
            ylabel(ctx, c, `trials per ${BIN}° bin`, 9, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText(box.w < 420 ? 'reported location (° from center)' : 'reported location (degrees from the center of the screen)', box.x + box.w / 2, h - 1);

            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y - 2, box.w, box.h + 2); ctx.clip();
            // bars
            ctx.fillStyle = c.accent; ctx.globalAlpha = 0.35;
            for (let b = 0; b < NB; b++) {
                if (!hist[b]) continue;
                const xa = Ax.x(-XR + b * BIN), xb = Ax.x(-XR + (b + 1) * BIN), y = Ax.y(hist[b]);
                ctx.fillRect(xa + 0.5, y, xb - xa - 1, Ax.y(0) - y);
            }
            ctx.globalAlpha = 1;
            // where the light and the sound were
            ctx.setLineDash([2, 3]); ctx.lineWidth = 1.4;
            for (const [x, col] of [[sA, c.second], [sV, c.third]]) {
                ctx.strokeStyle = col; ctx.beginPath(); ctx.moveTo(Ax.x(x), box.y); ctx.lineTo(Ax.x(x), box.y + box.h); ctx.stroke();
            }
            ctx.setLineDash([]);
            // predicted response distributions
            const curve = (mu, sd, col, lw) => {
                ctx.strokeStyle = col; ctx.lineWidth = lw; ctx.beginPath();
                const steps = Math.max(80, Math.round(box.w / 2));
                for (let i = 0; i <= steps; i++) {
                    const x = -XR + 2 * XR * i / steps, y = Ax.y(scale * normPdf(x, mu, sd));
                    if (i === 0) ctx.moveTo(Ax.x(x), y); else ctx.lineTo(Ax.x(x), y);
                }
                ctx.stroke();
            };
            curve(sA, sAr, c.second, 1.6);
            curve(sV, sVr, c.third, 1.6);
            curve(muC, sCr, c.accent, 2.2);
            ctx.restore();
            if (outside) {
                ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'top';
                ctx.fillText(`${outside} off the scale`, box.x + box.w - 2, box.y + 2);
            }
        }

        // ---- Bottom: the two plots of "Make the prediction and compare"
        function drawPlots() {
            const { ctx, w, h } = cv.plots, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            const stacked = w < 560, gap = stacked ? 22 : 28, t = 12;
            if (stacked) {
                const hh = (h - t - gap) / 2;
                drawConflict(ctx, c, { x: 0, y: t, w, h: hh });
                drawSpread(ctx, c, { x: 0, y: t + hh + gap, w, h: hh });
            } else {
                const ww = (w - gap) / 2;
                drawConflict(ctx, c, { x: 0, y: t, w: ww, h: h - t });
                drawSpread(ctx, c, { x: ww + gap, y: t, w: ww, h: h - t });
            }
        }

        function drawConflict(ctx, c, r) {
            const s = sim, pt = s.pt, { ci, stale } = plotCI(), n = s.n;
            const x0 = r.x + 44, x1 = r.x + r.w - 8;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText('Testing the weights', x0, r.y + 8);
            const items = [
                { kind: 'dot', color: c.ink, text: 'mean response, 95%' },
                { kind: 'line', color: c.accent, lw: 2, text: `predicted, slope ${pt.wPred.toFixed(2)}` },
                { kind: 'line', color: c.muted, dash: [4, 3], lw: 1.2, text: 'vision or hearing wins' },
            ];
            const lh = legend(ctx, c, items, x0, r.y + 18, x1 - x0);
            const box = { x: x0, y: r.y + 18 + lh + 8, w: x1 - x0, h: 0 };
            box.h = r.y + r.h - 36 - box.y;
            const YR = 8;
            const A = D.axes(ctx, box, {
                xmin: -7, xmax: 7, ymin: -YR, ymax: YR, grid: true,
                xticks: LEVELS, yticks: box.h < 150 ? [-8, -4, 0, 4, 8] : [-8, -6, -4, -2, 0, 2, 4, 6, 8],
                xfmt: v => minus(String(v)), yfmt: v => minus(String(v)),
            });
            ylabel(ctx, c, 'mean response from the sound (°)', r.x + 9, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('conflict, light minus sound (°)', box.x + box.w / 2, r.y + r.h - 1);

            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y, box.w, box.h); ctx.clip();
            // the conflict shown on top
            const p = s.p;
            ctx.fillStyle = c.soft; ctx.fillRect(A.x(p.conflict) - 8, box.y, 16, box.h);
            // the two capture lines
            ctx.strokeStyle = c.muted; ctx.lineWidth = 1.2; ctx.setLineDash([4, 3]);
            ctx.beginPath(); ctx.moveTo(A.x(-7), A.y(-7)); ctx.lineTo(A.x(7), A.y(7)); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(A.x(-7), A.y(0)); ctx.lineTo(A.x(7), A.y(0)); ctx.stroke();
            ctx.setLineDash([]);
            // the prediction, with the band from its bootstrap interval
            if (ci) {
                ctx.fillStyle = c.accent; ctx.globalAlpha = stale ? 0.07 : 0.15;
                ctx.beginPath();
                ctx.moveTo(A.x(-7), A.y(-7 * ci.wPred[0])); ctx.lineTo(A.x(7), A.y(7 * ci.wPred[0]));
                ctx.lineTo(A.x(7), A.y(7 * ci.wPred[1])); ctx.lineTo(A.x(-7), A.y(-7 * ci.wPred[1]));
                ctx.closePath(); ctx.fill(); ctx.globalAlpha = 1;
            }
            ctx.strokeStyle = c.accent; ctx.lineWidth = 2;
            ctx.beginPath(); ctx.moveTo(A.x(-7), A.y(-7 * pt.wPred)); ctx.lineTo(A.x(7), A.y(7 * pt.wPred)); ctx.stroke();
            ctx.restore();
            // labels for the two capture lines, at the right end
            ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'bottom';
            if (box.w > 200) {
                ctx.fillText('vision wins', A.x(5.6), A.y(7.4));
                ctx.textBaseline = 'top';
                ctx.fillText('hearing wins', A.x(7) - 2, A.y(0) + 3);
            }
            // the measured means, with their 95% bootstrap intervals (mean
            // plus or minus 1.96 standard errors until the first ones are done)
            ctx.strokeStyle = c.ink; ctx.fillStyle = c.ink; ctx.lineWidth = 1.2;
            for (let k = 0; k < K; k++) {
                const m = pt.means[k];
                let lo, hi;
                if (ci && ci.means) { lo = ci.means[k][0]; hi = ci.means[k][1]; }
                else {
                    let ss = 0; for (let i = 0; i < n; i++) { const d = s.Y[k * n + i] - m; ss += d * d; }
                    const se = Math.sqrt(ss / (n - 1) / n) * 1.96;
                    lo = m - se; hi = m + se;
                }
                const x = A.x(LEVELS[k]);
                ctx.globalAlpha = stale && ci ? 0.4 : 1;
                const ya = A.y(Math.max(-YR, lo)), yb = A.y(Math.min(YR, hi));
                ctx.beginPath(); ctx.moveTo(x, ya); ctx.lineTo(x, yb); ctx.moveTo(x - 3, ya); ctx.lineTo(x + 3, ya); ctx.moveTo(x - 3, yb); ctx.lineTo(x + 3, yb); ctx.stroke();
                ctx.globalAlpha = 1;
                ctx.beginPath(); ctx.arc(x, A.y(Math.max(-YR, Math.min(YR, m))), 3.5, 0, 2 * Math.PI); ctx.fill();
            }
            // the fitted slope, as text in the empty lower right
            ctx.fillStyle = c.ink; ctx.textAlign = 'right'; ctx.textBaseline = 'bottom';
            ctx.fillText(`measured slope ${pt.slope.toFixed(2)}`, box.x + box.w - 4, box.y + box.h - 4);
        }

        function drawSpread(ctx, c, r) {
            const s = sim, pt = s.pt, { ci, stale } = plotCI();
            const x0 = r.x + 44, x1 = r.x + r.w - 8;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText('Spread of responses, 95% bootstrap intervals', x0, r.y + 8);
            if (stale) { ctx.fillStyle = c.muted; ctx.fillText('computing intervals...', x0, r.y + 24); }
            const box = { x: x0, y: r.y + 36, w: x1 - x0, h: 0 };
            box.h = r.y + r.h - 36 - box.y;
            const cols = [
                { label: 'vision', v: pt.sV, ci: ci && ci.sV, color: c.third },
                { label: 'hearing', v: pt.sA, ci: ci && ci.sA, color: c.second },
                { label: 'both', v: pt.sVA, ci: ci && ci.sVA, color: c.ink },
                { label: 'predicted', v: pt.pred, ci: ci && ci.pred, color: c.accent },
            ];
            let top = 0;
            for (const col of cols) top = Math.max(top, col.ci ? col.ci[1] : col.v * 1.15);
            top *= 1.08;
            const fit = Math.max(2, Math.floor(box.h / 26));
            const ystep = niceStep(top, fit), ymax = Math.max(ystep, Math.ceil(top / ystep) * ystep);
            const yt = []; for (let v = 0; v <= ymax + 1e-9; v += ystep) yt.push(v);
            const A = D.axes(ctx, box, { xmin: 0, xmax: 4, ymin: 0, ymax, yticks: yt, grid: true, yfmt: v => v + '°' });
            ylabel(ctx, c, 'σ, spread (°)', r.x + 9, box.y + box.h / 2);
            // the model's prediction for both, from the measured single senses, as a guide line
            ctx.strokeStyle = c.accent; ctx.setLineDash([2, 3]); ctx.lineWidth = 1.2;
            ctx.beginPath(); ctx.moveTo(A.x(2), A.y(pt.pred)); ctx.lineTo(A.x(4), A.y(pt.pred)); ctx.stroke();
            ctx.setLineDash([]);
            ctx.textAlign = 'center'; ctx.textBaseline = 'top';
            cols.forEach((col, i) => {
                const x = A.x(i + 0.5);
                ctx.strokeStyle = col.color; ctx.fillStyle = col.color; ctx.lineWidth = 1.6;
                if (col.ci) {
                    ctx.globalAlpha = stale ? 0.4 : 1;
                    const ya = A.y(col.ci[0]), yb = A.y(col.ci[1]);
                    ctx.beginPath(); ctx.moveTo(x, ya); ctx.lineTo(x, yb); ctx.moveTo(x - 5, ya); ctx.lineTo(x + 5, ya); ctx.moveTo(x - 5, yb); ctx.lineTo(x + 5, yb); ctx.stroke();
                    ctx.globalAlpha = 1;
                }
                ctx.beginPath();
                if (i === 3) ctx.rect(x - 4, A.y(col.v) - 4, 8, 8); else ctx.arc(x, A.y(col.v), 4, 0, 2 * Math.PI);
                ctx.fill();
                ctx.fillStyle = c.muted;
                ctx.fillText(col.label, x, box.y + box.h + 6);
                ctx.fillStyle = c.ink;
                ctx.fillText(col.v < 10 ? col.v.toFixed(2) + '°' : col.v.toFixed(1) + '°', x, box.y + box.h + 20);
            });
        }

        schedule(false);

        // For checking from the console or a test.
        window.demoA8 = { stats, P, get sim() { return sim; } };
    }
})();
