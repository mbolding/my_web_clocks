/*
 * A4 "Try it": the page's linear-nonlinear retina model on a natural-like image.
 *
 * The image is 256 by 256 pixels of contrast s = (L - mean L) / mean L. It is
 * either "dead leaves" (opaque disks of random brightness piled on each other,
 * radii drawn with density proportional to r^-3, which gives a power spectrum
 * close to 1/f^2 and real edges) or 1/f noise (the same spectrum with random
 * phases, so no edges at all). Both wrap around at their edges like a tile,
 * so filtering by FFT is exact and there is no border to crop.
 *
 * White Gaussian noise of standard deviation sigma_n can be added (the page's
 * stretch goal). The filter is one of:
 *   - the difference of Gaussians, each Gaussian built on a (2R+1)^2 grid with
 *     R = round(3 sigma_s) and normalized to sum to 1 (25 by 25 at sigma_s = 4),
 *     weights w_c = 1 and w_s;
 *   - exact whitening, gain f^(alpha/2) with zero gain at f = 0;
 *   - the noise-matched filter, gain sqrt(A S) / (S + N^2) with S = A f^-alpha
 *     fitted to the clean image and N^2 = sigma_n^2 (exact whitening at N = 0).
 * Spectra are measured as on the page: subtract the mean, multiply by a 2D
 * Hann window, P = |FFT(h s)|^2 / sum h^2, averaged in rings with bins equally
 * spaced in log f. The nonlinearity is the ON and OFF rectifier with theta = 0,
 * or Laughlin's rank transform.
 *
 * A recompute after a slider move is two 256 by 256 FFTs and some sums, a few
 * milliseconds on a laptop; slider input is coalesced to one per frame.
 * Plain canvas, no libraries, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-a4', init);

    function init(root, D) {
        const N = 256, NN = N * N, HALF = N / 2;
        const FMIN = 2 / N, FMAX = 0.5, FIT_LO = 0.01, FIT_HI = 0.2;
        const NBINS = 30, CONTRAST_SD = 0.35, FLAT = 0.5;
        const LEAVES = { rmin: 2.5, rmax: N / 3, lsd: 0.35 };   // disk radii (px) and the SD of log brightness
        const $ = s => root.querySelector(s);
        const readout = $('#demo-a4-readout');

        // ---- Parameters, read from the markup's defaults
        const P = { image: 'leaves', filter: 'dog', view: 'drive', wc: 1, ws: 0.9, ss: 4, sc: 1, sn: 0, seed: 50 };
        const dogOnly = v => P.filter === 'dog' ? v : 'not used';
        const sl = {
            ws: D.slider(root, 'demo-a4-ws', v => dogOnly(v.toFixed(2)), v => { P.ws = v; schedule(2, true); }),
            ss: D.slider(root, 'demo-a4-ss', v => dogOnly(`${v.toFixed(1)} px`), v => { P.ss = v; schedule(2, true); }),
            sc: D.slider(root, 'demo-a4-sc', v => dogOnly(`${v.toFixed(1)} px`), v => { P.sc = v; schedule(2, true); }),
            sn: D.slider(root, 'demo-a4-sn', v => v === 0 ? '0 (none)' : v.toFixed(2), v => { P.sn = v; schedule(1, true); }),
        };
        P.ws = sl.ws.value; P.ss = sl.ss.value; P.sc = sl.sc.value; P.sn = sl.sn.value;
        const imageSeg = D.seg($('#demo-a4-image'), v => { P.image = v; schedule(0, true); });
        const filterSeg = D.seg($('#demo-a4-filter'), v => { P.filter = v; syncSliders(); schedule(2, true); });
        const viewSeg = D.seg($('#demo-a4-view'), v => { P.view = v; schedule(3, true); });
        P.image = imageSeg.value || P.image; P.filter = filterSeg.value || P.filter; P.view = viewSeg.value || P.view;
        $('#demo-a4-new').addEventListener('click', () => { P.seed++; schedule(0, true); });
        function syncSliders() {
            for (const k of ['ws', 'ss', 'sc']) { sl[k].input.disabled = P.filter !== 'dog'; sl[k].set(sl[k].value); }
        }

        // ---- FFT: iterative radix 2, in place. Rows one at a time; columns all
        // at once, as butterflies between whole rows, which keeps memory access
        // sequential.
        const rev = new Uint32Array(N), cosT = new Float64Array(HALF), sinT = new Float64Array(HALF);
        for (let i = 0; i < N; i++) { let r = 0; for (let b = 1, x = i; b < N; b <<= 1, x >>= 1) r = (r << 1) | (x & 1); rev[i] = r; }
        for (let i = 0; i < HALF; i++) { cosT[i] = Math.cos(2 * Math.PI * i / N); sinT[i] = Math.sin(2 * Math.PI * i / N); }
        function fftRow(re, im, o, sg) {
            for (let i = 0; i < N; i++) {
                const j = rev[i];
                if (j > i) { let t = re[o + i]; re[o + i] = re[o + j]; re[o + j] = t; t = im[o + i]; im[o + i] = im[o + j]; im[o + j] = t; }
            }
            for (let size = 2; size <= N; size <<= 1) {
                const half = size >> 1, step = N / size;
                for (let i = o; i < o + N; i += size) {
                    for (let j = i, k = 0; j < i + half; j++, k += step) {
                        const l = j + half, c = cosT[k], s = sg * sinT[k];
                        const tr = re[l] * c - im[l] * s, ti = re[l] * s + im[l] * c;
                        re[l] = re[j] - tr; im[l] = im[j] - ti; re[j] += tr; im[j] += ti;
                    }
                }
            }
        }
        function fft2(re, im, inv) {
            const sg = inv ? 1 : -1;
            for (let r = 0; r < N; r++) fftRow(re, im, r * N, sg);
            for (let i = 0; i < N; i++) {
                const j = rev[i];
                if (j <= i) continue;
                for (let x = 0, a = i * N, b = j * N; x < N; x++) {
                    let t = re[a + x]; re[a + x] = re[b + x]; re[b + x] = t;
                    t = im[a + x]; im[a + x] = im[b + x]; im[b + x] = t;
                }
            }
            for (let size = 2; size <= N; size <<= 1) {
                const half = size >> 1, step = N / size;
                for (let i = 0; i < N; i += size) {
                    for (let j = i, k = 0; j < i + half; j++, k += step) {
                        const c = cosT[k], s = sg * sinT[k], a = j * N, b = (j + half) * N;
                        for (let x = 0; x < N; x++) {
                            const lr = re[b + x], li = im[b + x];
                            const tr = lr * c - li * s, ti = lr * s + li * c;
                            re[b + x] = re[a + x] - tr; im[b + x] = im[a + x] - ti; re[a + x] += tr; im[a + x] += ti;
                        }
                    }
                }
            }
            if (inv) { const s = 1 / NN; for (let i = 0; i < NN; i++) { re[i] *= s; im[i] *= s; } }
        }

        // ---- Frequency grid, log-spaced ring bins, Hann window
        const freq = k => (k < HALF ? k : k - N) / N;
        const fr = new Float64Array(NN), bin = new Int16Array(NN);
        const binSumLog = new Float64Array(NBINS), binCount = new Float64Array(NBINS);
        const lmin = Math.log(FMIN), lspan = Math.log(FMAX) - lmin;
        for (let ky = 0; ky < N; ky++) for (let kx = 0; kx < N; kx++) {
            const i = ky * N + kx, f = Math.hypot(freq(kx), freq(ky));
            fr[i] = f;
            // Rings below 2 cycles per image (FMIN) are left out: the window smears
            // them into the mean, which is removed, so their power reads far too low.
            if (f < FMIN * 0.999 || f > FMAX) { bin[i] = -1; continue; }
            const b = Math.min(NBINS - 1, Math.max(0, Math.floor((Math.log(f) - lmin) / lspan * NBINS)));
            bin[i] = b; binSumLog[b] += Math.log(f); binCount[b]++;
        }
        const bins = [];   // the non-empty bins: { b, f }
        for (let b = 0; b < NBINS; b++) if (binCount[b]) bins.push({ b, f: Math.exp(binSumLog[b] / binCount[b]) });

        // The window is the periodic 2D Hann window, h(x) = (1 - cos(2 pi x / N)) / 2
        // along each axis. Its DFT has only three terms per axis, so the FFT of
        // h times an image is the image's FFT convolved with [-1/4, 1/2, -1/4]
        // along each axis: exactly what an FFT of the windowed image would give,
        // without the FFT. The weighted mean is removed first, as on the page.
        const H_SUM = NN / 4, H2_SUM = (3 * N / 8) * (3 * N / 8);
        const Ur = new Float64Array(NN), Ui = new Float64Array(NN);
        function windowFromFFT(Xr, Xi, outR, outI) {
            for (let y = 0; y < N; y++) {
                const o = y * N;
                for (let x = 0; x < N; x++) {
                    const l = o + ((x + N - 1) & (N - 1)), r = o + ((x + 1) & (N - 1)), i = o + x;
                    Ur[i] = 0.5 * Xr[i] - 0.25 * (Xr[l] + Xr[r]);
                    Ui[i] = 0.5 * Xi[i] - 0.25 * (Xi[l] + Xi[r]);
                }
            }
            for (let y = 0; y < N; y++) {
                const o = y * N, u = ((y + N - 1) & (N - 1)) * N, d = ((y + 1) & (N - 1)) * N;
                for (let x = 0; x < N; x++) {
                    outR[o + x] = 0.5 * Ur[o + x] - 0.25 * (Ur[u + x] + Ur[d + x]);
                    outI[o + x] = 0.5 * Ui[o + x] - 0.25 * (Ui[u + x] + Ui[d + x]);
                }
            }
            // Remove the weighted mean m = sum(h x) / sum(h): subtract m times the
            // window's own DFT, which is NN/4 at 0, -NN/8 one step off an axis and
            // NN/16 one step off both.
            const m = outR[0] / H_SUM, mi = outI[0] / H_SUM, w = [0.5, -0.25];
            for (const dy of [-1, 0, 1]) for (const dx of [-1, 0, 1]) {
                const i = ((dy + N) & (N - 1)) * N + ((dx + N) & (N - 1)), c = NN * w[Math.abs(dy)] * w[Math.abs(dx)];
                outR[i] -= m * c; outI[i] -= mi * c;
            }
        }

        // Ring-averaged power from the FFT (a + c b), b optional.
        function ringPower(aR, aI, bR, bI, c) {
            const sum = new Float64Array(NBINS);
            for (let i = 0; i < NN; i++) {
                const b = bin[i]; if (b < 0) continue;
                let r = aR[i], m = aI[i];
                if (bR && c) { r += c * bR[i]; m += c * bI[i]; }
                sum[b] += r * r + m * m;
            }
            return bins.map(({ b, f }) => ({ f, p: sum[b] / binCount[b] / H2_SUM }));
        }
        function fitLine(pts, lo, hi) {
            let n = 0, sx = 0, sy = 0, sxx = 0, sxy = 0;
            for (const { f, p } of pts) {
                if (f < lo || f > hi || !(p > 0)) continue;
                const x = Math.log10(f), y = Math.log10(p);
                n++; sx += x; sy += y; sxx += x * x; sxy += x * y;
            }
            if (n < 3) return null;
            const slope = (n * sxy - sx * sy) / (n * sxx - sx * sx);
            return { slope, icpt: (sy - slope * sx) / n, n };
        }

        // ---- Buffers
        const S = new Float64Array(NN), Z = new Float64Array(NN), SIN = new Float64Array(NN), G = new Float64Array(NN);
        const FSr = new Float64Array(NN), FSi = new Float64Array(NN), FZr = new Float64Array(NN), FZi = new Float64Array(NN);
        const WSr = new Float64Array(NN), WSi = new Float64Array(NN), WZr = new Float64Array(NN), WZi = new Float64Array(NN);
        const WGr = new Float64Array(NN), WGi = new Float64Array(NN);
        const Kf = new Float64Array(NN), Tr = new Float64Array(NN), Ti = new Float64Array(NN);
        const R = {};   // results

        // ---- Images
        function makeLeaves(rand, gz) {
            const done = new Uint8Array(NN);
            let left = NN, guard = 0;
            const a = LEAVES.rmin, b = LEAVES.rmax, ia = 1 / (a * a), ib = 1 / (b * b);
            while (left > 0 && guard++ < 400000) {
                const r = 1 / Math.sqrt(ia - rand() * (ia - ib));   // density proportional to r^-3 on [a, b]
                const cx = rand() * N, cy = rand() * N, lum = Math.exp(LEAVES.lsd * gz());
                const r2 = r * r, y0 = Math.floor(cy - r), y1 = Math.ceil(cy + r), x0 = Math.floor(cx - r), x1 = Math.ceil(cx + r);
                for (let y = y0; y <= y1; y++) {
                    const dy = y + 0.5 - cy, row = ((y % N) + N) % N * N;
                    for (let x = x0; x <= x1; x++) {
                        const dx = x + 0.5 - cx;
                        if (dx * dx + dy * dy > r2) continue;
                        const i = row + ((x % N) + N) % N;
                        if (done[i]) continue;
                        done[i] = 1; S[i] = lum; left--;
                    }
                }
            }
            if (left > 0) for (let i = 0; i < NN; i++) if (!done[i]) S[i] = 1;
            let m = 0; for (let i = 0; i < NN; i++) m += S[i]; m /= NN;
            for (let i = 0; i < NN; i++) S[i] = (S[i] - m) / m;
        }
        function makePinkNoise(gz) {
            for (let i = 0; i < NN; i++) { const a = fr[i] > 0 ? 1 / fr[i] : 0; Tr[i] = a * gz(); Ti[i] = a * gz(); }
            fft2(Tr, Ti, true);
            let m = 0, v = 0;
            for (let i = 0; i < NN; i++) m += Tr[i];
            m /= NN;
            for (let i = 0; i < NN; i++) { S[i] = Tr[i] - m; v += S[i] * S[i]; }
            const k = CONTRAST_SD / Math.sqrt(v / NN);
            for (let i = 0; i < NN; i++) S[i] *= k;
        }

        // Level 0, in two steps: a new image and noise pattern, then their spectra.
        function stageMake() {
            const rand = D.rng(P.seed * 7919 + (P.image === 'leaves' ? 11 : 23)), gz = D.gauss(rand);
            if (P.image === 'leaves') makeLeaves(rand, gz); else makePinkNoise(gz);
            const gn = D.gauss(D.rng(P.seed * 104729 + 5));
            for (let i = 0; i < NN; i++) Z[i] = gn();
        }
        function stageSpectraImage() {
            FSr.set(S); FSi.fill(0); fft2(FSr, FSi, false);
            windowFromFFT(FSr, FSi, WSr, WSi);
        }
        function stageSpectra() {
            FZr.set(Z); FZi.fill(0); fft2(FZr, FZi, false);
            windowFromFFT(FZr, FZi, WZr, WZi);
            R.clean = ringPower(WSr, WSi);
            const fit = fitLine(R.clean, FIT_LO, FIT_HI);
            R.alpha = -fit.slope; R.A = Math.pow(10, fit.icpt);
        }
        // Level 1: the noisy input and its statistics.
        function stageNoise() {
            const sn = P.sn;
            for (let i = 0; i < NN; i++) SIN[i] = S[i] + sn * Z[i];
            R.inSpec = ringPower(WSr, WSi, WZr, WZi, sn);
            R.inStats = stats(SIN);
            R.inCorr = corrFrom(FSr, FSi, FZr, FZi, sn, null);
        }
        // Level 2, in two steps: the filter and the output's spectrum, then the
        // output image and its statistics.
        function stageFilter() {
            const sn = P.sn, N2 = sn * sn, A = R.A, al = R.alpha;
            buildFilter(A, al, N2);
            for (let i = 0; i < NN; i++) { const k = Kf[i]; Tr[i] = (FSr[i] + sn * FZr[i]) * k; Ti[i] = (FSi[i] + sn * FZi[i]) * k; }
            R.outCorr = corrFrom(Tr, Ti, null, null, 0, null);
            windowFromFFT(Tr, Ti, WGr, WGi);
            R.outSpec = ringPower(WGr, WGi);
        }
        function stageOutput() {
            const sn = P.sn, N2 = sn * sn, A = R.A, al = R.alpha;
            fft2(Tr, Ti, true);
            for (let i = 0; i < NN; i++) G[i] = Tr[i];
            R.outStats = stats(G);
            R.gainCurve = gainCurve(A, al, N2);
            R.kernel = kernelSlice();
            R.band = flatBand(A, al, N2);
            R.outFit = R.band ? fitLine(R.outSpec, R.band.lo, R.band.hi) : null;
            R.fstar = P.filter === 'best' && sn > 0 ? Math.pow(A / N2, 1 / al) : null;
        }

        // 1D DFT (real, symmetric) of a truncated Gaussian normalized to sum 1.
        function gaussDFT(sigma, Rk) {
            const w = [];
            let s = 0;
            for (let j = -Rk; j <= Rk; j++) { const v = Math.exp(-j * j / (2 * sigma * sigma)); w.push(v); s += v; }
            const taps = w.map(v => v / s);
            const at = f => { let t = 0; for (let j = -Rk; j <= Rk; j++) t += taps[j + Rk] * Math.cos(2 * Math.PI * f * j); return t; };
            const dft = new Float64Array(N);
            for (let k = 0; k < N; k++) dft[k] = at(freq(k));
            return { taps, at, dft, Rk };
        }
        let dog = null;
        function buildFilter(A, al, N2) {
            if (P.filter === 'dog') {
                const Rk = Math.round(3 * P.ss);
                dog = { c: gaussDFT(P.sc, Rk), s: gaussDFT(P.ss, Rk) };
                const c = dog.c.dft, s = dog.s.dft;
                for (let ky = 0; ky < N; ky++) for (let kx = 0; kx < N; kx++) Kf[ky * N + kx] = P.wc * c[kx] * c[ky] - P.ws * s[kx] * s[ky];
                return;
            }
            for (let i = 0; i < NN; i++) Kf[i] = fr[i] > 0 ? gainAt(fr[i], A, al, N2) : 0;
        }
        // Gain of the frequency-domain filters at radial frequency f.
        function gainAt(f, A, al, N2) {
            if (P.filter === 'white') return Math.pow(f, al / 2);
            const Sf = A * Math.pow(f, -al);
            return Math.sqrt(A * Sf) / (Sf + N2);
        }
        // The gain along a frequency axis, on a fine log grid.
        const FG = 160, fGrid = [];
        for (let i = 0; i < FG; i++) fGrid.push(FMIN * Math.pow(FMAX / FMIN, i / (FG - 1)));
        function gainCurve(A, al, N2) {
            if (P.filter === 'dog') return fGrid.map(f => P.wc * dog.c.at(f) - P.ws * dog.s.at(f));
            return fGrid.map(f => gainAt(f, A, al, N2));
        }
        // Where the predicted output |K|^2 (S + N^2) has a log-log slope within +-FLAT:
        // the widest such stretch of frequencies.
        function flatBand(A, al, N2) {
            const g = R.gainCurve, out = fGrid.map((f, i) => g[i] * g[i] * (A * Math.pow(f, -al) + N2));
            let best = null, start = -1;
            for (let i = 0; i < FG - 1; i++) {
                const ok = out[i] > 0 && out[i + 1] > 0 && Math.abs(Math.log(out[i + 1] / out[i]) / Math.log(fGrid[i + 1] / fGrid[i])) <= FLAT;
                if (ok && start < 0) start = i;
                if ((!ok || i === FG - 2) && start >= 0) {
                    const end = ok ? i + 1 : i;
                    if (end > start && (!best || end - start > best.end - best.start)) best = { start, end };
                    start = -1;
                }
            }
            if (!best) return null;
            return { lo: fGrid[best.start], hi: fGrid[best.end], whole: best.start === 0 && best.end === FG - 1 };
        }
        // A slice through the kernel, k(x, 0), for x = 0..KX.
        const KX = 25;
        function kernelSlice() {
            const k = new Float64Array(KX + 1);
            if (P.filter === 'dog') {
                const c = dog.c, s = dog.s, Rk = c.Rk;
                for (let x = 0; x <= Math.min(KX, Rk); x++) k[x] = P.wc * c.taps[Rk + x] * c.taps[Rk] - P.ws * s.taps[Rk + x] * s.taps[Rk];
            } else {
                const m = new Float64Array(N);
                for (let ky = 0; ky < N; ky++) for (let kx = 0; kx < N; kx++) m[kx] += Kf[ky * N + kx];
                for (let x = 0; x <= KX; x++) { let t = 0; for (let kx = 0; kx < N; kx++) t += m[kx] * Math.cos(2 * Math.PI * kx * x / N); k[x] = t / NN; }
            }
            let mx = 0; for (const v of k) mx = Math.max(mx, Math.abs(v));
            return { k: Array.from(k, v => v / (mx || 1)), extent: P.filter === 'dog' ? dog.c.Rk : KX };
        }

        // Correlation between pixels against their distance along the rows and
        // columns, from the power of the unwindowed (periodic) image, DC removed.
        function corrFrom(aR, aI, bR, bI, c) {
            const mx = new Float64Array(N), my = new Float64Array(N);
            for (let ky = 0; ky < N; ky++) for (let kx = 0; kx < N; kx++) {
                const i = ky * N + kx;
                if (i === 0) continue;
                let r = aR[i], m = aI[i];
                if (bR && c) { r += c * bR[i]; m += c * bI[i]; }
                const p = r * r + m * m;
                mx[kx] += p; my[ky] += p;
            }
            const DM = 64, cor = new Float64Array(DM + 1);
            for (let d = 0; d <= DM; d++) {
                let t = 0;
                for (let k = 0; k < N; k++) t += (mx[k] + my[k]) * Math.cos(2 * Math.PI * k * d / N);
                cor[d] = t;
            }
            const c0 = cor[0];
            for (let d = 0; d <= DM; d++) cor[d] /= c0;
            let below = null;
            for (let d = 1; d <= DM; d++) if (cor[d] < 0.1) { below = d; break; }
            return { c1: cor[1], below };
        }

        // Mean, SD, excess kurtosis and a histogram in units of SD.
        const HB = 48, HLIM = 6;
        function stats(img) {
            let m = 0; for (let i = 0; i < NN; i++) m += img[i]; m /= NN;
            let v = 0, k4 = 0;
            for (let i = 0; i < NN; i++) { const d = img[i] - m, d2 = d * d; v += d2; k4 += d2 * d2; }
            v /= NN; k4 /= NN;
            const sd = Math.sqrt(v) || 1, hist = new Float64Array(HB), bw = 2 * HLIM / HB;
            for (let i = 0; i < NN; i++) {
                const z = (img[i] - m) / sd, b = Math.floor((z + HLIM) / bw);
                if (b >= 0 && b < HB) hist[b]++;
            }
            for (let b = 0; b < HB; b++) hist[b] /= NN * bw;
            return { m, sd, kurt: v > 0 ? k4 / (v * v) - 3 : 0, hist };
        }

        // ---- Pictures of the input and output (256 by 256, off screen)
        const offIn = document.createElement('canvas'), offOut = document.createElement('canvas');
        offIn.width = offIn.height = offOut.width = offOut.height = N;
        const pIn = offIn.getContext('2d'), pOut = offOut.getContext('2d');
        const probe = document.createElement('canvas').getContext('2d', { willReadFrequently: true });
        function rgb(col) {
            probe.clearRect(0, 0, 1, 1); probe.fillStyle = '#000'; probe.fillStyle = col; probe.fillRect(0, 0, 1, 1);
            const d = probe.getImageData(0, 0, 1, 1).data; return [d[0], d[1], d[2]];
        }
        function grayImage(ctx, img, st) {
            const id = ctx.createImageData(N, N), d = id.data, k = 127 / (2.5 * st.sd);
            for (let i = 0; i < NN; i++) {
                const v = Math.max(0, Math.min(255, 128 + (img[i] - st.m) * k));
                d[4 * i] = d[4 * i + 1] = d[4 * i + 2] = v; d[4 * i + 3] = 255;
            }
            ctx.putImageData(id, 0, 0);
        }
        function renderInput() { grayImage(pIn, SIN, R.inStats); }
        const RB = 1 << 16, rankCount = new Uint32Array(RB + 1), rankBin = new Uint32Array(NN), rankOrder = new Uint32Array(NN), rankVals = new Float64Array(NN), RANK = new Float64Array(NN);
        function renderOutput() {
            const st = R.outStats;
            if (P.view === 'drive') { grayImage(pOut, G, st); return; }
            const id = pOut.createImageData(N, N), d = id.data;
            if (P.view === 'onoff') {
                const c = D.colors(), bg = rgb(c.surface), on = rgb(c.accent), off = rgb(c.second), k = 1 / (2 * st.sd);
                for (let i = 0; i < NN; i++) {
                    const g = G[i], t = Math.min(1, Math.abs(g) * k), col = g > 0 ? on : off;
                    for (let j = 0; j < 3; j++) d[4 * i + j] = bg[j] + (col[j] - bg[j]) * t;
                    d[4 * i + 3] = 255;
                }
            } else {
                // Rank: the fraction of pixels whose drive is at most this one's,
                // computed exactly. A bucket sort into 2^16 equal bins of g, with
                // a count or a sort only inside bins holding several pixels, is
                // several times faster than a full sort and binary search.
                let lo = Infinity, hi = -Infinity;
                for (let i = 0; i < NN; i++) { const g = G[i]; if (g < lo) lo = g; if (g > hi) hi = g; }
                const sc = (RB - 1) / ((hi - lo) || 1);
                rankCount.fill(0);
                for (let i = 0; i < NN; i++) { const b = ((G[i] - lo) * sc) | 0; rankBin[i] = b; rankCount[b + 1]++; }
                for (let b = 1; b <= RB; b++) rankCount[b] += rankCount[b - 1];   // now the start of each bin
                for (let i = 0; i < NN; i++) rankOrder[rankCount[rankBin[i]]++] = i;  // and now its end
                // Equal values share a bin, so a pixel's rank is the start of its
                // bin plus the number of pixels in the bin at or below it.
                for (let b = 0, st = 0; b < RB; b++) {
                    const en = rankCount[b], n = en - st;
                    if (n === 1) RANK[rankOrder[st]] = (st + 1) / NN;
                    else if (n > 1 && n <= 24) {
                        for (let q = st; q < en; q++) {
                            const g = G[rankOrder[q]];
                            let c = 0;
                            for (let r = st; r < en; r++) if (G[rankOrder[r]] <= g) c++;
                            RANK[rankOrder[q]] = (st + c) / NN;
                        }
                    } else if (n > 24) {   // a crowded bin: sort its values natively, then search
                        const v = rankVals.subarray(0, n);
                        for (let q = 0; q < n; q++) v[q] = G[rankOrder[st + q]];
                        v.sort();
                        for (let q = st; q < en; q++) {
                            const g = G[rankOrder[q]];
                            let l = 0, h = n;
                            while (l < h) { const m = (l + h) >> 1; if (v[m] <= g) l = m + 1; else h = m; }
                            RANK[rankOrder[q]] = (st + l) / NN;
                        }
                    }
                    st = en;
                }
                for (let i = 0; i < NN; i++) {
                    d[4 * i] = d[4 * i + 1] = d[4 * i + 2] = 255 * RANK[i]; d[4 * i + 3] = 255;
                }
                R.rankStats = stats(RANK);
            }
            pOut.putImageData(id, 0, 0);
        }

        // ---- Recompute, coalesced to one per animation frame. The work is a
        // chain of steps; a change restarts the chain at the first step it
        // affects. Steps run until about 12 ms of a frame are used, and the rest
        // wait for the next frame, so a new image never blocks the page for long.
        const STEPS = [
            { level: 0, name: 'make', fn: stageMake },
            { level: 0, name: 'fftImage', fn: stageSpectraImage },
            { level: 0, name: 'spectra', fn: stageSpectra },
            { level: 1, name: 'noise', fn: () => { stageNoise(); renderInput(); } },
            { level: 2, name: 'filter', fn: stageFilter },
            { level: 2, name: 'output', fn: stageOutput },
            { level: 3, name: 'render', fn: renderOutput },
        ];
        const timing = { last: 0, frames: 0 };
        let next = STEPS.length, raf = 0, announce = false, sayTimer = 0, started = 0, frames = 0;
        function schedule(level, user) {
            const i = STEPS.findIndex(s => s.level >= level);
            if (next >= STEPS.length) { started = performance.now(); frames = 0; }
            next = Math.min(next, i);
            announce = announce || user;
            if (!raf) raf = requestAnimationFrame(run);
        }
        function step() {
            const s = STEPS[next++], t = performance.now();
            s.fn();
            timing[s.name] = performance.now() - t;
        }
        function run() {
            raf = 0;
            const t0 = performance.now();
            frames++;
            do step(); while (next < STEPS.length && performance.now() - t0 < 12);
            if (next < STEPS.length) { raf = requestAnimationFrame(run); return; }
            draw();
            readout.textContent = describe();
            timing.last = performance.now() - started; timing.frames = frames; timing.lastFrame = performance.now() - t0;
            if (announce) {
                announce = false;
                clearTimeout(sayTimer);
                sayTimer = setTimeout(() => D.say(root, readout.textContent), 500);
            }
        }
        function compute(level) {
            next = STEPS.findIndex(s => s.level >= level);
            while (next < STEPS.length) step();
        }

        // ---- Text
        const f3 = f => f < 0.1 ? f.toFixed(3) : f.toFixed(2);
        // Signed numbers with a true minus sign and no "-0.0".
        const num = (v, d) => { const t = Math.abs(v).toFixed(d); return (v < 0 && +t !== 0 ? '−' : '') + t; };
        const sgn = v => num(v, 2);
        function describe() {
            const name = { dog: 'Center-surround', white: 'Exact whitening', best: 'Noise-matched' }[P.filter];
            let t = `Input power falls as 1/f^α, α = ${R.alpha.toFixed(2)} (fitted from 0.01 to 0.2 cycles/pixel on the clean image). `;
            if (R.band) {
                t += R.band.whole ? `${name} output, predicted from the fit, is flat over the whole range` : `${name} output, predicted from the fit, is flat (log-log slope within ±0.5) from ${f3(R.band.lo)} to ${f3(R.band.hi)} cycles/pixel`;
                if (R.outFit) t += `; the measured slope there is ${sgn(R.outFit.slope)}`;
                t += '. ';
            } else t += `${name} output, predicted from the fit, is flat nowhere. `;
            if (P.filter === 'dog') {
                let pk = 0, pf = 0;
                R.gainCurve.forEach((g, i) => { if (g > pk) { pk = g; pf = fGrid[i]; } });
                t += pf <= fGrid[1] ? `Gain ${sgn(P.wc - P.ws)} at f = 0 and falling from there: a blur. ` : `Gain ${sgn(P.wc - P.ws)} at f = 0, peak at ${f3(pf)} cycles/pixel. `;
            } else if (P.filter === 'best') {
                const n2 = `N² = ${(P.sn * P.sn).toFixed(4)}`;
                if (!R.fstar) t += 'With no noise this is exact whitening. ';
                else if (R.fstar > FMAX) t += `Gain would peak at f* = ${f3(R.fstar)} cycles/pixel, where image power equals noise power ${n2}; that is above the highest frequency in the image, so the filter whitens throughout. `;
                else t += `Gain peaks at f* = ${f3(R.fstar)} cycles/pixel, where image power equals noise power ${n2}. `;
            }
            const dist = c => c.below === null ? 'over 64 px' : `${c.below} px`;
            t += `Correlation between pixels falls below 0.1 at ${dist(R.inCorr)} apart in the input, ${dist(R.outCorr)} after the filter. `;
            t += `Kurtosis (0 for a Gaussian) ${num(R.inStats.kurt, 1)} in, ${num(R.outStats.kurt, 1)} out`;
            t += P.view === 'rank' && R.rankStats ? `, ${num(R.rankStats.kurt, 1)} after the rank transform (−1.2 for a flat histogram).` : '.';
            return t;
        }

        // ---- Drawing
        const cvImg = D.canvas($('#demo-a4-img'), w => imgLayout(w).h);
        const cvSpec = D.canvas($('#demo-a4-spec'), w => Math.round(Math.min(340, Math.max(270, w * 0.72))));
        const cvGain = D.canvas($('#demo-a4-gain'), w => Math.round(Math.min(340, Math.max(270, w * 0.72))));
        function imgLayout(w) {
            const gap = 12, title = 20;
            if (w >= 600) {
                const p = Math.floor((w - 2 * gap) / 3);
                return { h: title + p, p, title, a: { x: 0, y: title }, b: { x: p + gap, y: title }, hist: { x: 2 * (p + gap), y: title, w: p, h: p } };
            }
            const p = Math.floor((w - gap) / 2), hh = 180;
            return { h: title + p + gap + title + hh, p, title, a: { x: 0, y: title }, b: { x: p + gap, y: title }, hist: { x: 0, y: title + p + gap + title, w, h: hh } };
        }
        const superDigits = { '-': '⁻', '0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴', '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹' };
        const pow10 = e => '10' + String(e).split('').map(ch => superDigits[ch]).join('');
        const fTicks = [0.005, 0.01, 0.02, 0.05, 0.1, 0.2, 0.5];
        const fLabel = f => String(f);

        function text(ctx, s, x, y, align, base, col) {
            ctx.fillStyle = col; ctx.textAlign = align; ctx.textBaseline = base; ctx.fillText(s, x, y);
        }
        function vlabel(ctx, s, x, y, col) {
            ctx.save(); ctx.translate(x, y); ctx.rotate(-Math.PI / 2); text(ctx, s, 0, 0, 'center', 'middle', col); ctx.restore();
        }
        // A title and its legend on one line, the legend wrapping onto more lines
        // as needed. Returns the number of lines used; with draw false it only measures.
        const LINE = 15;
        function titleLegend(ctx, title, items, x0, yMid, width, c, draw) {
            ctx.font = c.font;
            const tw = ctx.measureText(title).width;
            if (draw) text(ctx, title, x0, yMid, 'left', 'middle', c.ink);
            let x = x0 + tw + 18, line = 0;
            for (const it of items) {
                const iw = 22 + ctx.measureText(it.label).width;
                if (x + iw > x0 + width) { line++; x = x0; }
                if (draw) {
                    const y = yMid + line * LINE;
                    ctx.strokeStyle = it.color; ctx.lineWidth = it.width || 1.6; ctx.setLineDash(it.dash || []);
                    ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + 16, y); ctx.stroke(); ctx.setLineDash([]); ctx.lineWidth = 1;
                    text(ctx, it.label, x + 20, y, 'left', 'middle', c.muted);
                }
                x += iw + 12;
            }
            return line + 1;
        }
        function polyline(ctx, xs, ys, color, width, dash) {
            ctx.strokeStyle = color; ctx.lineWidth = width; ctx.setLineDash(dash || []);
            ctx.beginPath();
            let on = false;
            for (let i = 0; i < xs.length; i++) {
                if (!isFinite(ys[i])) { on = false; continue; }
                if (!on) ctx.moveTo(xs[i], ys[i]); else ctx.lineTo(xs[i], ys[i]);
                on = true;
            }
            ctx.stroke(); ctx.setLineDash([]); ctx.lineWidth = 1;
        }

        function drawImages(c) {
            const { ctx, w, h } = cvImg, L = imgLayout(w);
            ctx.clearRect(0, 0, w, h);
            ctx.font = `600 ${c.font}`;
            ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high';
            ctx.drawImage(offIn, L.a.x, L.a.y, L.p, L.p);
            ctx.drawImage(offOut, L.b.x, L.b.y, L.p, L.p);
            ctx.strokeStyle = c.line; ctx.strokeRect(L.a.x + 0.5, L.a.y + 0.5, L.p - 1, L.p - 1); ctx.strokeRect(L.b.x + 0.5, L.b.y + 0.5, L.p - 1, L.p - 1);
            ctx.font = c.font;
            text(ctx, P.sn > 0 ? 'Input s, with noise' : 'Input s', L.a.x, L.a.y - 11, 'left', 'middle', c.ink);
            const outTitle = { drive: 'Drive g (linear stage)', onoff: 'ON and OFF, θ = 0', rank: 'Rank of g (Laughlin)' }[P.view];
            text(ctx, outTitle, L.b.x, L.b.y - 11, 'left', 'middle', c.ink);
            if (P.view === 'onoff') {
                const sw = (x, col, lab) => { ctx.fillStyle = col; ctx.fillRect(x, L.b.y + L.p - 16, 9, 9); text(ctx, lab, x + 12, L.b.y + L.p - 11, 'left', 'middle', c.ink); };
                ctx.fillStyle = c.surface; ctx.globalAlpha = 0.85; ctx.fillRect(L.b.x + 3, L.b.y + L.p - 21, 74, 19); ctx.globalAlpha = 1;
                sw(L.b.x + 7, c.accent, 'ON'); sw(L.b.x + 40, c.second, 'OFF');
            }
            drawHist(ctx, L, c);
        }

        function drawHist(ctx, L, c) {
            const hb = L.hist;
            const rank = P.view === 'rank' && R.rankStats;
            const items = [{ label: 'input', color: c.muted, width: 1.4 }, { label: 'drive g', color: c.accent }];
            if (rank) items.push({ label: 'rank', color: c.second, width: 1.6 });
            items.push({ label: 'Gaussian', color: c.muted, dash: [3, 3], width: 1 });
            const lines = titleLegend(ctx, 'Histograms', items, hb.x, hb.y - 11, hb.w, c, true);
            const by = hb.y + (lines - 1) * LINE + 8;
            const box = { x: hb.x + 44, y: by, w: hb.w - 50, h: hb.y + hb.h - by - 34 };
            const yMin = -5, yMax = 0;
            const ax = D.axes(ctx, box, { xmin: -HLIM, xmax: HLIM, ymin: yMin, ymax: yMax, xticks: [-6, -3, 0, 3, 6], yticks: [-4, -2, 0], yfmt: pow10, xfmt: v => v === 0 ? '0' : (v < 0 ? '−' : '') + Math.abs(v) });
            ctx.font = c.font;
            text(ctx, 'value / SD', box.x + box.w / 2, box.y + box.h + 22, 'center', 'top', c.muted);
            vlabel(ctx, 'density', hb.x + 8, box.y + box.h / 2, c.muted);
            const bw = 2 * HLIM / HB, clampY = v => Math.max(yMin, Math.min(yMax, v));
            ctx.save(); ctx.beginPath(); ctx.rect(box.x, box.y, box.w, box.h); ctx.clip();
            const step = (hist, color, width) => {
                ctx.strokeStyle = color; ctx.lineWidth = width; ctx.beginPath();
                let started = false;
                for (let b = 0; b < HB; b++) {
                    const y = hist[b] > 0 ? ax.y(clampY(Math.log10(hist[b]))) : ax.y(yMin) + 2;
                    const xa = ax.x(-HLIM + b * bw), xb = ax.x(-HLIM + (b + 1) * bw);
                    if (!started) { ctx.moveTo(xa, y); started = true; } else ctx.lineTo(xa, y);
                    ctx.lineTo(xb, y);
                }
                ctx.stroke(); ctx.lineWidth = 1;
            };
            const gx = [], gy = [];
            for (let i = 0; i <= 120; i++) { const z = -HLIM + i * 2 * HLIM / 120; gx.push(ax.x(z)); gy.push(ax.y(clampY(Math.log10(Math.exp(-z * z / 2) / Math.sqrt(2 * Math.PI))))); }
            polyline(ctx, gx, gy, c.muted, 1, [3, 3]);
            step(R.inStats.hist, c.muted, 1.4);
            step(R.outStats.hist, c.accent, 1.8);
            if (rank) step(R.rankStats.hist, c.second, 1.6);
            ctx.restore();
        }

        // Shared log-frequency axis for the spectrum and gain plots.
        function logF(box) { return { xmin: Math.log10(FMIN), xmax: Math.log10(FMAX) }; }
        function freqTicks(w) { return (w < 300 ? [0.01, 0.1, 0.5] : fTicks).filter(f => f >= FMIN).map(Math.log10); }
        function shadeBand(ctx, ax, box, c) {
            if (!R.band) return;
            const x0 = ax.x(Math.log10(R.band.lo)), x1 = ax.x(Math.log10(R.band.hi));
            ctx.fillStyle = c.accentSoft; ctx.fillRect(x0, box.y, x1 - x0, box.h);
        }

        function drawSpectrum(c) {
            const { ctx, w, h } = cvSpec;
            ctx.clearRect(0, 0, w, h);
            ctx.font = c.font;
            const items = [{ label: 'input', color: c.muted, width: 1.4 }, { label: 'output g', color: c.accent }, { label: `fit, slope −${R.alpha.toFixed(2)}`, color: c.ink, dash: [2, 3], width: 1 }];
            if (P.sn > 0) items.push({ label: 'noise N²', color: c.second, dash: [5, 4], width: 1.2 });
            if (R.band) items.push({ label: 'flat band', color: c.accentSoft, width: 8 });
            const lines = titleLegend(ctx, 'Power spectrum', items, 0, 8, w, c, true);
            const by = 8 + (lines - 1) * LINE + 16;
            const box = { x: 52, y: by, w: w - 62, h: h - by - 44 };
            const all = [...R.inSpec, ...R.outSpec].map(q => q.p).filter(p => p > 0).map(Math.log10);
            let ymax = Math.ceil(Math.max(...all)), ymin = Math.floor(Math.min(...all));
            ymin = Math.max(ymin, ymax - 8);
            const yt = []; const ystep = ymax - ymin > 5 ? 2 : 1;
            for (let e = ymax; e >= ymin; e -= ystep) yt.push(e);
            const xr = logF(box);
            const ax = D.axes(ctx, box, { ...xr, ymin, ymax, xticks: freqTicks(box.w), yticks: yt, grid: true, xfmt: v => fLabel(+Math.pow(10, v).toPrecision(1)), yfmt: pow10 });
            ctx.save(); ctx.beginPath(); ctx.rect(box.x, box.y, box.w, box.h); ctx.clip();
            shadeBand(ctx, ax, box, c);
            if (P.sn > 0) {
                const y = ax.y(Math.log10(P.sn * P.sn));
                polyline(ctx, [box.x, box.x + box.w], [y, y], c.second, 1.2, [5, 4]);
            }
            // The fitted line on the clean image, over the fit range.
            const fl = [FIT_LO, FIT_HI].map(Math.log10);
            polyline(ctx, fl.map(ax.x), fl.map(x => ax.y(Math.log10(R.A) - R.alpha * x)), c.ink, 1, [2, 3]);
            const series = (pts, color, width) => {
                const xs = pts.map(q => ax.x(Math.log10(q.f))), ys = pts.map(q => q.p > 0 ? ax.y(Math.max(ymin - 1, Math.log10(q.p))) : NaN);
                polyline(ctx, xs, ys, color, width);
                ctx.fillStyle = color;
                for (let i = 0; i < xs.length; i++) if (isFinite(ys[i])) { ctx.beginPath(); ctx.arc(xs[i], ys[i], 2, 0, 2 * Math.PI); ctx.fill(); }
            };
            series(R.inSpec, c.muted, 1.4);
            series(R.outSpec, c.accent, 1.8);
            ctx.restore();
            text(ctx, 'spatial frequency (cycles per pixel)', box.x + box.w / 2, box.y + box.h + 24, 'center', 'top', c.muted);
            vlabel(ctx, 'power (contrast² px²)', 9, box.y + box.h / 2, c.muted);
        }

        function drawGain(c) {
            const { ctx, w, h } = cvGain;
            ctx.clearRect(0, 0, w, h);
            ctx.font = c.font;
            const gItems = [{ label: 'gain', color: c.accent }, { label: `∝ f^${(R.alpha / 2).toFixed(2)}`, color: c.ink, dash: [2, 3], width: 1 }];
            if (R.fstar && R.fstar > FMIN && R.fstar < FMAX) gItems.push({ label: 'f*', color: c.second, dash: [4, 3], width: 1.2 });
            const kItems = [{ label: 'kernel', color: c.accent }, { label: '× 10', color: c.second, dash: [4, 3], width: 1.2 }];
            const kTitle = 'Kernel, a slice through its center';
            const gl1 = titleLegend(ctx, 'Filter gain', gItems, 0, 8, w, c, true);
            const kl = titleLegend(ctx, kTitle, kItems, 0, 0, w, c, false);
            const ty = 8 + (gl1 - 1) * LINE + 16;
            const top = { x: 52, y: ty, w: w - 62, h: Math.round((h - ty) * 0.56) - 40 };
            const kMid = top.y + top.h + 50;
            const by = kMid + (kl - 1) * LINE + 14;
            const bot = { x: 52, y: by, w: w - 62, h: h - by - 24 };
            const gl = R.gainCurve.map(g => Math.abs(g) > 0 ? Math.log10(Math.abs(g)) : -Infinity);
            const fin = gl.filter(isFinite);
            const ymax = Math.ceil(Math.max(...fin) + 0.05), ymin = Math.max(ymax - 4, Math.floor(Math.min(...fin)));
            const yt = []; for (let e = ymax; e >= ymin; e--) yt.push(e);
            const ax = D.axes(ctx, top, { ...logF(top), ymin, ymax, xticks: freqTicks(top.w), yticks: yt, grid: true, xfmt: v => fLabel(+Math.pow(10, v).toPrecision(1)), yfmt: pow10 });
            ctx.save(); ctx.beginPath(); ctx.rect(top.x, top.y, top.w, top.h); ctx.clip();
            shadeBand(ctx, ax, top, c);
            // Reference line proportional to f^(alpha/2), through the gain at the middle of the band.
            const fRef = R.band ? Math.sqrt(R.band.lo * R.band.hi) : 0.03;
            let iRef = 0; fGrid.forEach((f, i) => { if (Math.abs(Math.log(f / fRef)) < Math.abs(Math.log(fGrid[iRef] / fRef))) iRef = i; });
            const g0 = gl[iRef];
            if (isFinite(g0)) {
                const xs = [fGrid[0], fGrid[FG - 1]].map(Math.log10);
                polyline(ctx, xs.map(ax.x), xs.map(x => ax.y(g0 + R.alpha / 2 * (x - Math.log10(fGrid[iRef])))), c.ink, 1, [2, 3]);
            }
            const xs = fGrid.map(f => ax.x(Math.log10(f)));
            polyline(ctx, xs, gl.map(v => isFinite(v) ? ax.y(Math.max(ymin - 0.5, v)) : NaN), c.accent, 1.8);
            if (R.fstar && R.fstar > FMIN && R.fstar < FMAX) {
                const x = ax.x(Math.log10(R.fstar));
                polyline(ctx, [x, x], [top.y, top.y + top.h], c.second, 1.2, [4, 3]);
            }
            ctx.restore();
            text(ctx, 'spatial frequency (cycles per pixel)', top.x + top.w / 2, top.y + top.h + 22, 'center', 'top', c.muted);
            vlabel(ctx, '|gain|', 9, top.y + top.h / 2, c.muted);

            // Kernel slice
            titleLegend(ctx, kTitle, kItems, 0, kMid, w, c, true);
            const K = R.kernel.k, kmin = Math.min(...K);
            const ylo = Math.min(-0.25, kmin * 1.15);
            const kx = D.axes(ctx, bot, { xmin: -KX, xmax: KX, ymin: ylo, ymax: 1.05, xticks: [-24, -12, 0, 12, 24], yticks: [0, 1], xfmt: v => v === 0 ? '0' : v === 24 ? '24 px' : (v < 0 ? '−' : '') + Math.abs(v), yfmt: v => String(v) });
            const y0 = kx.y(0);
            ctx.strokeStyle = c.line; ctx.beginPath(); ctx.moveTo(bot.x, y0); ctx.lineTo(bot.x + bot.w, y0); ctx.stroke();
            const px = [], py = [];
            const ext = Math.min(KX, R.kernel.extent);
            for (let x = -KX; x <= KX; x++) { px.push(kx.x(x)); py.push(Math.abs(x) <= ext ? kx.y(K[Math.abs(x)]) : y0); }
            // The same slice magnified ten times, so the shallow surround shows.
            ctx.save(); ctx.beginPath(); ctx.rect(bot.x, bot.y, bot.w, bot.h); ctx.clip();
            const pz = [];
            for (let x = -KX; x <= KX; x++) pz.push(Math.abs(x) <= ext ? kx.y(Math.max(ylo, Math.min(1.05, 10 * K[Math.abs(x)]))) : y0);
            polyline(ctx, px, pz, c.second, 1.2, [4, 3]);
            ctx.restore();
            polyline(ctx, px, py, c.accent, 1.6);
            ctx.fillStyle = c.accent;
            for (let i = 0; i < px.length; i++) { ctx.beginPath(); ctx.arc(px[i], py[i], 1.6, 0, 2 * Math.PI); ctx.fill(); }
            vlabel(ctx, 'k / peak', 9, bot.y + bot.h / 2, c.muted);
        }

        function draw() {
            const c = D.colors();
            drawImages(c); drawSpectrum(c); drawGain(c);
        }
        // Size or color scheme changed: redraw, unless a recompute is under way
        // (it draws when it finishes).
        D.onChange(() => { if (R.outStats && next >= STEPS.length) { if (P.view === 'onoff') renderOutput(); draw(); } });

        syncSliders();
        schedule(0, false);

        // For checking from the console or a test.
        window.DemoA4 = {
            get params() { return { ...P }; },
            get results() { return R; },
            get timing() { return { ...timing }; },
            // Compare the rank image with ranks from a full sort.
            checkRank() {
                const s = Float64Array.from(G).sort();
                let err = 0;
                for (let i = 0; i < NN; i++) {
                    let lo = 0, hi = NN;
                    while (lo < hi) { const m = (lo + hi) >> 1; if (s[m] <= G[i]) lo = m + 1; else hi = m; }
                    err = Math.max(err, Math.abs(lo / NN - RANK[i]));
                }
                return err;
            },
            leaves: LEAVES,
            // Compare the three-term window shortcut with a direct FFT of the windowed output.
            checkWindow() {
                const h = x => 0.5 * (1 - Math.cos(2 * Math.PI * x / N));
                let m = 0, hs = 0;
                for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { m += h(x) * h(y) * G[y * N + x]; hs += h(x) * h(y); }
                m /= hs;
                const re = new Float64Array(NN), im = new Float64Array(NN);
                for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) re[y * N + x] = h(x) * h(y) * (G[y * N + x] - m);
                fft2(re, im, false);
                let err = 0, ref = 0;
                for (let i = 0; i < NN; i++) { err = Math.max(err, Math.hypot(re[i] - WGr[i], im[i] - WGi[i])); ref = Math.max(ref, Math.hypot(re[i], im[i])); }
                return { relErr: err / ref, sumH: hs, H_SUM };
            },
            time(level) { const t0 = performance.now(); compute(level); draw(); return performance.now() - t0; },
        };
    }
})();
