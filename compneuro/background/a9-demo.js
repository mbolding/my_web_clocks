/*
 * A9 "Try it": a temporal-difference learner on the cue and delayed reward task.
 *
 * The model on the page, exactly:
 *   steps of dt = 0.1 s, 40 steps a trial, cue at step 10, reward at step 10 + D
 *   tapped delay line: feature x_k(t) = 1 when exactly k steps have passed
 *   since the cue, so V_t = w_(t-10) after the cue and 0 before it
 *   delta_t = r_t + gamma V_t - V_(t-1), with V before the first step = 0
 *   w_k <- w_k + alpha delta_t x_k(t-1)            (TD(0))
 *   e_k <- gamma lambda e_k + x_k(t-1); w_k <- w_k + alpha delta_t e_k   (TD(lambda))
 * Defaults are the page's table: gamma = 0.98, D = 15 steps (1.5 s), r = 1,
 * alpha = 0.2 (the value "What to watch for" uses), 300 trials, and the
 * reward on p = 0.75 of trials, as in the minimum (the slider's value in the
 * page sets it). With these the error on trial 1 (rewarded with seed 1) is
 * exactly 1 at the reward and 0 elsewhere, and the cue error settles near
 * gamma^D p = 0.74 x 0.75 = 0.55 (0.74 for p = 1).
 *
 * The reward comes on each trial with probability p, drawn from a seeded
 * generator, so a run is repeatable and "New trials" changes the seed. After
 * the run, two extra probe trials (one with the reward, one without) are run
 * on the final weights without learning, for the late-trial plot when one
 * kind of trial never happens (p = 1 or p = 0).
 *
 * "Negatives scaled by 1/6" changes only what is plotted and averaged, never
 * the learning rule, as Niv, Duff and Dayan (2005) did.
 *
 * A whole run (up to 1,000 trials of 40 steps) takes well under a millisecond
 * for TD(0) and a few ms for TD(lambda), so every change recomputes it at once,
 * coalesced to one run per animation frame. Plain canvas, no libraries,
 * nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a9', init);

    function init(root, D) {
        const DT = 0.1, T = 40, CUE = 10, K = T - CUE, R_SIZE = 1, CLIP = 0.2, NEG_SCALE = 1 / 6;
        const $ = s => root.querySelector(s);
        const readout = $('#demo-a9-readout');
        const playBtn = $('#demo-a9-play');
        const cv = {
            heat: D.canvas($('#demo-a9-heat'), w => w < 480 ? 310 : Math.min(380, Math.max(310, w * 0.42))),
            plots: D.canvas($('#demo-a9-plots'), w => w < 560 ? 600 : Math.min(360, Math.max(310, w * 0.42))),
        };
        const P = { alpha: 0.2, gamma: 0.98, p: 0.75, D: 15, lambda: 0, n: 300, shown: 25, scale: 'clip', signal: 'td', seed: 1 };
        const stats = { simMs: 0, drawMs: 0, frameMs: 0, frames: 0 };

        // ---- Number formats (a real minus sign)
        const minus = s => s.replace(/-/g, '−');
        const fx = (v, d) => minus((Math.abs(v) < 0.5 * Math.pow(10, -d) ? 0 : v).toFixed(d));
        const fs = (v, d) => (v > 0.5 * Math.pow(10, -d) ? '+' : '') + fx(v, d);
        const sec = t => `${(t * DT).toFixed(1)} s`;

        // ---- Controls
        const sl = {
            alpha: D.slider(root, 'demo-a9-alpha', v => v.toFixed(2), v => { P.alpha = v; schedule(); }),
            gamma: D.slider(root, 'demo-a9-gamma', v => v.toFixed(2), v => { P.gamma = v; schedule(); }),
            p: D.slider(root, 'demo-a9-p', v => v === 1 ? '1 (every trial)' : v === 0 ? '0 (never)' : v.toFixed(2), v => { P.p = v; schedule(); }),
            delay: D.slider(root, 'demo-a9-delay', v => `${v.toFixed(1)} s, D = ${Math.round(v / DT)}`, v => { P.D = Math.round(v / DT); schedule(); }),
            lambda: D.slider(root, 'demo-a9-lambda', v => v === 0 ? '0 (TD(0))' : v.toFixed(2), v => { P.lambda = v; schedule(); }),
            n: D.slider(root, 'demo-a9-n', v => v.toLocaleString('en-US'), v => { P.n = v; fitShown(); schedule(); }),
            shown: D.slider(root, 'demo-a9-shown', v => `trial ${v}`, v => { P.shown = v; stopPlay(); announceTrial = true; schedule(false, true); }),
        };
        const scaleSeg = D.seg($('#demo-a9-scale'), v => { P.scale = v; schedule(false, true); D.say(root, v === 'clip' ? `Color scale clipped at plus or minus ${CLIP}.` : 'Color scale set to the largest error in the run.'); });
        const signalSeg = D.seg($('#demo-a9-signal'), v => { P.signal = v; schedule(); });
        $('#demo-a9-new').addEventListener('click', () => {
            P.seed++;
            if (P.p === 1 || P.p === 0) { schedule(false); D.say(root, `With the reward ${P.p === 1 ? 'on every trial' : 'never given'} every run is the same, so new trials change nothing. Lower the reward probability first.`); }
            else schedule();
        });
        P.alpha = sl.alpha.value; P.gamma = sl.gamma.value; P.p = sl.p.value; P.D = Math.round(sl.delay.value / DT);
        P.lambda = sl.lambda.value; P.n = sl.n.value; P.shown = sl.shown.value;
        P.scale = scaleSeg.value || 'clip'; P.signal = signalSeg.value || 'td';
        function fitShown() {
            sl.shown.input.max = String(P.n);
            if (P.shown > P.n) { P.shown = P.n; }
            sl.shown.set(P.shown);
        }
        fitShown();

        // ---- One run of the model
        let sim = null;
        function simulate() {
            const t0 = performance.now();
            const { alpha, gamma, p, lambda, n } = P, Dst = P.D, RS = CUE + Dst;
            const rand = D.rng(P.seed * 2654435761 + 17);
            const delta = new Float32Array(n * T), rewarded = new Uint8Array(n);
            const w = new Float64Array(K), e = new Float64Array(K);
            const gl = gamma * lambda;
            for (let i = 0; i < n; i++) {
                const rw = p >= 1 ? 1 : p <= 0 ? 0 : (rand() < p ? 1 : 0);
                rewarded[i] = rw;
                let vPrev = 0;
                if (lambda > 0) e.fill(0);
                const off = i * T;
                for (let t = 0; t < T; t++) {
                    const V = t >= CUE ? w[t - CUE] : 0;
                    const r = (rw && t === RS) ? R_SIZE : 0;
                    const d = r + gamma * V - vPrev;
                    delta[off + t] = d;
                    const kPrev = t - 1 - CUE;                // the feature that was on at step t - 1
                    if (lambda > 0) {
                        for (let k = 0; k < K; k++) e[k] *= gl;
                        if (kPrev >= 0) e[kPrev] += 1;
                        const ad = alpha * d;
                        if (ad !== 0) for (let k = 0; k < K; k++) w[k] += ad * e[k];
                    } else if (kPrev >= 0) w[kPrev] += alpha * d;
                    vPrev = V;
                }
            }
            // Probe trials on the final weights, no learning.
            const probe = rw => {
                const row = new Float32Array(T);
                let vPrev = 0;
                for (let t = 0; t < T; t++) {
                    const V = t >= CUE ? w[t - CUE] : 0;
                    row[t] = ((rw && t === RS) ? R_SIZE : 0) + gamma * V - vPrev;
                    vPrev = V;
                }
                return row;
            };
            sim = { p: { ...P }, RS, n, delta, rewarded, w, probe: { yes: probe(1), no: probe(0) } };
            analyze();
            stats.simMs = performance.now() - t0;
        }

        const shownVal = d => (P.signal === 'scaled' && d < 0) ? d * NEG_SCALE : d;

        // Summaries a student would compute from the trials by steps array.
        function analyze() {
            const s = sim, n = s.n, RS = s.RS, d = s.delta, p = s.p;
            const final = Math.pow(p.gamma, p.D) * p.p * R_SIZE;
            let half = 0, ninety = 0;
            if (final > 0) for (let i = 0; i < n; i++) {
                const c = d[i * T + CUE];
                if (!half && c >= 0.5 * final) half = i + 1;
                if (!ninety && c >= 0.9 * final) { ninety = i + 1; break; }
            }
            // Late trials: the last quarter of the run.
            const from = n - Math.max(1, Math.floor(n / 4));
            const late = { yes: new Float64Array(T), no: new Float64Array(T), nYes: 0, nNo: 0, from };
            const rawLate = { yes: [0, 0], no: [0, 0] };            // [cue, reward] means of the true error
            let cs = 0, cq = 0;
            for (let i = from; i < n; i++) {
                const k = s.rewarded[i] ? 'yes' : 'no', row = late[k];
                for (let t = 0; t < T; t++) row[t] += shownVal(d[i * T + t]);
                late[k === 'yes' ? 'nYes' : 'nNo']++;
                rawLate[k][0] += d[i * T + CUE]; rawLate[k][1] += d[i * T + RS];
                cs += d[i * T + CUE]; cq += d[i * T + CUE] ** 2;
            }
            for (const k of ['yes', 'no']) {
                const m = late[k === 'yes' ? 'nYes' : 'nNo'];
                if (m) { for (let t = 0; t < T; t++) late[k][t] /= m; rawLate[k][0] /= m; rawLate[k][1] /= m; }
            }
            const nl = n - from, cueMean = cs / nl, cueSD = Math.sqrt(Math.max(0, cq / nl - cueMean * cueMean));
            let maxAbs = 0;
            for (let i = 0; i < d.length; i++) { const a = Math.abs(shownVal(d[i])); if (a > maxAbs) maxAbs = a; }
            s.a = { final, half, ninety, late, rawLate, cueMean, cueSD, maxAbs: Math.max(maxAbs, 1e-6) };
        }

        // ---- Scheduling: one recompute per animation frame at most.
        let raf = 0, dirty = true, announce = false, announceTrial = false;
        function schedule(user = true, redrawOnly = false) {
            if (!redrawOnly) dirty = true;
            if (user) announce = true;
            if (!raf) raf = requestAnimationFrame(frame);
        }
        function frame() {
            raf = 0;
            const t0 = performance.now();
            if (dirty) { simulate(); dirty = false; }
            const td = performance.now();
            drawAll();
            stats.drawMs = performance.now() - td;
            const text = summary();
            readout.textContent = text;
            if (announce) { announce = false; announceTrial = false; D.say(root, text); }
            else if (announceTrial) { announceTrial = false; D.say(root, trialText()); }
            stats.frameMs = performance.now() - t0;
            stats.frames++;
        }
        D.onChange(() => { heatImg = null; if (sim) drawAll(); });

        // ---- Play: sweep the trial shown from 1 to the end, so the error can be
        // watched walking back from the reward to the cue. Runs on
        // requestAnimationFrame, stops off screen or in a hidden tab, and is
        // hidden when the reader asks for less motion.
        let playing = false, playRaf = 0, playLast = 0, playPos = 1, visible = true;
        function setPlaying(on) {
            playing = on;
            playBtn.textContent = on ? 'Pause' : 'Play';
            if (on) {
                if (P.shown >= P.n) { P.shown = 1; sl.shown.set(1); }
                playPos = P.shown; playLast = 0; kickPlay();
            }
        }
        function stopPlay() { if (playing) setPlaying(false); }
        const canPlay = () => playing && visible && !document.hidden && !D.reduceMotion;
        function kickPlay() { if (!playRaf && canPlay()) playRaf = requestAnimationFrame(playFrame); }
        function playFrame(now) {
            playRaf = 0;
            if (!canPlay()) { playLast = 0; return; }
            const rate = Math.max(25, P.n / 10);                     // trials per second
            if (playLast) playPos += Math.min(0.1, (now - playLast) / 1000) * rate;
            playLast = now;
            const v = Math.min(P.n, Math.max(1, Math.floor(playPos)));
            if (v !== P.shown) { P.shown = v; sl.shown.set(v); schedule(false, true); }
            if (v >= P.n) { setPlaying(false); D.say(root, summary()); return; }
            playRaf = requestAnimationFrame(playFrame);
        }
        playBtn.addEventListener('click', () => setPlaying(!playing));
        const syncMotion = () => { playBtn.hidden = D.reduceMotion; if (D.reduceMotion) stopPlay(); };
        D.onChange(syncMotion);
        syncMotion();
        if ('IntersectionObserver' in window) {
            new IntersectionObserver(es => { visible = es[es.length - 1].isIntersecting; kickPlay(); }).observe(root);
        }
        document.addEventListener('visibilitychange', kickPlay);

        // ---- Text
        function summary() {
            const s = sim, a = s.a, p = s.p, d = s.delta, RS = s.RS;
            const g = `${p.gamma.toFixed(2)}^${p.D}`;
            let text = '';
            if (p.p === 0) {
                text += `No reward is ever given, so there is nothing to predict: the error stays 0 everywhere. `;
            } else {
                const first = d[RS];
                text += `Trial 1: ${s.rewarded[0] ? `error ${fx(first, 2)} at the reward (${sec(RS)}), 0 elsewhere` : 'no reward, so no error anywhere'}. `;
                text += `The cue error is predicted to settle at γ^D p = ${g} × ${p.p.toFixed(2)} = ${a.final.toFixed(2)}`;
                if (a.half) text += `; it first reaches half of that on trial ${a.half}${a.ninety ? ` and 90% on trial ${a.ninety}` : ', but not 90% within the run'}. `;
                else text += `, but it does not reach half of that within ${s.n} trials. `;
                text += `Over the last ${s.n - a.late.from} trials the cue error is ${fx(a.cueMean, 2)} on average (trial to trial standard deviation ${a.cueSD.toFixed(3)}). `;
                const L = a.late, R = a.rawLate;
                if (L.nYes && L.nNo) text += `At the reward time the error is ${fs(R.yes[1], 2)} on rewarded trials (predicted 1 − p = ${fx(1 - p.p, 2)}) and ${fs(R.no[1], 2)} when the reward is left out (predicted −p = ${fx(-p.p, 2)}). `;
                else text += `After training the error at the reward is ${fs(s.probe.yes[RS], 2)}, and leaving the reward out on a probe trial gives ${fs(s.probe.no[RS], 2)} at ${sec(RS)}. `;
            }
            text += trialText();
            if (p.signal === 'scaled' && p.p > 0 && p.p < 1) {
                const L = sim.a.late, all = t => (L.yes[t] * L.nYes + L.no[t] * L.nNo) / (L.nYes + L.nNo);
                const mid = CUE + Math.round(p.D / 2);
                text += ` With negative errors scaled by 1/6, the late average just before the reward is ${fs(all(RS - 1), 3)}, against ${fs(all(mid), 3)} halfway through the delay.`;
            }
            return text;
        }

        function trialText() {
            const d = sim.delta, RS = sim.RS, row = P.shown - 1;
            let pk = CUE, pv = -Infinity;
            for (let t = CUE; t < T; t++) { const v = d[row * T + t]; if (v > pv) { pv = v; pk = t; } }
            return `Trial ${P.shown}: largest error ${fx(pv, 2)} at ${sec(pk)}${pk === CUE ? ' (the cue)' : pk === RS ? ' (the reward)' : ''}.`;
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
                ctx.strokeStyle = it.color; ctx.lineWidth = it.lw || 1.6; ctx.globalAlpha = it.alpha || 1;
                ctx.setLineDash(it.dash || []);
                ctx.beginPath(); ctx.moveTo(cx, my); ctx.lineTo(cx + 18, my); ctx.stroke();
                ctx.restore();
                ctx.fillStyle = c.muted; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                ctx.fillText(it.text, cx + 22, my);
                cx += w;
            }
            return cy + lh - y;
        }
        // Colors as RGB, through the canvas's own color parser.
        const probeCtx = document.createElement('canvas').getContext('2d');
        function rgb(col) {
            probeCtx.fillStyle = '#000'; probeCtx.fillStyle = col;
            const v = probeCtx.fillStyle;
            if (v[0] === '#') return [1, 3, 5].map(i => parseInt(v.slice(i, i + 2), 16));
            const m = v.match(/[\d.]+/g) || [0, 0, 0];
            return [+m[0], +m[1], +m[2]];
        }
        const timeTicks = narrow => narrow ? [0, 1, 2, 3] : [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5];
        const tfmt = v => (Number.isInteger(v) ? String(v) : v.toFixed(1));
        function niceStep(span, fit) {
            for (const v of [0.05, 0.1, 0.2, 0.5, 1, 2]) if (span / v <= fit) return v;
            return 5;
        }
        // cue and reward markers inside a box mapped by A
        function markers(ctx, c, A, box, RS, labels) {
            ctx.save();
            ctx.lineWidth = 1.2; ctx.setLineDash([2, 3]);
            for (const [t, col] of [[CUE, c.ink], [RS, c.ink]]) {
                const x = Math.round(A.x(t * DT)) + 0.5;
                ctx.strokeStyle = col; ctx.globalAlpha = 0.6;
                ctx.beginPath(); ctx.moveTo(x, box.y); ctx.lineTo(x, box.y + box.h); ctx.stroke();
            }
            ctx.restore();
            if (labels) {
                ctx.fillStyle = c.ink; ctx.font = c.font; ctx.textBaseline = 'bottom';
                const xc = A.x(CUE * DT), xr = A.x(RS * DT);
                const close = xr - xc < 50;
                ctx.textAlign = close ? 'right' : 'center'; ctx.fillText('cue', close ? xc - 2 : xc, box.y - 2);
                ctx.textAlign = close ? 'left' : 'center'; ctx.fillText('reward', close ? xr + 2 : xr, box.y - 2);
            }
        }

        function drawAll() { drawHeat(); drawPlots(); }

        // ---- Top: the heat map of the whole run, trial down, time across
        let heatImg = null, heatKey = '';
        // Clipped: color grows as the square root, to lift the faint middle of the
        // walk. Full: linear and scaled to the largest error, as a default plot is.
        const curve = u => P.scale === 'clip' ? Math.sqrt(u) : u;
        function heatImage(c, lim) {
            const key = `${P.signal}|${P.scale}|${lim}|${sim.n}|${sim.p.seed}|${sim.p.alpha}|${sim.p.gamma}|${sim.p.p}|${sim.p.D}|${sim.p.lambda}`;
            if (heatImg && heatKey === key && heatImg.sim === sim) return heatImg.cv;
            const n = sim.n, off = document.createElement('canvas');
            off.width = T; off.height = n;
            const ictx = off.getContext('2d'), img = ictx.createImageData(T, n), px = img.data;
            const z = rgb(c.surface), pos = rgb(c.accent), neg = rgb(c.second);
            for (let i = 0; i < n * T; i++) {
                const v = shownVal(sim.delta[i]) / lim, u = Math.min(1, Math.abs(v)), col = v >= 0 ? pos : neg;
                const f = curve(u);
                px[4 * i] = z[0] + (col[0] - z[0]) * f;
                px[4 * i + 1] = z[1] + (col[1] - z[1]) * f;
                px[4 * i + 2] = z[2] + (col[2] - z[2]) * f;
                px[4 * i + 3] = 255;
            }
            ictx.putImageData(img, 0, 0);
            heatImg = { cv: off, sim }; heatKey = key;
            return off;
        }
        function drawHeat() {
            const { ctx, w, h } = cv.heat, c = D.colors(), s = sim, n = s.n;
            ctx.clearRect(0, 0, w, h);
            const x0 = 48, x1 = w - 10;
            const lim = P.scale === 'clip' ? CLIP : s.a.maxAbs;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(w < 420 ? 'Error δ on every trial' : 'The error δ on every trial (trial down, time in the trial across)', x0, 8);
            // color bar
            const cbLabel = P.scale === 'clip' ? 'δ, clipped' : 'δ, full scale';
            ctx.font = c.font;
            const cbW = Math.min(160, (x1 - x0) * 0.45), cbX = x1 - cbW - 14, cbY = 22, cbH = 9;
            const grad = ctx.createLinearGradient(cbX, 0, cbX + cbW, 0);
            const z = rgb(c.surface), pos = rgb(c.accent), neg = rgb(c.second);
            for (let i = 0; i <= 20; i++) {
                const v = -1 + i / 10, u = curve(Math.abs(v)), col = v >= 0 ? pos : neg;
                grad.addColorStop(i / 20, `rgb(${[0, 1, 2].map(j => Math.round(z[j] + (col[j] - z[j]) * u)).join(',')})`);
            }
            ctx.fillStyle = grad; ctx.fillRect(cbX, cbY, cbW, cbH);
            ctx.strokeStyle = c.line; ctx.strokeRect(cbX + 0.5, cbY + 0.5, cbW - 1, cbH - 1);
            ctx.fillStyle = c.muted; ctx.textBaseline = 'top';
            const lf = lim < 0.995 ? lim.toFixed(2) : lim.toFixed(lim < 9.95 ? 1 : 0);
            ctx.textAlign = 'center';
            ctx.fillText(minus('-' + lf), cbX, cbY + cbH + 3); ctx.fillText('0', cbX + cbW / 2, cbY + cbH + 3); ctx.fillText('+' + lf, cbX + cbW, cbY + cbH + 3);
            ctx.textAlign = 'right'; ctx.textBaseline = 'middle';
            ctx.fillText(cbLabel, cbX - 16, cbY + cbH / 2);

            const box = { x: x0, y: 64, w: x1 - x0, h: h - 64 - 34 };
            const A = D.axes(ctx, box, {
                xmin: -DT / 2, xmax: (T - 0.5) * DT, ymin: n + 0.5, ymax: 0.5,
                xticks: timeTicks(box.w < 360), xfmt: tfmt,
                yticks: [], grid: false,
            });
            const img = heatImage(c, lim);
            ctx.save();
            ctx.imageSmoothingEnabled = false;
            ctx.drawImage(img, 0, 0, T, n, box.x + 1, box.y, box.w - 1, box.h);
            ctx.restore();
            // y ticks by hand: trial numbers, with the trial shown marked
            const yt = [1];
            const st = niceStepInt(n, Math.max(3, Math.floor(box.h / 34)));
            for (let v = st; v <= n; v += st) yt.push(v);
            ctx.font = c.font; ctx.fillStyle = c.muted; ctx.strokeStyle = c.line; ctx.textAlign = 'right'; ctx.textBaseline = 'middle';
            for (const v of yt) {
                const y = Math.round(A.y(v)) + 0.5;
                if (yt.length > 1 && v !== 1 && Math.abs(A.y(v) - A.y(1)) < 12) continue;
                ctx.beginPath(); ctx.moveTo(box.x - 4, y); ctx.lineTo(box.x, y); ctx.stroke();
                ctx.fillText(String(v), box.x - 6, y);
            }
            ylabel(ctx, c, 'trial', 10, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('time in the trial (s)', box.x + box.w / 2, h - 1);
            markers(ctx, c, A, box, s.RS, true);
            // the trial shown
            const ys = A.y(P.shown);
            ctx.strokeStyle = c.ink; ctx.lineWidth = 1; ctx.globalAlpha = 0.7;
            ctx.beginPath(); ctx.moveTo(box.x, Math.round(ys) + 0.5); ctx.lineTo(box.x + box.w, Math.round(ys) + 0.5); ctx.stroke();
            ctx.globalAlpha = 1;
            ctx.fillStyle = c.ink;
            ctx.beginPath(); ctx.moveTo(box.x + box.w + 1, ys); ctx.lineTo(box.x + box.w + 8, ys - 5); ctx.lineTo(box.x + box.w + 8, ys + 5); ctx.closePath(); ctx.fill();
        }
        function niceStepInt(span, fit) {
            for (const v of [10, 20, 25, 50, 100, 200, 250, 500]) if (span / v <= fit) return v;
            return 1000;
        }

        // ---- Bottom: single trials, and the error at the cue and the reward against trial
        function drawPlots() {
            const { ctx, w, h } = cv.plots, c = D.colors();
            ctx.clearRect(0, 0, w, h);
            const stacked = w < 560, gap = stacked ? 24 : 30, t = 4;
            if (stacked) {
                const hh = (h - t - gap) / 2;
                drawTrials(ctx, c, { x: 0, y: t, w, h: hh });
                drawCurves(ctx, c, { x: 0, y: t + hh + gap, w, h: hh });
            } else {
                const ww = (w - gap) / 2;
                drawTrials(ctx, c, { x: 0, y: t, w: ww, h: h - t });
                drawCurves(ctx, c, { x: ww + gap, y: t, w: ww, h: h - t });
            }
        }
        function yRange(lo, hi, boxH) {
            lo = Math.min(0, lo); hi = Math.max(0, hi);
            const span = (hi - lo) || 1, pad = span * 0.08;
            const st = niceStep(span + 2 * pad, Math.max(3, Math.floor(boxH / 26)));
            const ymin = Math.floor((lo - pad) / st) * st, ymax = Math.ceil((hi + pad) / st) * st;
            const ticks = []; for (let v = ymin; v <= ymax + 1e-9; v += st) ticks.push(+v.toFixed(3));
            return { ymin, ymax, ticks, st };
        }

        function drawTrials(ctx, c, r) {
            const s = sim, a = s.a, L = a.late, x0 = r.x + 48, x1 = r.x + r.w - 8;
            // The ramp test of Niv, Duff and Dayan (2005): with negatives scaled and
            // both kinds of trial present, show the average over all late trials,
            // on its own scale, since the ramp is a few hundredths high.
            const ramp = P.signal === 'scaled' && L.nYes > 0 && L.nNo > 0;
            cv.plots.el.setAttribute('aria-label', (ramp
                ? 'Two plots. Left: the TD error with negative values scaled by 1/6, averaged over all the late trials, against time in the trial.'
                : 'Two plots. Left: the TD error against time in the trial for trial 1, the trial shown, and the average of the late trials with and without the reward.')
                + ' Right: the error at the cue and at the reward time against trial number, with a dashed line at the predicted final cue error');
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(ramp ? 'Late average of δ, negatives × 1/6 (ramp test)' : 'δ against time, single trials and late averages', x0, r.y + 8);
            const row = i => { const o = new Float64Array(T); for (let t = 0; t < T; t++) o[t] = shownVal(s.delta[i * T + t]); return o; };
            const pr = arr => Float64Array.from(arr, shownVal);
            const nl = s.n - L.from;
            let series = [
                { y: row(0), color: c.third, lw: 1.4, text: 'trial 1' },
                { y: row(P.shown - 1), color: c.accent, lw: 2.4, text: `trial ${P.shown}`, top: true },
            ];
            if (ramp) {
                const all = new Float64Array(T);
                for (let t = 0; t < T; t++) all[t] = (L.yes[t] * L.nYes + L.no[t] * L.nNo) / (L.nYes + L.nNo);
                series = [{ y: all, color: c.ink, lw: 2.2, text: `last ${nl} trials, rewarded or not` }];
            } else if (L.nYes) series.push({ y: L.yes, color: c.ink, lw: 1.6, text: L.nNo ? `last ${nl}, rewarded (${L.nYes})` : `last ${nl} trials` });
            else series.push({ y: pr(s.probe.yes), color: c.ink, lw: 1.6, text: 'probe, rewarded' });
            if (!ramp && s.p.p > 0) {
                if (L.nNo) series.push({ y: L.no, color: c.second, lw: 1.6, dash: [5, 3], text: L.nYes ? `last ${nl}, left out (${L.nNo})` : `last ${nl} trials` });
                else series.push({ y: pr(s.probe.no), color: c.second, lw: 1.6, dash: [5, 3], text: 'probe, reward left out' });
            }
            const lh = legend(ctx, c, series, x0, r.y + 18, x1 - x0);
            const box = { x: x0, y: r.y + 18 + lh + 16, w: x1 - x0, h: 0 };
            box.h = r.y + r.h - 34 - box.y;
            let lo = 0, hi = 0;
            for (const sr of series) for (let t = 0; t < T; t++) { lo = Math.min(lo, sr.y[t]); hi = Math.max(hi, sr.y[t]); }
            const yr = yRange(lo, Math.max(hi, ramp ? 0.05 : 0.1), box.h);
            const A = D.axes(ctx, box, {
                xmin: -DT / 2, xmax: (T - 0.5) * DT, ymin: yr.ymin, ymax: yr.ymax, grid: true,
                xticks: timeTicks(box.w < 360), yticks: yr.ticks, xfmt: tfmt, yfmt: v => fx(v, yr.st < 0.1 ? 2 : 1),
            });
            ylabel(ctx, c, P.signal === 'scaled' ? 'δ, negatives × 1/6' : 'TD error δ', r.x + 10, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('time in the trial (s)', box.x + box.w / 2, r.y + r.h - 1);
            markers(ctx, c, A, box, s.RS, true);
            ctx.strokeStyle = c.muted; ctx.lineWidth = 1;
            ctx.beginPath(); ctx.moveTo(box.x, Math.round(A.y(0)) + 0.5); ctx.lineTo(box.x + box.w, Math.round(A.y(0)) + 0.5); ctx.stroke();
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y - 2, box.w, box.h + 4); ctx.clip();
            ctx.lineJoin = 'round';
            for (const sr of [...series.filter(x => !x.top), ...series.filter(x => x.top)]) {
                ctx.strokeStyle = sr.color; ctx.lineWidth = sr.lw; ctx.setLineDash(sr.dash || []);
                ctx.beginPath();
                for (let t = 0; t < T; t++) { const x = A.x(t * DT), y = A.y(sr.y[t]); if (t) ctx.lineTo(x, y); else ctx.moveTo(x, y); }
                ctx.stroke();
            }
            ctx.restore();
        }

        function drawCurves(ctx, c, r) {
            const s = sim, a = s.a, n = s.n, x0 = r.x + 48, x1 = r.x + r.w - 16;
            ctx.font = c.font; ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText('δ at the cue and at the reward time, by trial', x0, r.y + 8);
            const items = [
                { color: c.accent, lw: 2, text: `at the cue (${sec(CUE)})` },
                { color: c.second, lw: 1.4, text: `at the reward time (${sec(s.RS)})` },
                { color: c.muted, lw: 1.2, dash: [4, 3], text: `γ^D p = ${a.final.toFixed(2)}` },
            ];
            const lh = legend(ctx, c, items, x0, r.y + 18, x1 - x0);
            const box = { x: x0, y: r.y + 18 + lh + 16, w: x1 - x0, h: 0 };
            box.h = r.y + r.h - 34 - box.y;
            const cue = new Float64Array(n), rew = new Float64Array(n);
            let lo = 0, hi = a.final;
            for (let i = 0; i < n; i++) {
                cue[i] = shownVal(s.delta[i * T + CUE]); rew[i] = shownVal(s.delta[i * T + s.RS]);
                lo = Math.min(lo, cue[i], rew[i]); hi = Math.max(hi, cue[i], rew[i]);
            }
            const yr = yRange(lo, Math.max(hi, 0.1), box.h);
            const st = niceStepInt(n, Math.max(2, Math.floor(box.w / 60)));
            const xt = [1]; for (let v = st; v <= n; v += st) xt.push(v);
            if (xt.length > 1 && A0(xt[1], n, box) < 18) xt.splice(1, 1);
            const A = D.axes(ctx, box, {
                xmin: 0.5, xmax: n + 0.5, ymin: yr.ymin, ymax: yr.ymax, grid: true,
                xticks: xt, yticks: yr.ticks, yfmt: v => fx(v, yr.st < 0.1 ? 2 : 1),
            });
            ylabel(ctx, c, P.signal === 'scaled' ? 'δ, negatives × 1/6' : 'TD error δ', r.x + 10, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('trial', box.x + box.w / 2, r.y + r.h - 1);
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x + 1, box.y - 2, box.w, box.h + 4); ctx.clip();
            // the trial shown
            ctx.fillStyle = c.soft; const xs = A.x(P.shown);
            ctx.fillRect(xs - 3, box.y, 6, box.h);
            ctx.strokeStyle = c.ink; ctx.globalAlpha = 0.6; ctx.beginPath(); ctx.moveTo(Math.round(xs) + 0.5, box.y); ctx.lineTo(Math.round(xs) + 0.5, box.y + box.h); ctx.stroke(); ctx.globalAlpha = 1;
            // predicted final cue error
            ctx.strokeStyle = c.muted; ctx.lineWidth = 1.2; ctx.setLineDash([4, 3]);
            ctx.beginPath(); ctx.moveTo(box.x, A.y(a.final)); ctx.lineTo(box.x + box.w, A.y(a.final)); ctx.stroke();
            ctx.setLineDash([]);
            const line = (arr, col, lw, alpha) => {
                ctx.strokeStyle = col; ctx.lineWidth = lw; ctx.globalAlpha = alpha;
                ctx.beginPath();
                for (let i = 0; i < n; i++) { const x = A.x(i + 1), y = A.y(arr[i]); if (i) ctx.lineTo(x, y); else ctx.moveTo(x, y); }
                ctx.stroke(); ctx.globalAlpha = 1;
            };
            const noisy = s.p.p > 0 && s.p.p < 1;
            if (noisy) {
                // rewarded and unrewarded trials split the reward error in two bands: draw dots
                ctx.fillStyle = c.second; ctx.globalAlpha = 0.55;
                const rr = n > 500 ? 1.2 : 1.7;
                for (let i = 0; i < n; i++) { ctx.beginPath(); ctx.arc(A.x(i + 1), A.y(rew[i]), rr, 0, 2 * Math.PI); ctx.fill(); }
                ctx.globalAlpha = 1;
            } else line(rew, c.second, 1.4, 1);
            line(cue, c.accent, 2, 1);
            ctx.restore();
        }
        function A0(v, n, box) { return (v - 1) / n * box.w; }

        schedule(false);

        // For checking from the console or a test.
        window.demoA9 = { stats, P, get sim() { return sim; }, simulate: () => { simulate(); return sim; } };
    }
})();
