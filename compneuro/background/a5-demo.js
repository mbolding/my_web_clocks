/*
 * A5 "Try it": the page's three stages, from sound to direction.
 *
 * Sound. 120 ms at 48 kHz (5760 samples), with 5 ms raised-cosine ramps,
 * scaled to a peak of 1: a synthetic vowel (a 120 Hz pulse train shaped by
 * five formant resonances, 730 to 3750 Hz, falling 3 dB per octave),
 * band-limited Gaussian noise (100 Hz to 4 kHz) at the vowel's RMS level, a
 * pure tone 10 dB below the vowel's strongest harmonic, or the reader's own
 * voice. The right
 * ear hears the sound delayed by the ITD from Woodworth's formula, done in the
 * frequency domain (multiply by exp(-i 2 pi f tau) on a zero-padded 8192-point
 * FFT), so the delay is not rounded to a sample. Optional background noise is
 * independent in each ear and is not delayed.
 *
 * Stage 1. 32 gammatone filters, order 4, ERB-spaced from 100 Hz to 4 kHz,
 * b = 1.019 ERB(fc), each scaled to a gain of 1 at fc. The filter is the exact
 * sampled impulse response t^3 exp(-2 pi b t) cos(2 pi fc t), run as a
 * recursion: the z-transform of k^3 a^k is
 * (a z^-1 + 4 a^2 z^-2 + a^3 z^-3) / (1 - a z^-1)^4 with a complex.
 *
 * Stage 2. Half-wave rectify, then four first-order low-pass stages with a
 * 3 kHz cutoff each (the hair cell membrane), then
 * r = min(250, r_sp + G * lowpassed), with r_sp = 10 spikes/s and G = 4000
 * spikes/s per unit. Each fiber fires in a time step with probability r dt and
 * not for 1 ms after a spike; this is drawn exactly by summing
 * -ln(1 - r dt) along time and firing where the sum passes an exponential
 * random number. Every fiber in every ear has its own random numbers, unless
 * the reader picks the "shared" bug.
 *
 * Stage 3. 67 coincidence detectors with internal delays of -33 to +33
 * samples (-0.69 to +0.69 ms). Detector k counts pairs of left and right
 * spikes from the same channel with |tL + delta_k - tR| < w, exactly as the
 * page's sum over i, j. The counts are summed over the chosen channels, the
 * peak is refined with a parabola through it and its two neighbors, and the
 * ITD is turned into an azimuth by inverting Woodworth's formula from a table.
 *
 * The sweep (estimated against true direction) runs 13 directions, 3 runs
 * each, and is spread over animation frames. The filtered right ear for each
 * direction is cached, so changing the fibers, the window or the channels only
 * redraws spikes and counts.
 *
 * Plain canvas, no libraries, nothing fetched. The microphone is used only
 * after the reader presses the button; the recording stays in this page.
 */
