/*
 * A3 "Try it": N probabilistic synapses with a vesicle pool that runs down.
 *
 * Each of up to 200 release sites holds at most one vesicle. At every
 * presynaptic spike, event by event as in "Building it":
 *   1. an empty site refills with probability 1 - exp(-interval / tau_rec),
 *   2. a full site releases with probability p and is then empty,
 *   3. K, the number of sites that released, is recorded.
 * The train is regular or Poisson at rate r. The expected occupancy follows
 * Tsodyks and Markram: x recovers toward 1 between spikes and x -> (1 - p) x
 * at each spike, so the expected release is N p x.
 *
 * All 200 sites see the same train, so one run gives the failure fraction for
 * every N at once: a spike is a failure for the first N sites when the lowest
 * numbered site that released is N or above. After the pool settles (the
 * first 5 tau_rec, at least 2 s, are dropped), 10,000 spikes are counted,
 * spread over animation frames so the page stays responsive.
 *
 * Plain canvas, no libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a3', init);

    function init(root, D) {
        const NMAX = 200, ROWS = 40, M_TARGET = 10000, EPS = 0.01;
        const NLIST = [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 17, 20, 25, 30, 35, 40, 50, 60, 70, 80, 100, 120, 140, 160, 180, 200];
        const $ = s => root.querySelector(s);
        const readout = $('#demo-a3-readout');
        const playBtn = $('#demo-a3-play'), newBtn = $('#demo-a3-new');
        const cv = {
            train: D.canvas($('#demo-a3-train'), w => Math.round(Math.min(330, Math.max(260, w * 0.42)))),
            fail: D.canvas($('#demo-a3-fail'), w => Math.round(Math.min(300, Math.max(250, w * 0.7)))),
            need: D.canvas($('#demo-a3-need'), w => Math.round(Math.min(300, Math.max(250, w * 0.7)))),
        };

        const P = { N: 10, p: 0.5, tau: 500, rate: 5, train: 'regular', seed: 1 };
        let sim = null, job = 0, announce = false, needSim = true, sayTimer = 0, redrawTrain = true;
        const stats = { lastMs: 0, firstFrameMs: 0, frames: 0 };

        // ---- Controls
        const fmtTau = v => v === 0 ? '0 ms (no depression)' : `${v} ms`;
        D.slider(root, 'demo-a3-n', v => `${v}`, v => { P.N = v; schedule(false); });
        D.slider(root, 'demo-a3-p', v => v.toFixed(2), v => { P.p = v; schedule(true); });
        D.slider(root, 'demo-a3-tau', fmtTau, v => { P.tau = v; schedule(true); });
        D.slider(root, 'demo-a3-rate', v => `${v} Hz`, v => { P.rate = v; schedule(true); });
        P.N = +$('#demo-a3-n').value; P.p = +$('#demo-a3-p').value;
        P.tau = +$('#demo-a3-tau').value; P.rate = +$('#demo-a3-rate').value;
        const trainSeg = D.seg($('#demo-a3-trainseg'), v => { P.train = v; schedule(true); });
        P.train = trainSeg.value || 'regular';
        newBtn.addEventListener('click', () => { P.seed++; schedule(true); });

        // ---- Formulas from the page
        function xStar(train, p, tauMs, r) {
            if (tauMs <= 0) return 1;
            const tau = tauMs / 1000;
            if (train === 'poisson') return 1 / (1 + p * r * tau);
            const E = Math.exp(-1 / (r * tau));
            return (1 - E) / (1 - (1 - p) * E);
        }
        function needed(q) { // synapses for failures <= EPS when each releases with probability q
            if (q >= 1) return 1;
            if (q <= 0) return Infinity;
            return Math.max(1, Math.ceil(Math.log(EPS) / Math.log(1 - q) - 1e-9));
        }

        // ---- Simulation, advanced in pieces
        function makeSim() {
            const rand = D.rng(P.seed * 2654435761 + 12345);
            const r = P.rate, tauS = P.tau / 1000;
            const win = r < 10 ? 30 / r : 3;                          // seconds shown in the top panel
            const settle = Math.max(2, 5 * tauS);                      // seconds dropped before counting
            const nWinMax = Math.ceil(win * r * 4) + 8;
            return {
                p: P.p, tau: P.tau, rate: r, train: P.train, rand, win, settle,
                full: new Uint8Array(NMAX).fill(1),
                t: 0, tPrev: 0, j: 0, x: 1,
                // the shown window: spike times, expected occupancy, a code per site (1 released, 2 empty)
                wT: [], wX: [], wCode: new Uint8Array(nWinMax * NMAX),
                hist: new Float64Array(NMAX + 1), M: 0, released: 0,
                done: false,
            };
        }
        function nextTime(s) {
            if (s.j === 0) return 0;
            if (s.train === 'poisson') return s.t - Math.log(1 - s.rand()) / s.rate;
            return s.j / s.rate;
        }
        function advance(s, budgetMs) {
            const t0 = performance.now();
            const full = s.full, p = s.p, rand = s.rand, tauS = s.tau / 1000;
            let n = 0;
            while (!s.done) {
                const t = nextTime(s);
                const dt = t - s.t;
                const pr = s.j === 0 ? 0 : (tauS > 0 ? 1 - Math.exp(-dt / tauS) : 1);
                if (s.j > 0) s.x = 1 - (1 - s.x) * (tauS > 0 ? Math.exp(-dt / tauS) : 0);
                const inWin = t <= s.win && s.wT.length * NMAX < s.wCode.length;
                const counting = t >= s.settle;
                const base = s.wT.length * NMAX;
                let first = NMAX, k = 0;
                for (let i = 0; i < NMAX; i++) {
                    let f = full[i];
                    if (!f && rand() < pr) f = 1;
                    if (f && rand() < p) {
                        f = 0; k++;
                        if (first === NMAX) first = i;
                        if (inWin) s.wCode[base + i] = 1;
                    } else if (!f && inWin) s.wCode[base + i] = 2;
                    full[i] = f;
                }
                if (inWin) { s.wT.push(t); s.wX.push(s.x); }
                s.x *= (1 - p);
                if (counting) { s.hist[first]++; s.M++; s.released += k; }
                s.t = t; s.j++;
                if (s.M >= M_TARGET && t > s.win) s.done = true;
                if ((++n & 31) === 0 && performance.now() - t0 > budgetMs) break;
            }
        }
        // Failure fraction for every N from the histogram of the first site to release.
        function failures(s) {
            const f = new Float64Array(NMAX + 1);
            let c = 0;
            for (let n = NMAX; n >= 0; n--) { c += s.hist[n]; f[n] = s.M ? c / s.M : NaN; }
            return f;
        }

        // ---- Scheduling: slider input coalesced to one recompute per frame,
        // then the count continues over the following frames.
        let raf = 0;
        function schedule(resim) {
            needSim = needSim || resim;
            redrawTrain = true;
            announce = true;
            clearTimeout(sayTimer); // a drag is announced once, after it settles
            if (!raf) raf = requestAnimationFrame(step);
        }
        function step() {
            raf = 0;
            const t0 = performance.now();
            let first = false;
            if (needSim) { sim = makeSim(); needSim = false; first = true; job++; }
            if (!sim.done) advance(sim, first ? 10 : 6);
            // The shown window is finished once the run passes it, so later
            // frames of the count only redraw the two failure plots.
            if (first || redrawTrain || !sim.winDrawn) { drawAll(); redrawTrain = false; sim.winDrawn = sim.t > sim.win; }
            else { drawFail(); drawNeed(); readout.textContent = summary(false); }
            const ms = performance.now() - t0;
            stats.lastMs = ms; stats.frames++;
            if (first) stats.firstFrameMs = ms;
            if (!sim.done) raf = requestAnimationFrame(step);
            else if (announce) {
                announce = false;
                clearTimeout(sayTimer);
                sayTimer = setTimeout(() => D.say(root, summary(true)), 400);
            }
        }

        // ---- Playback of the window in real time
        let playing = false, upto = Infinity, lastNow = 0, playRaf = 0, visible = true;
        function setPlaying(on) {
            playing = on;
            playBtn.textContent = on ? 'Stop' : 'Play the train';
            if (on) { upto = 0; lastNow = 0; kick(); }
            else { upto = Infinity; cancelAnimationFrame(playRaf); playRaf = 0; drawTrain(); }
        }
        function kick() { if (playing && visible && !document.hidden && !playRaf) { lastNow = 0; playRaf = requestAnimationFrame(play); } }
        function play(now) {
            playRaf = 0;
            if (!playing || !visible || document.hidden) return;
            if (lastNow) upto += Math.min(0.1, (now - lastNow) / 1000);
            lastNow = now;
            if (sim && upto >= sim.win) { setPlaying(false); return; }
            drawTrain();
            playRaf = requestAnimationFrame(play);
        }
        playBtn.addEventListener('click', () => setPlaying(!playing));
        const syncMotion = () => { playBtn.hidden = D.reduceMotion; if (D.reduceMotion && playing) setPlaying(false); };
        syncMotion();
        D.onChange(syncMotion);
        if ('IntersectionObserver' in window) new IntersectionObserver(es => { visible = es[0].isIntersecting; kick(); }).observe(root);
        document.addEventListener('visibilitychange', kick);

        // ---- Drawing helpers
        const pct = f => {
            if (!isFinite(f)) return 'n/a';
            const v = f * 100;
            if (v === 0) return '0%';
            if (v < 0.001) return 'under 0.001%';
            if (v >= 10) return v.toFixed(0) + '%';
            if (v >= 1) return v.toFixed(1) + '%';
            if (v >= 0.1) return v.toFixed(2) + '%';
            return v.toPrecision(1) + '%';
        };
        function niceStep(span, target) {
            const raw = span / Math.max(1, target), mag = Math.pow(10, Math.floor(Math.log10(raw)));
            for (const m of [1, 2, 2.5, 5, 10]) if (m * mag >= raw) return m * mag;
            return 10 * mag;
        }
        function ylabel(ctx, c, text, x, yMid) {
            ctx.save(); ctx.translate(x, yMid); ctx.rotate(-Math.PI / 2);
            ctx.fillStyle = c.muted; ctx.font = c.font; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
            ctx.fillText(text, 0, 0); ctx.restore();
        }
        // Legend items laid out left to right, wrapping. kind: 'line', 'dash', 'dot', 'ring', 'tick', 'band'.
        function legend(ctx, c, items, x, y, maxW, draw) {
            ctx.font = c.font;
            let cx = x, cy = y;
            const lh = 15;
            for (const it of items) {
                const w = 18 + ctx.measureText(it.text).width + 12;
                if (cx > x && cx + w - 12 > x + maxW) { cx = x; cy += lh; }
                if (draw) {
                    const my = cy + 6;
                    ctx.save();
                    ctx.strokeStyle = it.color; ctx.fillStyle = it.color; ctx.lineWidth = it.lw || 1.6;
                    if (it.kind === 'line' || it.kind === 'dash' || it.kind === 'dot') {
                        ctx.setLineDash(it.kind === 'dash' ? [5, 3] : it.kind === 'dot' ? [2, 3] : []);
                        ctx.beginPath(); ctx.moveTo(cx, my); ctx.lineTo(cx + 14, my); ctx.stroke();
                    } else if (it.kind === 'ring') {
                        ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(cx + 7, my, 3, 0, 2 * Math.PI); ctx.stroke();
                    } else if (it.kind === 'tick') {
                        ctx.beginPath(); ctx.moveTo(cx + 7, my - 5); ctx.lineTo(cx + 7, my + 5); ctx.stroke();
                    } else if (it.kind === 'pt') {
                        ctx.beginPath(); ctx.arc(cx + 7, my, 2.6, 0, 2 * Math.PI); ctx.fill();
                        ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(cx + 7, my - 5); ctx.lineTo(cx + 7, my + 5); ctx.stroke();
                    } else if (it.kind === 'band') {
                        ctx.globalAlpha = it.alpha || 0.6; ctx.fillRect(cx, my - 5, 14, 10);
                    } else if (it.kind === 'small') {
                        ctx.beginPath(); ctx.arc(cx + 7, my, 1.5, 0, 2 * Math.PI); ctx.fill();
                    }
                    ctx.restore();
                    ctx.fillStyle = c.muted; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
                    ctx.fillText(it.text, cx + 18, my);
                }
                cx += w;
            }
            return cy + lh - y;
        }

        // ---- Top panel: releases per synapse, and K per spike, over the first seconds
        function drawTrain() {
            const { ctx, w, h } = cv.train, c = D.colors(), s = sim;
            ctx.clearRect(0, 0, w, h);
            if (!s) return;
            const N = P.N, rows = Math.min(N, ROWS);
            const L = 46, R = 10, x0 = L, x1 = w - R;
            ctx.font = c.font;
            // titles and legend
            const titleR = N > ROWS ? `Releases, first ${ROWS} of ${N} synapses` : `Releases, one row per synapse`;
            const legR = [{ kind: 'tick', color: c.ink, text: 'released' }, { kind: 'small', color: c.muted, text: 'site empty' }];
            const legK = [{ kind: 'tick', color: c.ink, text: 'K' }, { kind: 'ring', color: c.accent, text: 'failure (K = 0)' }, { kind: 'line', color: c.second, text: 'expected N p x' }];
            const legW = x1 - x0;
            const legWidth = items => { let t = 0; for (const it of items) t += 18 + ctx.measureText(it.text).width + 12; return t - 12; };
            const lwR = legWidth(legR);
            const oneLineR = ctx.measureText(titleR).width + 16 + lwR <= legW;
            const topR = 4, rasterTop = topR + (oneLineR ? 16 : 32);
            const bottom = h - 34;
            const kTitleH = legend(ctx, c, legK, x0, 0, legW, false) + 4;
            const rasterH = Math.round((bottom - rasterTop - kTitleH - 10) * 0.5);
            const rasterBot = rasterTop + rasterH;
            const kTop = rasterBot + 10 + kTitleH, kBot = bottom;

            ctx.fillStyle = c.ink; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText(titleR, x0, topR + 6);
            if (oneLineR) legend(ctx, c, legR, x1 - lwR, topR, lwR + 1, true);
            else legend(ctx, c, legR, x0, topR + 16, legW, true);
            legend(ctx, c, legK, x0, rasterBot + 8, legW, true);

            const X = t => x0 + (x1 - x0) * t / s.win;
            const nShow = s.wT.length;
            const lim = Math.min(upto, s.win);

            // raster
            const rowH = rasterH / rows;
            ctx.fillStyle = c.soft; ctx.fillRect(x0, rasterTop, x1 - x0, rasterH);
            const tickW = Math.max(1, Math.min(2, (x1 - x0) / Math.max(1, nShow) * 0.6));
            ctx.strokeStyle = c.ink; ctx.lineWidth = tickW;
            ctx.beginPath();
            for (let j = 0; j < nShow; j++) {
                if (s.wT[j] > lim) break;
                const x = Math.round(X(s.wT[j])) + 0.5, base = j * NMAX;
                for (let i = 0; i < rows; i++) if (s.wCode[base + i] === 1) {
                    const y = rasterTop + i * rowH;
                    ctx.moveTo(x, y + rowH * 0.1); ctx.lineTo(x, y + rowH * 0.9);
                }
            }
            ctx.stroke();
            ctx.fillStyle = c.muted;
            const dotR = Math.max(0.8, Math.min(1.6, rowH * 0.22));
            ctx.beginPath();
            for (let j = 0; j < nShow; j++) {
                if (s.wT[j] > lim) break;
                const x = Math.round(X(s.wT[j])) + 0.5, base = j * NMAX;
                for (let i = 0; i < rows; i++) if (s.wCode[base + i] === 2) {
                    const y = rasterTop + (i + 0.5) * rowH;
                    ctx.rect(x - dotR, y - dotR, 2 * dotR, 2 * dotR);
                }
            }
            ctx.fill();
            ctx.lineWidth = 1;
            ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = 'middle'; ctx.font = c.font;
            ctx.fillText('1', x0 - 5, rasterTop + Math.min(rowH, 14) / 2 + 1);
            if (rows > 1) ctx.fillText(String(rows), x0 - 5, rasterBot - Math.min(rowH, 14) / 2);
            ylabel(ctx, c, 'synapse', 10, (rasterTop + rasterBot) / 2);

            // K per spike with the expected curve
            let kmax = 0;
            for (let j = 0; j < nShow; j++) { let k = 0; const base = j * NMAX; for (let i = 0; i < N; i++) if (s.wCode[base + i] === 1) k++; if (k > kmax) kmax = k; }
            const ymax = Math.max(2, kmax, N * s.p * 1.05);
            const kstep = niceStep(ymax, (kBot - kTop) > 90 ? 4 : 2);
            const yTop = Math.ceil(ymax / kstep) * kstep;
            const yt = []; for (let v = 0; v <= yTop + 1e-9; v += kstep) yt.push(+v.toFixed(6));
            const tstep = niceStep(s.win, Math.max(3, Math.floor((x1 - x0) / 80)));
            const xt = []; for (let v = 0; v <= s.win + 1e-9; v += tstep) xt.push(+v.toFixed(6));
            const A = D.axes(ctx, { x: x0, y: kTop, w: x1 - x0, h: kBot - kTop }, {
                xmin: 0, xmax: s.win, ymin: 0, ymax: yTop, xticks: xt, yticks: yt, grid: true,
                xfmt: v => (Math.round(v * 100) / 100).toString(), yfmt: v => String(Math.round(v * 100) / 100),
            });
            ylabel(ctx, c, 'vesicles, K', 10, (kTop + kBot) / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('time (s)', (x0 + x1) / 2, h - 1);
            ctx.strokeStyle = c.ink; ctx.lineWidth = tickW;
            ctx.beginPath();
            const fails = [];
            for (let j = 0; j < nShow; j++) {
                if (s.wT[j] > lim) break;
                let k = 0; const base = j * NMAX;
                for (let i = 0; i < N; i++) if (s.wCode[base + i] === 1) k++;
                const x = Math.round(A.x(s.wT[j])) + 0.5;
                if (k === 0) fails.push(x);
                else { ctx.moveTo(x, A.y(0)); ctx.lineTo(x, A.y(k)); }
            }
            ctx.stroke();
            ctx.strokeStyle = c.second; ctx.lineWidth = 1.6;
            ctx.beginPath();
            let started = false;
            for (let j = 0; j < nShow; j++) {
                if (s.wT[j] > lim) break;
                const x = A.x(s.wT[j]), y = A.y(N * s.p * s.wX[j]);
                if (!started) { ctx.moveTo(x, y); started = true; } else ctx.lineTo(x, y);
            }
            ctx.stroke();
            ctx.strokeStyle = c.accent; ctx.lineWidth = 1.5;
            for (const x of fails) { ctx.beginPath(); ctx.arc(x, A.y(0) - 4, 3, 0, 2 * Math.PI); ctx.stroke(); }
            if (lim < s.win) {
                const x = A.x(lim);
                ctx.strokeStyle = c.accent; ctx.globalAlpha = 0.6; ctx.lineWidth = 1;
                ctx.beginPath(); ctx.moveTo(x, rasterTop); ctx.lineTo(x, kBot); ctx.stroke(); ctx.globalAlpha = 1;
            }
        }

        // Log-scale y helper on top of D.axes (which is linear): pass log10 values.
        const PCT = { '-4': '0.01%', '-3': '0.1%', '-2': '1%', '-1': '10%', '0': '100%' };

        // ---- Middle panel: failure fraction against N
        function drawFail() {
            const { ctx, w, h } = cv.fail, c = D.colors(), s = sim;
            ctx.clearRect(0, 0, w, h);
            if (!s) return;
            const p = s.p, N = P.N;
            const px = p * xStar(s.train, p, s.tau, s.rate);
            const L = 52, R = 12, x0 = L, x1 = w - R;
            const items = [
                { kind: 'pt', color: c.ink, text: 'simulated, with SE' },
                { kind: 'line', color: c.accent, text: 'formula (1 − p x*)^N' },
                { kind: 'dash', color: c.muted, text: 'no depression (1 − p)^N' },
            ];
            ctx.fillStyle = c.ink; ctx.font = c.font; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText('Failures against the number of synapses', x0, 8);
            const lh = legend(ctx, c, items, x0, 18, x1 - x0, true);
            const box = { x: x0, y: 18 + lh + 6, w: x1 - x0, h: 0 };
            box.h = h - 34 - box.y;
            const LOGMIN = -4;
            const A = D.axes(ctx, box, {
                xmin: 0, xmax: NMAX, ymin: LOGMIN, ymax: 0, grid: true,
                xticks: (x1 - x0) < 300 ? [0, 50, 100, 150, 200] : [0, 25, 50, 75, 100, 125, 150, 175, 200],
                yticks: [-4, -3, -2, -1, 0], yfmt: v => PCT[String(v)],
                xfmt: v => (x1 - x0) < 300 && v % 50 ? '' : String(v),
            });
            ylabel(ctx, c, 'failures (K = 0)', 10, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('number of synapses, N', (x0 + x1) / 2, h - 1);
            const ly = f => A.y(Math.max(LOGMIN - 0.2, Math.log10(f)));

            ctx.save();
            ctx.beginPath(); ctx.rect(box.x, box.y - 1, box.w + 1, box.h + 2); ctx.clip();
            // the 1 percent tolerance
            ctx.strokeStyle = c.muted; ctx.setLineDash([2, 3]); ctx.lineWidth = 1;
            ctx.beginPath(); ctx.moveTo(box.x, A.y(-2)); ctx.lineTo(box.x + box.w, A.y(-2)); ctx.stroke();
            // current N
            ctx.setLineDash([]); ctx.strokeStyle = c.accent; ctx.globalAlpha = 0.35; ctx.lineWidth = 2;
            ctx.beginPath(); ctx.moveTo(A.x(N), box.y); ctx.lineTo(A.x(N), box.y + box.h); ctx.stroke();
            ctx.globalAlpha = 1;
            // formulas
            for (const [q, col, dash] of [[p, c.muted, [5, 3]], [px, c.accent, []]]) {
                ctx.strokeStyle = col; ctx.setLineDash(dash); ctx.lineWidth = 1.8;
                ctx.beginPath();
                for (let n = 1; n <= NMAX; n++) {
                    const y = ly(Math.pow(1 - q, n));
                    if (n === 1) ctx.moveTo(A.x(n), y); else ctx.lineTo(A.x(n), y);
                }
                ctx.stroke();
            }
            ctx.setLineDash([]);
            ctx.restore();
            // The "1% tolerance" label goes where no curve or point would cover it:
            // above or below the line, at the right end, or failing that further left.
            const fSim = s.M >= 100 ? failures(s) : null;
            const tolText = '1% tolerance';
            ctx.font = c.font;
            const tw = ctx.measureText(tolText).width, y1 = A.y(-2);
            const clear = (xr, top, bot) => {
                const nLo = Math.max(1, Math.floor((xr - tw - 4 - box.x) / box.w * NMAX)), nHi = Math.min(NMAX, Math.ceil((xr + 4 - box.x) / box.w * NMAX));
                for (let n = nLo; n <= nHi; n++) {
                    for (const q of [p, px]) { const y = ly(Math.pow(1 - q, n)); if (y > top - 2 && y < bot + 2) return false; }
                }
                if (fSim) for (const n of NLIST.concat([N])) {
                    const x = A.x(n);
                    if (x < xr - tw - 5 || x > xr + 5 || !(fSim[n] > 0)) continue;
                    const y = ly(fSim[n]); if (y > top - 5 && y < bot + 5) return false;
                }
                return true;
            };
            let tol = null;
            for (const xr of [box.x + box.w - 2, box.x + box.w * 0.62, box.x + box.w * 0.4]) {
                if (clear(xr, y1 - 14, y1 - 2)) { tol = [xr, y1 - 2, 'bottom']; break; }
                if (clear(xr, y1 + 2, y1 + 14)) { tol = [xr, y1 + 3, 'top']; break; }
            }
            if (!tol) tol = [box.x + box.w - 2, y1 - 2, 'bottom'];
            ctx.fillStyle = c.muted; ctx.textAlign = 'right'; ctx.textBaseline = tol[2];
            ctx.fillText(tolText, tol[0], tol[1]);

            // simulated points with standard errors
            if (fSim) {
                const f = fSim;
                const pts = NLIST.includes(N) ? NLIST : NLIST.concat([N]);
                for (const n of pts) {
                    const fn = f[n], se = Math.sqrt(fn * (1 - fn) / s.M), x = A.x(n);
                    const cur = n === N;
                    ctx.strokeStyle = cur ? c.accent : c.ink; ctx.fillStyle = ctx.strokeStyle; ctx.lineWidth = 1;
                    if (fn === 0) { // none seen: a caret at the floor
                        const y = A.y(LOGMIN);
                        ctx.beginPath(); ctx.moveTo(x - 3.5, y - 7); ctx.lineTo(x, y - 2); ctx.lineTo(x + 3.5, y - 7); ctx.stroke();
                        continue;
                    }
                    const yHi = ly(fn + se), yLo = fn - se > 0 ? ly(fn - se) : A.y(LOGMIN);
                    ctx.beginPath(); ctx.moveTo(x + 0.5, yHi); ctx.lineTo(x + 0.5, yLo); ctx.stroke();
                    ctx.beginPath(); ctx.arc(x, ly(fn), cur ? 3.6 : 2.6, 0, 2 * Math.PI); ctx.fill();
                }
            }
        }

        // ---- Bottom panel: synapses needed for 1 percent failures against rate
        function drawNeed() {
            const { ctx, w, h } = cv.need, c = D.colors(), s = sim;
            ctx.clearRect(0, 0, w, h);
            if (!s) return;
            const p = s.p;
            const L = 52, R = 12, x0 = L, x1 = w - R;
            const sel = s.train, other = sel === 'regular' ? 'poisson' : 'regular';
            const name = t => t === 'regular' ? 'regular train' : 'Poisson train';
            const items = [
                { kind: 'line', color: c.accent, text: `formula, ${name(sel)}` },
                { kind: 'dash', color: c.third, text: `formula, ${name(other)}` },
                { kind: 'dot', color: c.muted, text: 'no depression' },
                { kind: 'pt', color: c.ink, text: 'simulated' },
                { kind: 'band', color: c.muted, text: '4 to 8 contacts', alpha: 0.25 },
            ];
            ctx.fillStyle = c.ink; ctx.font = c.font; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
            ctx.fillText('Synapses needed for 1% failures', x0, 8);
            const lh = legend(ctx, c, items, x0, 18, x1 - x0, true);
            const box = { x: x0, y: 18 + lh + 6, w: x1 - x0, h: 0 };
            box.h = h - 34 - box.y;
            const A = D.axes(ctx, box, {
                xmin: 0, xmax: 2, ymin: 0, ymax: 3, grid: true,
                xticks: [0, Math.log10(2), Math.log10(5), 1, Math.log10(20), Math.log10(50), 2], yticks: [0, 1, 2, 3],
                xfmt: v => String(Math.round(Math.pow(10, v))), yfmt: v => String(Math.pow(10, v)),
            });
            ylabel(ctx, c, 'synapses, N', 10, box.y + box.h / 2);
            ctx.fillStyle = c.muted; ctx.textAlign = 'center'; ctx.textBaseline = 'bottom';
            ctx.fillText('input rate (Hz)', (x0 + x1) / 2, h - 1);
            const ly = n => A.y(Math.min(3.2, Math.log10(n)));
            ctx.save();
            ctx.beginPath(); ctx.rect(box.x, box.y - 1, box.w + 1, box.h + 2); ctx.clip();
            // the 4 to 8 contacts between layer 5 pyramidal cells
            ctx.fillStyle = c.muted; ctx.globalAlpha = 0.25;
            ctx.fillRect(box.x, A.y(Math.log10(8)), box.w, A.y(Math.log10(4)) - A.y(Math.log10(8)));
            ctx.globalAlpha = 1;
            // current rate
            ctx.strokeStyle = c.accent; ctx.globalAlpha = 0.35; ctx.lineWidth = 2;
            ctx.beginPath(); ctx.moveTo(A.x(Math.log10(s.rate)), box.y); ctx.lineTo(A.x(Math.log10(s.rate)), box.y + box.h); ctx.stroke();
            ctx.globalAlpha = 1;
            const curve = (fn, col, dash, lw) => {
                ctx.strokeStyle = col; ctx.setLineDash(dash); ctx.lineWidth = lw;
                ctx.beginPath();
                for (let i = 0; i <= 120; i++) {
                    const lr = 2 * i / 120, r = Math.pow(10, lr);
                    const y = ly(fn(r));
                    if (i === 0) ctx.moveTo(A.x(lr), y); else ctx.lineTo(A.x(lr), y);
                }
                ctx.stroke(); ctx.setLineDash([]);
            };
            curve(() => needed(p), c.muted, [2, 3], 1.6);
            curve(r => needed(p * xStar(other, p, s.tau, r)), c.third, [5, 3], 1.6);
            curve(r => needed(p * xStar(sel, p, s.tau, r)), c.accent, [], 2);
            ctx.restore();
            if (s.M >= 100) {
                const f = failures(s);
                let nm = 0;
                for (let n = 1; n <= NMAX; n++) if (f[n] <= EPS) { nm = n; break; }
                const x = A.x(Math.log10(s.rate));
                ctx.strokeStyle = c.ink; ctx.fillStyle = c.ink; ctx.lineWidth = 1.2;
                if (nm) { ctx.beginPath(); ctx.arc(x, ly(nm), 3.4, 0, 2 * Math.PI); ctx.fill(); }
                else { // more than 200 needed: a caret above 200
                    const y = ly(NMAX);
                    ctx.beginPath(); ctx.moveTo(x - 4, y + 2); ctx.lineTo(x, y - 4); ctx.lineTo(x + 4, y + 2); ctx.stroke();
                }
            }
        }

        // ---- Readout
        function numbers() {
            const s = sim, N = P.N, p = s.p;
            const x = xStar(s.train, p, s.tau, s.rate), px = p * x;
            const f = s.M ? failures(s) : null;
            let nm = 0;
            if (f) for (let n = 1; n <= NMAX; n++) if (f[n] <= EPS) { nm = n; break; }
            return {
                N, p, px, rel: s.M ? s.released / (s.M * NMAX) : NaN,
                fN: f ? f[N] : NaN, se: f ? Math.sqrt(f[N] * (1 - f[N]) / s.M) : NaN,
                fForm: Math.pow(1 - px, N), fNoDep: Math.pow(1 - p, N),
                nForm: needed(px), nNoDep: needed(p), nSim: nm, M: s.M,
            };
        }
        const fix = (v, d) => isFinite(v) ? v.toFixed(d) : 'n/a';
        function summary(short) {
            const s = sim, n = numbers();
            const tr = s.train === 'regular' ? 'Regular' : 'Poisson';
            const nSim = n.nSim ? String(n.nSim) : 'more than 200';
            const syn = k => k === 1 ? '1 synapse' : `${k} synapses`;
            const m = n.M.toLocaleString('en-US');
            const counting = s.done ? `${m} spikes` : `${m} spikes so far`;
            if (short) {
                const simShort = n.fN === 0 ? `no failures in ${m} simulated spikes` : `${pct(n.fN)} failures in the simulation`;
                return `${tr} train at ${s.rate} Hz, ${syn(n.N)}: ${simShort}, ${pct(n.fForm)} from the formula. ` +
                    `For 1% failures the formula needs ${syn(n.nForm)} and the simulation ${nSim}.`;
            }
            const head = `${tr} train at ${s.rate} Hz. `;
            if (!n.M) return head + 'Counting failures after the pool settles.';
            const simTxt = n.fN === 0 ? `no failures in ${counting}` : `${pct(n.fN)} ± ${pct(n.se)} failures over ${counting}`;
            return head + `In steady state each synapse releases ${fix(n.rel, 3)} vesicles per spike ` +
                `(formula p x* = ${fix(n.px, 3)}; ${fix(n.p, 2)} without depression), or ${fix(n.rel * s.rate, 2)} per second. ` +
                `With ${syn(n.N)}, the simulation gives ${simTxt}; the formula gives ${pct(n.fForm)}, and ${pct(n.fNoDep)} without depression. ` +
                `For 1% failures: ${syn(n.nForm)} by the formula, ${nSim} in the simulation, ${n.nNoDep} without depression.`;
        }

        function drawAll() {
            drawTrain(); drawFail(); drawNeed();
            if (sim) readout.textContent = summary(false);
        }
        D.onChange(drawAll);

        // First run: count without announcing.
        schedule(true); announce = false;

        // For checking from the console or a test.
        window.A3Demo = {
            get stats() { return stats; }, get sim() { return sim; }, numbers, xStar, needed, failures: () => failures(sim),
        };
    }
})();