(function () {
    'use strict';
    Demo.mount('demo-a5', init);

    function init(root, D) {
        const $ = s => root.querySelector(s);

        // ---- Constants: the page's starting values
        const FS = 48000, DT = 1 / FS;
        const N = 5760;                       // 120 ms
        const M = 8192;                       // FFT length, zero padding for the delay
        const ONSET = 48, RAMP = 240;         // sound starts at 1 ms, 5 ms ramps
        const NCH = 32, FLO = 100, FHI = 4000, ORDER = 4;
        const R_MAX = 250, REF = 48;
        const R_SP = 10, GAIN = 4000;     // spikes/s, spikes/s, spikes/s per unit, samples (1 ms)
        const LP_FC = 3000;
        const DM = 33, K = 2 * DM + 1;        // detectors at -33..33 samples
        const HEAD_A = 0.0875, SOUND_C = 343;
        const AC = HEAD_A / SOUND_C;          // s
        const ITD_MAX = AC * (Math.PI / 2 + 1);
        const SPLIT = 1500;                   // Hz, for the channel choice
        const SWEEP_AZ = []; for (let a = -90; a <= 90; a += 15) SWEEP_AZ.push(a);
        const NSW = SWEEP_AZ.length, RUNS = 3;
        const WIN0 = Math.round(0.070 * FS), WIN = Math.round(0.020 * FS);   // the cochleagram shows 70 to 90 ms
        const F0 = 120;                       // vowel pitch, Hz: a period of exactly 400 samples

        // ---- Channels
        const erbNum = f => 21.4 * Math.log10(4.37 * f / 1000 + 1);
        const erbNumInv = e => (Math.pow(10, e / 21.4) - 1) * 1000 / 4.37;
        const ERB = f => 24.7 * (4.37 * f / 1000 + 1);
        const fc = [];
        for (let k = 0; k < NCH; k++) fc.push(erbNumInv(erbNum(FLO) + (erbNum(FHI) - erbNum(FLO)) * k / (NCH - 1)));
        // Gammatone coefficients: pole a = exp((-2 pi b + i 2 pi fc) dt), gain 1 at fc.
        const GT = fc.map(f => {
            const b = 1.019 * ERB(f), m = Math.exp(-2 * Math.PI * b * DT), th = 2 * Math.PI * f * DT;
            const ar = m * Math.cos(th), ai = m * Math.sin(th);
            const a2r = ar * ar - ai * ai, a2i = 2 * ar * ai;
            const a3r = a2r * ar - a2i * ai, a3i = a2r * ai + a2i * ar;
            const g = c => {   // transfer function of the complex filter with pole c at omega = th
                const zr = Math.cos(-th), zi = Math.sin(-th);    // z^-1
                const mul = (x, y) => [x[0] * y[0] - x[1] * y[1], x[0] * y[1] + x[1] * y[0]];
                const z1 = [zr, zi], z2 = mul(z1, z1), z3 = mul(z2, z1);
                const c2 = mul(c, c), c3 = mul(c2, c);
                const n1 = mul(c, z1), n2 = mul(c2, z2), n3 = mul(c3, z3);
                const num = [n1[0] + 4 * n2[0] + n3[0], n1[1] + 4 * n2[1] + n3[1]];
                const d1 = mul(c, z1), d = [1 - d1[0], -d1[1]], d2 = mul(d, d), d4 = mul(d2, d2);
                const den = d4[0] * d4[0] + d4[1] * d4[1];
                return [(num[0] * d4[0] + num[1] * d4[1]) / den, (num[1] * d4[0] - num[0] * d4[1]) / den];
            };
            const h1 = g([ar, ai]), h2 = g([ar, -ai]);
            const scale = 1 / Math.hypot((h1[0] + h2[0]) / 2, (h1[1] + h2[1]) / 2);
            return { fc: f, b, ar, ai, a2r, a2i, a3r, a3i, scale };
        });
        const LP_ALPHA = 1 - Math.exp(-2 * Math.PI * LP_FC * DT);

        // ---- Woodworth: ITD from azimuth (degrees, + is left) and its inverse by table
        const itdOf = deg => { const t = deg * Math.PI / 180; return AC * (t + Math.sin(t)); };
        const WT = 9001, wTab = new Float64Array(WT);
        for (let i = 0; i < WT; i++) wTab[i] = itdOf(90 * i / (WT - 1));
        function azOf(itd) {
            const s = Math.sign(itd), x = Math.min(Math.abs(itd), ITD_MAX);
            let lo = 0, hi = WT - 1;
            while (hi - lo > 1) { const mid = (lo + hi) >> 1; if (wTab[mid] < x) lo = mid; else hi = mid; }
            const f = (x - wTab[lo]) / ((wTab[hi] - wTab[lo]) || 1);
            return s * 90 * (lo + f) / (WT - 1);
        }

        // ---- FFT, radix 2, in place
        const rev = new Uint32Array(M), cosT = new Float64Array(M / 2), sinT = new Float64Array(M / 2);
        for (let i = 0, bits = Math.log2(M); i < M; i++) { let r = 0; for (let b = 0, x = i; b < bits; b++, x >>= 1) r = (r << 1) | (x & 1); rev[i] = r; }
        for (let i = 0; i < M / 2; i++) { cosT[i] = Math.cos(2 * Math.PI * i / M); sinT[i] = Math.sin(2 * Math.PI * i / M); }
        function fft(re, im, inv) {
            const sg = inv ? 1 : -1;
            for (let i = 0; i < M; i++) {
                const j = rev[i];
                if (j > i) { let t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; }
            }
            for (let size = 2; size <= M; size <<= 1) {
                const half = size >> 1, step = M / size;
                for (let i = 0; i < M; i += size) {
                    for (let j = i, k = 0; j < i + half; j++, k += step) {
                        const l = j + half, c = cosT[k], s = sg * sinT[k];
                        const tr = re[l] * c - im[l] * s, ti = re[l] * s + im[l] * c;
                        re[l] = re[j] - tr; im[l] = im[j] - ti; re[j] += tr; im[j] += ti;
                    }
                }
            }
            if (inv) for (let i = 0; i < M; i++) { re[i] /= M; im[i] /= M; }
        }
        const binHz = k => (k <= M / 2 ? k : k - M) * FS / M;

        // ---- Parameters, read from the markup's defaults
        const P = { sound: 'vowel', chan: 'all', noise: 'indep', az: 30, fibers: 10, w: 75, snr: 31, tone: 1000, seed: 1 };
        const snrText = v => v >= 31 ? 'none' : `${v} dB`;
        const azText = v => v === 0 ? 'straight ahead' : `${Math.abs(v)}° ${v > 0 ? 'left' : 'right'}`;
        const usUnit = s => `${s < 0 ? '−' : s > 0 ? '+' : ''}${Math.abs(Math.round(s * 1e6))} µs`;
        const sl = {
            az: D.slider(root, 'demo-a5-az', v => `${azText(v)} (${usUnit(itdOf(v))})`, v => { P.az = v; touch('az'); }),
            fibers: D.slider(root, 'demo-a5-fibers', v => String(v), v => { P.fibers = v; touch('spikes'); }),
            w: D.slider(root, 'demo-a5-w', v => `${v} µs`, v => { P.w = v; touch('spikes'); }),
            snr: D.slider(root, 'demo-a5-snr', snrText, v => { P.snr = v; touch('sound'); }),
            tone: D.slider(root, 'demo-a5-tone', v => P.sound === 'tone' ? `${v} Hz` : 'not used', v => { P.tone = v; if (P.sound === 'tone') touch('sound'); }),
        };
        for (const k of Object.keys(sl)) P[k] = sl[k].value;
        const soundSeg = D.seg($('#demo-a5-sound'), v => { P.sound = v; syncTone(); touch('sound', true); });
        const chanSeg = D.seg($('#demo-a5-chan'), v => { P.chan = v; touch('sum', true); });
        const noiseSeg = D.seg($('#demo-a5-noise'), v => { P.noise = v; touch('spikes', true); });
        P.sound = soundSeg.value || P.sound; P.chan = chanSeg.value || P.chan; P.noise = noiseSeg.value || P.noise;
        function syncTone() { sl.tone.input.disabled = P.sound !== 'tone'; sl.tone.set(sl.tone.value); }
        $('#demo-a5-new').addEventListener('click', () => {
            P.seed++;
            // The vowel and the tone are fixed; noise (the source or the background) is drawn afresh.
            touch(P.sound === 'noise' || P.snr < 31 ? 'sound' : 'spikes', true);
        });

        // ---- Sounds, one ear, length M (zero after N)
        const voice = { data: null };
        let vowelRms = 0, vowelHarm = 0;
        const TONE_REL = Math.pow(10, -10 / 20);
        function ramp(i) {
            if (i < ONSET || i >= N - ONSET) return 0;
            const a = i - ONSET, b = N - ONSET - 1 - i;
            const r = Math.min(a, b);
            return r >= RAMP ? 1 : 0.5 - 0.5 * Math.cos(Math.PI * r / RAMP);
        }
        // Formant frequencies and bandwidths (Hz) of an /a/ vowel.
        const FORMANTS = [[730, 90], [1090, 110], [2440, 170], [3300, 250], [3750, 200]];
        function formants(f) {
            // Product of the resonances, complex, each with a gain of 1 at 0 Hz.
            let re = 1, im = 0;
            for (const [F, B] of FORMANTS) {
                const x = 1 - (f / F) * (f / F), y = f * B / (F * F), d = x * x + y * y;
                const r = x / d, i = -y / d;     // 1 / (x + i y)
                const nr = re * r - im * i, ni = re * i + im * r;
                re = nr; im = ni;
            }
            return [re, im];
        }
        function makeSource() {
            const x = new Float64Array(M);
            if (P.sound === 'vowel') {
                const per = FS / F0, cyc = new Float64Array(per);
                let peakHarm = 0;
                for (let h = 1; h * F0 <= 5000; h++) {
                    const [re, im] = formants(h * F0), amp = Math.hypot(re, im) / Math.sqrt(h), ph = Math.atan2(im, re);
                    peakHarm = Math.max(peakHarm, amp);
                    for (let i = 0; i < per; i++) cyc[i] += amp * Math.cos(2 * Math.PI * h * i / per + ph);
                }
                for (let i = 0; i < N; i++) x[i] = cyc[i % per] * ramp(i);
                let pk = 0; for (let i = 0; i < per; i++) pk = Math.max(pk, Math.abs(cyc[i]));
                vowelHarm = peakHarm / pk;
            } else if (P.sound === 'tone') {
                for (let i = 0; i < N; i++) x[i] = Math.sin(2 * Math.PI * P.tone * i * DT) * ramp(i);
            } else if (P.sound === 'noise') {
                const n = bandNoise(D.rng(hash(P.seed, 101, 0, 0)));
                for (let i = 0; i < N; i++) x[i] = n[i] * ramp(i);
            } else if (P.sound === 'voice' && voice.data) {
                for (let i = 0; i < N; i++) x[i] = voice.data[i] * ramp(i);
            }
            let pk = 0; for (let i = 0; i < N; i++) pk = Math.max(pk, Math.abs(x[i]));
            if (pk > 0) for (let i = 0; i < N; i++) x[i] /= pk;
            let ss = 0, n = 0; for (let i = ONSET + RAMP; i < N - ONSET - RAMP; i++) { ss += x[i] * x[i]; n++; }
            let rms = Math.sqrt(ss / n);
            // The noise is played at the vowel's RMS level and the tone 10 dB below
            // the vowel's strongest harmonic, not at a peak of 1.
            if (vowelRms && (P.sound === 'tone' || P.sound === 'noise') && rms > 0) {
                const k = P.sound === 'noise' ? vowelRms / rms : vowelHarm * TONE_REL;
                for (let i = 0; i < N; i++) x[i] *= k;
                rms *= k;
            }
            return { x, rms };
        }
        // Gaussian noise, flat from 100 Hz to 4 kHz, unit RMS, length M.
        function bandNoise(rand) {
            const gz = D.gauss(rand), re = new Float64Array(M), im = new Float64Array(M);
            for (let k = 1; k < M / 2; k++) {
                const f = binHz(k);
                if (f < 100 || f > 4000) continue;
                re[k] = gz(); im[k] = gz(); re[M - k] = re[k]; im[M - k] = -im[k];
            }
            fft(re, im, true);
            let ss = 0; for (let i = 0; i < M; i++) ss += re[i] * re[i];
            const s = 1 / Math.sqrt(ss / M);
            for (let i = 0; i < M; i++) re[i] *= s;
            return re;
        }

        // ---- State
        const S = {
            src: null, specR: new Float64Array(M), specI: new Float64Array(M),
            bgL: null, bgR: null,
            HL: new Float64Array(NCH * (N + 1)), HR: new Float64Array(NCH * (N + 1)),
            rateWin: new Float32Array(NCH * WIN), meanRate: new Float64Array(NCH),
            main: null,           // { spikesL: [[t, fiber]...] per channel, counts, ... }
            sweepH: new Float32Array(NSW * NCH * (N + 1)),
            sweepFilt: new Array(NSW).fill(false), sweepRun: new Array(NSW).fill(false),
            sweepCounts: [], sweepEst: [], sweepStale: new Array(NSW).fill(true),
        };
        for (let i = 0; i < NSW; i++) { S.sweepCounts.push([]); S.sweepEst.push([]); }
        const tre = new Float64Array(M), tim = new Float64Array(M);

        function hash(a, b, c, d) {
            let h = 0x9e3779b9 ^ Math.imul(a | 0, 0x85ebca6b);
            for (const v of [b, c, d]) { h = Math.imul(h ^ (v | 0), 0xc2b2ae35); h ^= h >>> 15; h = Math.imul(h, 0x27d4eb2f); h ^= h >>> 13; }
            return h >>> 0;
        }

        // Level "sound": the source spectrum and the background noise of each ear.
        function stageSound() {
            S.src = makeSource();
            S.specR.set(S.src.x); S.specI.fill(0);
            fft(S.specR, S.specI, false);
            if (P.snr < 31) {
                const sd = S.src.rms * Math.pow(10, -P.snr / 20);
                S.bgL = bandNoise(D.rng(hash(P.seed, 202, 1, 0))).map(v => v * sd);
                S.bgR = bandNoise(D.rng(hash(P.seed, 202, 2, 0))).map(v => v * sd);
            } else { S.bgL = S.bgR = null; }
        }
        // The sound at one ear, delayed by tau seconds, plus that ear's noise.
        function earSignal(tau, bg) {
            for (let k = 0; k < M; k++) {
                const f = binHz(k);
                if (k === M / 2) { tre[k] = 0; tim[k] = 0; continue; }
                const ph = -2 * Math.PI * f * tau, c = Math.cos(ph), s = Math.sin(ph);
                tre[k] = S.specR[k] * c - S.specI[k] * s; tim[k] = S.specR[k] * s + S.specI[k] * c;
            }
            fft(tre, tim, true);
            const x = new Float64Array(N);
            for (let i = 0; i < N; i++) x[i] = tre[i] + (bg ? bg[i] : 0);
            return x;
        }
        // Stages 1 and 2 for one ear: the cumulative hazard of every channel.
        // H[off + i] = sum over steps j < i of -ln(1 - r_j dt).
        function earHazard(x, H, base, keepWindow) {
            for (let ch = 0; ch < NCH; ch++) {
                const g = GT[ch], off = base + ch * (N + 1);
                const { ar, ai, a2r, a2i, a3r, a3i, scale } = g;
                let x1 = 0, x2 = 0, x3 = 0;
                let s1r = 0, s1i = 0, s2r = 0, s2i = 0, s3r = 0, s3i = 0, s4r = 0, s4i = 0;
                let l1 = 0, l2 = 0, l3 = 0, l4 = 0, cum = 0, rsum = 0;
                H[off] = 0;
                for (let i = 0; i < N; i++) {
                    const ur = ar * x1 + 4 * a2r * x2 + a3r * x3, ui = ai * x1 + 4 * a2i * x2 + a3i * x3;
                    x3 = x2; x2 = x1; x1 = x[i];
                    let tr = ur + ar * s1r - ai * s1i, ti = ui + ar * s1i + ai * s1r; s1r = tr; s1i = ti;
                    tr = s1r + ar * s2r - ai * s2i; ti = s1i + ar * s2i + ai * s2r; s2r = tr; s2i = ti;
                    tr = s2r + ar * s3r - ai * s3i; ti = s2i + ar * s3i + ai * s3r; s3r = tr; s3i = ti;
                    tr = s3r + ar * s4r - ai * s4i; ti = s3i + ar * s4i + ai * s4r; s4r = tr; s4i = ti;
                    const y = s4r * scale, rect = y > 0 ? y : 0;
                    l1 += LP_ALPHA * (rect - l1); l2 += LP_ALPHA * (l1 - l2); l3 += LP_ALPHA * (l2 - l3); l4 += LP_ALPHA * (l3 - l4);
                    let r = R_SP + GAIN * l4; if (r > R_MAX) r = R_MAX;
                    const p = r * DT;
                    cum += p + p * p * (0.5 + p / 3);
                    H[off + i + 1] = cum;
                    rsum += r;
                    if (keepWindow && i >= WIN0 && i < WIN0 + WIN) S.rateWin[ch * WIN + i - WIN0] = r;
                }
                if (keepWindow) S.meanRate[ch] = rsum / N;
            }
        }
        function stageLeft() { earHazard(earSignal(0, S.bgL), S.HL, 0, true); }
        function stageRight() { earHazard(earSignal(itdOf(P.az), S.bgR), S.HR, 0, false); }

        // Spikes of one fiber from a cumulative hazard; push [t, fiber] or t.
        // The walk starts at sample a0, the same time before the sound reaches
        // this ear in both ears (see runTrial).
        function fiberSpikes(H, off, rand, out, fiber, a0) {
            let a = a0 || 0;
            const end = H[off + N];
            while (a < N) {
                const target = H[off + a] - Math.log(1 - rand());
                if (end <= target) break;
                let lo = a, hi = N - 1;           // smallest j with H[j + 1] > target
                while (lo < hi) { const mid = (lo + hi) >> 1; if (H[off + mid + 1] > target) hi = mid; else lo = mid + 1; }
                out.push(lo, fiber);
                a = lo + REF;
            }
        }
        // One run: spikes in both ears and the detector counts of every channel.
        // Returns counts (NCH x K) and, if wanted, the left spikes with fiber numbers.
        const pooledL = new Int32Array(40 * 200), pooledR = new Int32Array(40 * 200);
        // Each ear's fibers start the same time before the sound reaches that ear
        // (1 ms for the lagging ear, less for the leading one), so the
        // lagging ear does not gather extra spontaneous hazard while it waits.
        // Otherwise, with shared random numbers, that extra hazard shifts every
        // right-ear spike toward zero lag and the bug looks worse, not better.
        // In the independent case this drops at most 0.7 ms of spontaneous firing.
        function runTrial(HL, offL, HR, offR, seed, keep, itd) {
            const counts = new Float64Array(NCH * K);
            const lag = Math.round(itd / DT), a0L = Math.max(0, -lag), a0R = Math.max(0, lag);
            const wS = P.w * 1e-6 / DT, reach = DM + Math.ceil(wS);
            const shared = P.noise === 'shared';
            const keepL = keep ? [] : null;
            let nL = 0;
            const tmp = [];
            for (let ch = 0; ch < NCH; ch++) {
                tmp.length = 0;
                for (let f = 0; f < P.fibers; f++) fiberSpikes(HL, offL + ch * (N + 1), D.rng(hash(seed, 1, ch, f)), tmp, f, a0L);
                const L = sortedTimes(tmp, pooledL);
                nL += L.length;
                if (keep) keepL.push(tmp.slice());
                tmp.length = 0;
                for (let f = 0; f < P.fibers; f++) fiberSpikes(HR, offR + ch * (N + 1), D.rng(hash(seed, shared ? 1 : 2, ch, f)), tmp, f, a0R);
                const R = sortedTimes(tmp, pooledR);
                const base = ch * K;
                let j0 = 0;
                for (let i = 0; i < L.length; i++) {
                    const tl = L[i];
                    while (j0 < R.length && R[j0] < tl - reach) j0++;
                    for (let j = j0; j < R.length; j++) {
                        const d = R[j] - tl;
                        if (d > reach) break;
                        let lo = Math.floor(d - wS) + 1, hi = Math.ceil(d + wS) - 1;
                        if (lo < -DM) lo = -DM; if (hi > DM) hi = DM;
                        for (let k = lo; k <= hi; k++) counts[base + k + DM]++;
                    }
                }
            }
            return { counts, spikesL: keepL, rateL: nL / (P.fibers * NCH * N * DT) };
        }
        function sortedTimes(pairs, buf) {
            const n = pairs.length >> 1;
            const a = n <= buf.length ? buf.subarray(0, n) : new Int32Array(n);
            for (let i = 0; i < n; i++) a[i] = pairs[2 * i];
            return a.sort();
        }

        const chanOn = ch => P.chan === 'all' || (P.chan === 'low' ? fc[ch] < SPLIT : fc[ch] >= SPLIT);
        function estimate(counts) {
            const tot = new Float64Array(K);
            let nch = 0;
            for (let ch = 0; ch < NCH; ch++) {
                if (!chanOn(ch)) continue;
                nch++;
                for (let k = 0; k < K; k++) tot[k] += counts[ch * K + k];
            }
            let m = 0; for (let k = 1; k < K; k++) if (tot[k] > tot[m]) m = k;
            let sum = 0; for (let k = 0; k < K; k++) sum += tot[k];
            if (!(tot[m] > 0)) return { tot, itd: null, az: null, sum, nch, edge: false };
            // A flat top (several detectors tied at the maximum, as happens when
            // every spike has a perfect partner and the 2w window turns each pair
            // into a box) is read at its middle, not at its first detector.
            let m2 = m; while (m2 + 1 < K && tot[m2 + 1] === tot[m]) m2++;
            let off = 0;
            if (m2 > m) off = (m2 - m) / 2;
            else if (m > 0 && m < K - 1) {
                const a = tot[m - 1], b = tot[m], c = tot[m + 1], den = a - 2 * b + c;
                if (den < 0) off = 0.5 * (a - c) / den;
            }
            const itd = (m - DM + off) * DT;
            return { tot, itd, az: azOf(itd), sum, nch, edge: m === 0 || m === K - 1 };
        }

        function stageSpikes() {
            const t = runTrial(S.HL, 0, S.HR, 0, hash(P.seed, 7, 0, 0), true, itdOf(P.az));
            S.main = t;
        }
        function stageSum() {
            S.main.est = estimate(S.main.counts);
            S.main.vs = P.sound === 'tone' ? vectorStrength() : null;
        }
        // Vector strength of the left ear's pooled spikes at the tone frequency,
        // in the channel nearest the tone, leaving out the first 10 ms.
        function vectorStrength() {
            let ch = 0; for (let k = 1; k < NCH; k++) if (Math.abs(Math.log(fc[k] / P.tone)) < Math.abs(Math.log(fc[ch] / P.tone))) ch = k;
            const sp = S.main.spikesL[ch];
            let c = 0, s = 0, n = 0;
            for (let i = 0; i < sp.length; i += 2) {
                if (sp[i] < 480) continue;
                const ph = 2 * Math.PI * P.tone * sp[i] * DT;
                c += Math.cos(ph); s += Math.sin(ph); n++;
            }
            return { ch, n, vs: n ? Math.hypot(c, s) / n : null };
        }

        // Sweep steps
        function sweepFilter(i) {
            earHazard(earSignal(itdOf(SWEEP_AZ[i]), S.bgR), S.sweepH, i * NCH * (N + 1), false);
            S.sweepFilt[i] = true;
        }
        function sweepTrials(i) {
            const res = [];
            for (let r = 0; r < RUNS; r++) res.push(runTrial(S.HL, 0, S.sweepH, i * NCH * (N + 1), hash(P.seed, 11, i, r), false, itdOf(SWEEP_AZ[i])).counts);
            S.sweepCounts[i] = res;
            S.sweepRun[i] = true;
            S.sweepEst[i] = res.map(c => estimate(c));
            S.sweepStale[i] = false;
        }
        function sweepResum() {
            for (let i = 0; i < NSW; i++) if (S.sweepRun[i]) S.sweepEst[i] = S.sweepCounts[i].map(c => estimate(c));
        }
        function sweepStats() {
            let n = 0, se = 0, sa = 0;
            for (let i = 0; i < NSW; i++) for (const e of S.sweepEst[i]) {
                n++;
                if (e.itd === null) { se += Math.pow(itdOf(SWEEP_AZ[i]), 2); sa += Math.pow(SWEEP_AZ[i], 2); continue; }
                se += Math.pow(e.itd - itdOf(SWEEP_AZ[i]), 2); sa += Math.pow(e.az - SWEEP_AZ[i], 2);
            }
            return n ? { itd: Math.sqrt(se / n), az: Math.sqrt(sa / n), n } : null;
        }

        // ---- Scheduling. A change marks stages dirty; work runs one animation
        // frame at a time, about 12 ms per frame, main figure first, then the sweep.
        const dirty = { sound: true, left: true, right: true, spikes: true, sum: true, resum: false };
        let raf = 0, visible = !('IntersectionObserver' in window), announce = false, sayTimer = 0;
        const timing = {};
        function touch(level, user) {
            if (level === 'sound') {
                dirty.sound = dirty.left = dirty.right = dirty.spikes = dirty.sum = true;
                S.sweepFilt.fill(false); S.sweepRun.fill(false); S.sweepStale.fill(true);
            } else if (level === 'az') {
                dirty.right = dirty.spikes = dirty.sum = true;
            } else if (level === 'spikes') {
                dirty.spikes = dirty.sum = true;
                S.sweepRun.fill(false); S.sweepStale.fill(true);
            } else if (level === 'sum') {
                dirty.sum = true; dirty.resum = true;
            }
            announce = announce || !!user || level !== 'sum';
            if (user === false) announce = false;
            kick();
        }
        const mainBusy = () => dirty.sound || dirty.left || dirty.right || dirty.spikes || dirty.sum;
        const sweepBusy = () => S.sweepRun.some(v => !v) || dirty.resum;
        function nextTask() {
            if (dirty.sound) return ['sound', () => { stageSound(); dirty.sound = false; }];
            if (dirty.left) return ['left', () => { stageLeft(); dirty.left = false; }];
            if (dirty.right) return ['right', () => { stageRight(); dirty.right = false; }];
            if (dirty.spikes) return ['spikes', () => { stageSpikes(); dirty.spikes = false; }];
            if (dirty.sum) return ['sum', () => { stageSum(); dirty.sum = false; mainNew = true; }];
            if (dirty.resum) return ['resum', () => { sweepResum(); dirty.resum = false; sweepNew = true; }];
            const f = S.sweepFilt.indexOf(false);
            const r = S.sweepRun.findIndex((v, i) => !v && S.sweepFilt[i]);
            if (r >= 0) return ['sweepRun', () => { sweepTrials(r); sweepNew = true; }];
            if (f >= 0) return ['sweepFilter', () => sweepFilter(f)];
            return null;
        }
        let mainNew = false, sweepNew = false, started = 0;
        function kick() {
            if (!started) started = performance.now();
            if (!raf && visible && !document.hidden) raf = requestAnimationFrame(frame);
        }
        function frame() {
            raf = 0;
            if (!visible || document.hidden) return;
            const t0 = performance.now();
            let task;
            while ((task = nextTask())) {
                const t = performance.now();
                task[1]();
                timing[task[0]] = performance.now() - t;
                if (performance.now() - t0 > 12) break;
            }
            const done = !mainBusy() && !sweepBusy();
            if (mainNew && !mainBusy()) {
                mainNew = false;
                drawMain();
                timing.main = performance.now() - started;
            }
            if (sweepNew && (!D.reduceMotion || !sweepBusy())) { sweepNew = false; drawSweep(); }
            if (!mainBusy()) readout.textContent = describe();
            if (done) {
                timing.all = performance.now() - started; started = 0;
                if (announce) {
                    announce = false;
                    clearTimeout(sayTimer);
                    sayTimer = setTimeout(() => D.say(root, readout.textContent), 400);
                }
                return;
            }
            raf = requestAnimationFrame(frame);
        }
        if ('IntersectionObserver' in window) {
            new IntersectionObserver(es => { visible = es[es.length - 1].isIntersecting; if (visible) kick(); }).observe(root);
        }
        document.addEventListener('visibilitychange', () => { if (!document.hidden) kick(); });

        // ---- Text
        const readout = $('#demo-a5-readout');
        const deg = v => `${Math.abs(v).toFixed(0)}° ${v > 0.5 ? 'left' : v < -0.5 ? 'right' : ''}`.trim();
        const where = v => Math.abs(v) < 0.5 ? 'straight ahead' : `${deg(v)}`;
        const chanName = () => ({ all: 'all 32 channels', low: `the ${fc.filter(f => f < SPLIT).length} channels below 1.5 kHz`, high: `the ${fc.filter(f => f >= SPLIT).length} channels above 1.5 kHz` })[P.chan];
        function describe() {
            const m = S.main, e = m.est, true_ = itdOf(P.az);
            let t = `Source ${where(P.az)}, ITD ${usUnit(true_)}. `;
            if (e.itd === null) t += `No coincidences in ${chanName()}, so no estimate. `;
            else {
                t += `Summed over ${chanName()}, the detectors peak at ${usUnit(e.itd)}, so the circuit points ${where(e.az)}`;
                t += `: off by ${Math.abs(Math.round((e.itd - true_) * 1e6))} µs (${Math.abs(e.az - P.az).toFixed(1)}°). `;
                if (e.edge) t += 'The peak is at the end of the delay line. ';
                else if (Math.abs(e.itd) > ITD_MAX) t += `The peak lies beyond the largest ITD a head can make, ${Math.round(ITD_MAX * 1e6)} µs, so it is read as 90°. `;
            }
            t += `${Math.round(e.sum).toLocaleString('en-US')} coincidences; left fibers fired ${m.rateL.toFixed(0)} spikes/s on average. `;
            if (m.vs && m.vs.vs !== null) t += `Vector strength at ${P.tone} Hz in the ${fmtF(fc[m.vs.ch])} channel: ${m.vs.vs.toFixed(2)} (${m.vs.n} spikes). `;
            const st = !sweepBusy() ? sweepStats() : null;
            if (st) t += `Sweep of ${NSW} directions, ${RUNS} runs each: RMS error ${Math.round(st.itd * 1e6)} µs, ${st.az.toFixed(1)}°.`;
            else t += 'Sweep of 13 directions: computing.';
            if (P.noise === 'shared') t += ' Both ears share random numbers, which is a bug.';
            return t;
        }
        const fmtF = f => f >= 1000 ? `${(f / 1000).toFixed(2)} kHz` : `${Math.round(f)} Hz`;

        // ---- Drawing
        const probe = document.createElement('canvas').getContext('2d', { willReadFrequently: true });
        function rgb(col) {
            probe.clearRect(0, 0, 1, 1); probe.fillStyle = '#000'; probe.fillStyle = col; probe.fillRect(0, 0, 1, 1);
            const d = probe.getImageData(0, 0, 1, 1).data; return [d[0], d[1], d[2]];
        }
        function text(ctx, s, x, y, align, base, col) {
            ctx.fillStyle = col; ctx.textAlign = align; ctx.textBaseline = base; ctx.fillText(s, x, y);
        }
        function vlabel(ctx, s, x, y, col) {
            ctx.save(); ctx.translate(x, y); ctx.rotate(-Math.PI / 2); text(ctx, s, 0, 0, 'center', 'middle', col); ctx.restore();
        }
        function line(ctx, x0, y0, x1, y1, color, width, dash) {
            ctx.strokeStyle = color; ctx.lineWidth = width; ctx.setLineDash(dash || []);
            ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(x1, y1); ctx.stroke();
            ctx.setLineDash([]); ctx.lineWidth = 1;
        }
        // A title, then a legend that wraps onto more lines as needed. Returns the
        // y below it. With draw false it only measures.
        const LINE = 15;
        function header(ctx, title, items, x0, y0, width, c, draw) {
            ctx.font = `600 ${c.font}`;
            if (draw) text(ctx, title, x0, y0, 'left', 'middle', c.ink);
            const tw = ctx.measureText(title).width;
            ctx.font = c.font;
            let x = x0 + tw + 14, ln = 0;
            for (const it of items) {
                const iw = 20 + ctx.measureText(it.label).width;
                if (x + iw > x0 + width) { ln++; x = x0; }
                if (draw) {
                    const y = y0 + ln * LINE;
                    if (it.box) { ctx.fillStyle = it.color; ctx.fillRect(x, y - 5, 14, 10); }
                    else if (it.dot) { ctx.fillStyle = it.color; ctx.beginPath(); ctx.arc(x + 7, y, it.dot, 0, 2 * Math.PI); ctx.fill(); }
                    else line(ctx, x, y, x + 14, y, it.color, it.width || 1.8, it.dash);
                    text(ctx, it.label, x + 18, y, 'left', 'middle', c.muted);
                }
                x += iw + 10;
            }
            return y0 + ln * LINE + 12;
        }
        // Channel axis: ticks at the channels nearest these frequencies.
        const fTicks = [125, 250, 500, 1000, 2000, 4000];
        const chOf = f => (erbNum(f) - erbNum(FLO)) / (erbNum(FHI) - erbNum(FLO)) * (NCH - 1);
        const fLab = f => f >= 1000 ? `${f / 1000}k` : String(f);
        function chanAxis(ctx, box, c) {
            ctx.font = c.font; ctx.strokeStyle = c.line;
            const rowH = box.h / NCH;
            for (const f of fTicks) {
                const y = box.y + box.h - (chOf(f) + 0.5) * rowH;
                ctx.beginPath(); ctx.moveTo(box.x - 4, Math.round(y) + 0.5); ctx.lineTo(box.x, Math.round(y) + 0.5); ctx.stroke();
                text(ctx, fLab(f), box.x - 6, y, 'right', 'middle', c.muted);
            }
            ctx.strokeStyle = c.muted;
            ctx.beginPath(); ctx.moveTo(box.x + 0.5, box.y); ctx.lineTo(box.x + 0.5, box.y + box.h); ctx.stroke();
        }
        function heat(ctx, box, rows, cols, val, c, color, dimRow) {
            const off = document.createElement('canvas');
            off.width = cols; off.height = rows;
            const o = off.getContext('2d'), id = o.createImageData(cols, rows), d = id.data;
            const bg = rgb(c.surface), fg = rgb(color);
            for (let r = 0; r < rows; r++) {
                const dim = dimRow && dimRow(r) ? 0.25 : 1;
                for (let q = 0; q < cols; q++) {
                    const v = Math.max(0, Math.min(1, val(r, q))) * dim, i = 4 * ((rows - 1 - r) * cols + q);
                    for (let j = 0; j < 3; j++) d[i + j] = bg[j] + (fg[j] - bg[j]) * v;
                    d[i + 3] = 255;
                }
            }
            o.putImageData(id, 0, 0);
            ctx.save();
            ctx.imageSmoothingEnabled = cols > box.w;
            ctx.drawImage(off, box.x, box.y, box.w, box.h);
            ctx.restore();
        }

        const cvGram = D.canvas($('#demo-a5-gram'), w => w < 500 ? 300 : 280);
        const cvDet = D.canvas($('#demo-a5-det'), w => Math.round(Math.max(380, Math.min(440, w * 1.0))));
        const cvSweep = D.canvas($('#demo-a5-sweep'), w => Math.round(Math.max(330, Math.min(440, w * 1.0))));

        function drawGram(c) {
            const { ctx, w, h } = cvGram;
            ctx.clearRect(0, 0, w, h);
            const items = [{ label: 'firing rate', box: true, color: c.accent }, { label: 'spikes, one row per fiber', dot: 1.5, color: c.ink }];
            const top = header(ctx, 'Left ear, 70 to 90 ms', items, 0, 8, w, c, true);
            const box = { x: 40, y: top + 4, w: w - 48, h: h - top - 4 - 34 };
            // Rates, shading scaled to the 250 spikes/s ceiling.
            heat(ctx, box, NCH, WIN, (r, q) => (S.rateWin[r * WIN + q] - R_SP) / (R_MAX - R_SP) * 0.85, c, c.accent);
            // Spikes: each fiber on its own line within its channel's row.
            const rowH = box.h / NCH, F = P.fibers, sp = S.main.spikesL;
            ctx.fillStyle = c.ink;
            const sz = Math.max(1.6, Math.min(2.4, rowH / Math.max(F, 1)));
            for (let ch = 0; ch < NCH; ch++) {
                const arr = sp[ch];
                for (let i = 0; i < arr.length; i += 2) {
                    const t = arr[i];
                    if (t < WIN0 || t >= WIN0 + WIN) continue;
                    const x = box.x + (t - WIN0 + 0.5) / WIN * box.w;
                    const y = box.y + box.h - (ch + (arr[i + 1] + 0.5) / F) * rowH;
                    ctx.fillRect(x - sz / 2, y - sz / 2, sz, sz);
                }
            }
            chanAxis(ctx, box, c);
            D.axes(ctx, box, { xmin: 70, xmax: 90, ymin: 0, ymax: 1, xticks: w < 420 ? [70, 75, 80, 85, 90] : [70, 72, 74, 76, 78, 80, 82, 84, 86, 88, 90], yticks: [] });
            ctx.font = c.font;
            text(ctx, 'time (ms)', box.x + box.w / 2, box.y + box.h + 20, 'center', 'top', c.muted);
            vlabel(ctx, 'channel fc (Hz)', 8, box.y + box.h / 2, c.muted);
        }

        function drawDet(c) {
            const { ctx, w, h } = cvDet;
            ctx.clearRect(0, 0, w, h);
            const e = S.main.est, counts = S.main.counts, trueItd = itdOf(P.az);
            const items = [{ label: 'true ITD', color: c.second, dash: [5, 3], width: 1.4 }];
            if (e.itd !== null) items.push({ label: 'estimate', color: c.accent, width: 2 });
            const top = header(ctx, 'Coincidence detectors', items, 0, 8, w, c, true);
            const x0 = 40, pw = w - x0 - 8;
            const imgBox = { x: x0, y: top + 4, w: pw, h: Math.round((h - top) * 0.5) };
            // Image: each row minus its own minimum, all on one scale, so a channel's
            // shade shows how strongly its counts vary with the delay.
            const rowMin = new Float64Array(NCH).fill(Infinity);
            let span = 0;
            for (let ch = 0; ch < NCH; ch++) {
                let lo = Infinity, hi = 0;
                for (let k = 0; k < K; k++) { const v = counts[ch * K + k]; if (v < lo) lo = v; if (v > hi) hi = v; }
                rowMin[ch] = lo; span = Math.max(span, hi - lo);
            }
            heat(ctx, imgBox, NCH, K, (r, q) => span ? (counts[r * K + q] - rowMin[r]) / span : 0, c, c.third, r => !chanOn(r));
            chanAxis(ctx, imgBox, c);
            const xr = { xmin: -(DM + 0.5) * DT * 1e3, xmax: (DM + 0.5) * DT * 1e3 };
            const xt = [-0.6, -0.3, 0, 0.3, 0.6];
            const xf = v => v === 0 ? '0' : (v < 0 ? '−' : '') + Math.abs(v);
            D.axes(ctx, imgBox, { ...xr, ymin: 0, ymax: 1, xticks: xt, yticks: [], xfmt: () => '' });
            vlabel(ctx, 'channel fc (Hz)', 8, imgBox.y + imgBox.h / 2, c.muted);
            const X = v => imgBox.x + (v - xr.xmin) / (xr.xmax - xr.xmin) * imgBox.w;
            line(ctx, X(trueItd * 1e3), imgBox.y, X(trueItd * 1e3), imgBox.y + imgBox.h, c.second, 1.4, [5, 3]);
            if (P.chan !== 'all') {
                ctx.font = c.font;
                const lab = P.chan === 'low' ? 'faded rows: left out (above 1.5 kHz)' : 'faded rows: left out (below 1.5 kHz)';
                text(ctx, lab, imgBox.x + imgBox.w - 4, P.chan === 'low' ? imgBox.y + 8 : imgBox.y + imgBox.h - 8, 'right', 'middle', c.ink);
            }
            // Curve: the sum over the chosen channels.
            const cy = imgBox.y + imgBox.h + 22;
            ctx.font = c.font;
            text(ctx, `Summed over ${P.chan === 'all' ? 'all channels' : P.chan === 'low' ? 'channels below 1.5 kHz' : 'channels above 1.5 kHz'}`, 0, cy, 'left', 'middle', c.ink);
            const cbox = { x: x0, y: cy + 12, w: pw, h: h - cy - 12 - 38 };
            let mx = 0; for (const v of e.tot) mx = Math.max(mx, v);
            const ymax = niceMax(mx || 1);
            const ax = D.axes(ctx, cbox, { ...xr, ymin: 0, ymax, xticks: xt, yticks: [0, ymax], xfmt: xf, yfmt: v => v >= 10000 ? `${Math.round(v / 1000)}k` : String(v), grid: true });
            const xs = [], ys = [];
            for (let k = 0; k < K; k++) { xs.push(ax.x((k - DM) * DT * 1e3)); ys.push(ax.y(e.tot[k])); }
            ctx.strokeStyle = c.third; ctx.lineWidth = 1.6; ctx.beginPath();
            xs.forEach((x, i) => i ? ctx.lineTo(x, ys[i]) : ctx.moveTo(x, ys[i])); ctx.stroke(); ctx.lineWidth = 1;
            line(ctx, ax.x(trueItd * 1e3), cbox.y, ax.x(trueItd * 1e3), cbox.y + cbox.h, c.second, 1.4, [5, 3]);
            if (e.itd !== null) line(ctx, ax.x(e.itd * 1e3), cbox.y, ax.x(e.itd * 1e3), cbox.y + cbox.h, c.accent, 2);
            ctx.font = c.font;
            text(ctx, 'internal delay δ (ms)', cbox.x + cbox.w / 2, cbox.y + cbox.h + 20, 'center', 'top', c.muted);
            vlabel(ctx, 'coincidences', 8, cbox.y + cbox.h / 2, c.muted);
        }
        function niceMax(v) {
            const p = Math.pow(10, Math.floor(Math.log10(v))), m = v / p;
            return (m <= 1 ? 1 : m <= 2 ? 2 : m <= 5 ? 5 : 10) * p;
        }

        function drawSweep() {
            const c = D.colors(), { ctx, w, h } = cvSweep;
            ctx.clearRect(0, 0, w, h);
            const items = [{ label: `${RUNS} runs per direction`, dot: 2.5, color: c.accent }, { label: 'this source', dot: 4, color: c.second }, { label: 'perfect', color: c.muted, dash: [3, 3], width: 1 }];
            const top = header(ctx, 'Estimated against true direction', items, 0, 8, w, c, true);
            const side = Math.min(w - 54, h - top - 50);
            const box = { x: 46, y: top + 6, w: side, h: side };
            const t = [-90, -45, 0, 45, 90];
            const f = v => v === 0 ? '0' : (v < 0 ? '−' : '') + Math.abs(v);
            const ax = D.axes(ctx, box, { xmin: -100, xmax: 100, ymin: -100, ymax: 100, xticks: t, yticks: t, xfmt: f, yfmt: f, grid: true });
            line(ctx, ax.x(-100), ax.y(-100), ax.x(100), ax.y(100), c.muted, 1, [3, 3]);
            ctx.save(); ctx.beginPath(); ctx.rect(box.x, box.y, box.w, box.h); ctx.clip();
            for (let i = 0; i < NSW; i++) {
                const ests = S.sweepEst[i];
                ctx.globalAlpha = S.sweepStale[i] ? 0.3 : 1;
                ests.forEach((e, r) => {
                    if (e.az === null) return;
                    const x = ax.x(SWEEP_AZ[i] + (r - 1) * 2.2), y = ax.y(e.az);
                    ctx.fillStyle = c.accent; ctx.beginPath(); ctx.arc(x, y, 2.6, 0, 2 * Math.PI); ctx.fill();
                });
            }
            ctx.globalAlpha = 1;
            const e = S.main && S.main.est;
            if (e && e.az !== null) {
                ctx.strokeStyle = c.second; ctx.lineWidth = 2;
                ctx.beginPath(); ctx.arc(ax.x(P.az), ax.y(e.az), 5, 0, 2 * Math.PI); ctx.stroke(); ctx.lineWidth = 1;
            }
            ctx.restore();
            ctx.font = c.font;
            text(ctx, 'right', box.x + 2, box.y + box.h + 20, 'left', 'top', c.muted);
            text(ctx, 'left', box.x + box.w, box.y + box.h + 20, 'right', 'top', c.muted);
            text(ctx, 'true azimuth (°)', box.x + box.w / 2, box.y + box.h + 20, 'center', 'top', c.muted);
            vlabel(ctx, 'estimated azimuth (°)', 8, box.y + box.h / 2, c.muted);
            const st = !sweepBusy() ? sweepStats() : null;
            if (st) text(ctx, `RMS error ${Math.round(st.itd * 1e6)} µs, ${st.az.toFixed(1)}°`, box.x + 6, box.y + 10, 'left', 'middle', c.ink);
        }

        function drawMain() {
            const c = D.colors();
            drawGram(c); drawDet(c); drawSweep();
        }
        D.onChange(() => { if (S.main && S.main.est) drawMain(); });

        // ---- The reader's own voice, from the microphone, on request only.
        const micBtn = $('#demo-a5-mic'), micNote = $('#demo-a5-mic-note');
        const voiceBtn = $('#demo-a5-sound [data-value="voice"]');
        if (micBtn) {
            const canRecord = !!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia && window.MediaRecorder && (window.AudioContext || window.webkitAudioContext));
            if (!canRecord) { micBtn.disabled = true; micNote.textContent = 'This browser cannot record from a microphone here, so the demo uses its own sounds.'; }
            micBtn.addEventListener('click', () => record().catch(err => {
                micBtn.disabled = false; micBtn.textContent = 'Record my voice';
                const msg = err && err.name === 'NotAllowedError' ? 'The microphone was not allowed, so nothing was recorded.' : 'The recording did not work in this browser.';
                D.say(root, msg); micNote.textContent = msg;
            }));
        }
        async function record() {
            micBtn.disabled = true; micBtn.textContent = 'Recording, say "ah"...';
            D.say(root, 'Recording for two seconds.');
            const stream = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } });
            const chunks = [];
            const rec = new MediaRecorder(stream);
            rec.ondataavailable = ev => { if (ev.data.size) chunks.push(ev.data); };
            const stopped = new Promise(res => { rec.onstop = res; });
            rec.start();
            await new Promise(res => setTimeout(res, 2000));
            rec.stop();
            await stopped;
            stream.getTracks().forEach(t => t.stop());
            const buf = await new Blob(chunks, { type: rec.mimeType }).arrayBuffer();
            const AC = window.OfflineAudioContext || window.webkitOfflineAudioContext;
            const ac = new AC(1, FS, FS);     // decodes and resamples to 48 kHz
            const audio = await new Promise((res, rej) => { const p = ac.decodeAudioData(buf, res, rej); if (p && p.catch) p.catch(rej); });
            const x = audio.getChannelData(0);
            // Keep the loudest 120 ms (in 10 ms steps), scaled later to a peak of 1.
            let best = 0, bestE = -1;
            for (let s = 0; s + N <= x.length; s += 480) {
                let e = 0; for (let i = 0; i < N; i += 4) e += x[s + i] * x[s + i];
                if (e > bestE) { bestE = e; best = s; }
            }
            if (x.length < N || bestE <= 0) throw new Error('too short');
            voice.data = Float64Array.from(x.subarray(best, best + N));
            let mean = 0; for (const v of voice.data) mean += v; mean /= N;
            for (let i = 0; i < N; i++) voice.data[i] -= mean;
            micBtn.disabled = false; micBtn.textContent = 'Record again';
            voiceBtn.hidden = false;
            $('#demo-a5-sound').style.gridTemplateColumns = 'repeat(2, 1fr)';
            soundSeg.set('voice'); P.sound = 'voice'; syncTone();
            micNote.textContent = 'Your recording is in use as "My voice". It stays in this page: it is not stored or sent, and it is gone when you leave.';
            touch('sound', true);
        }

        { const keep = P.sound; P.sound = 'vowel'; vowelRms = makeSource().rms; P.sound = keep; }
        syncTone();
        touch('sound', false);

        // For checking from the console or a test.
        window.DemoA5 = {
            get params() { return { ...P }; },
            get state() { return S; },
            get timing() { return { ...timing }; },
            fc, GT, itdOf, azOf, ITD_MAX,
            setP(o) { Object.assign(P, o); touch('sound', false); },
            sweepEst: () => S.sweepEst.map((e, i) => SWEEP_AZ[i] + ':' + e.map(q => q.az === null ? 'none' : q.az.toFixed(0)).join(',')).join(' '),
            busy: () => mainBusy() || sweepBusy(),
            // Run a level synchronously and draw; returns ms.
            time(level) {
                const t0 = performance.now();
                touch(level, false);
                if (raf) { cancelAnimationFrame(raf); raf = 0; }
                let task; while ((task = nextTask()) && (mainBusy() || task[0] === 'resum')) task[1]();
                drawMain(); readout.textContent = describe();
                const t = performance.now() - t0;
                kick();
                return t;
            },
            // The filter's impulse response against the formula, and its gain at fc.
            checkFilter(ch) {
                const g = GT[ch], x = new Float64Array(N); x[0] = 1;
                // run the same recursion, recording y
                const { ar, ai, a2r, a2i, a3r, a3i, scale } = g;
                let x1 = 0, x2 = 0, x3 = 0, s = [0, 0, 0, 0, 0, 0, 0, 0], err = 0, ref = 0;
                const y = new Float64Array(2400);
                for (let i = 0; i < 2400; i++) {
                    const ur = ar * x1 + 4 * a2r * x2 + a3r * x3, ui = ai * x1 + 4 * a2i * x2 + a3i * x3;
                    x3 = x2; x2 = x1; x1 = x[i];
                    let pr = ur, pi = ui;
                    for (let k = 0; k < 4; k++) { const nr = pr + ar * s[2 * k] - ai * s[2 * k + 1], ni = pi + ar * s[2 * k + 1] + ai * s[2 * k]; s[2 * k] = nr; s[2 * k + 1] = ni; pr = nr; pi = ni; }
                    y[i] = pr;
                }
                for (let i = 0; i < 2400; i++) {
                    const tt = i;   // in samples
                    const f = Math.pow(tt, 3) * Math.exp(-2 * Math.PI * g.b * tt * DT) * Math.cos(2 * Math.PI * g.fc * tt * DT);
                    err = Math.max(err, Math.abs(f - y[i])); ref = Math.max(ref, Math.abs(f));
                }
                // gain at fc by direct DFT of the scaled response
                let cr = 0, ci = 0;
                for (let i = 0; i < 2400; i++) { cr += y[i] * scale * Math.cos(2 * Math.PI * g.fc * i * DT); ci -= y[i] * scale * Math.sin(2 * Math.PI * g.fc * i * DT); }
                return { relErr: err / ref, gainAtFc: Math.hypot(cr, ci), erb: ERB(g.fc), b: g.b };
            },
            // Vector strength of one fiber population for a pure tone at f, using channel ch.
            vsTone(f, fibers) {
                const keep = { ...P };
                P.sound = 'tone'; P.tone = f; P.snr = 31;
                stageSound();
                earHazard(earSignal(0, null), S.HL, 0, true);
                let ch = 0; for (let k = 1; k < NCH; k++) if (Math.abs(Math.log(fc[k] / f)) < Math.abs(Math.log(fc[ch] / f))) ch = k;
                let c = 0, s = 0, n = 0;
                for (let fb = 0; fb < (fibers || 50); fb++) {
                    const out = []; fiberSpikes(S.HL, ch * (N + 1), D.rng(hash(99, 3, ch, fb)), out, fb);
                    for (let i = 0; i < out.length; i += 2) { if (out[i] < 480) continue; const ph = 2 * Math.PI * f * out[i] * DT; c += Math.cos(ph); s += Math.sin(ph); n++; }
                }
                Object.assign(P, keep);
                touch('sound', false);
                return { ch, fc: fc[ch], vs: Math.hypot(c, s) / n, n };
            },
        };
    }
})();
