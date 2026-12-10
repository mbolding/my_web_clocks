/*
 * BME 450/550 Computational Neuroscience: shared helpers for the "Try it"
 * demos on the background pages (background/a2-demo.js and so on). Plain
 * canvas, no libraries, nothing fetched.
 *
 * Each demo is a <div class="figure" id="..."> holding its own buttons,
 * sliders and canvases, written into the page's HTML, and a script that calls
 * Demo.mount(id, init). init(root, D) gets the figure element and this object.
 *
 *   D.canvas(el, height)   size a <canvas> sharply for the screen, refit on
 *                          resize; returns { ctx, w, h } with w, h in CSS px.
 *                          `height` is a number or a function of the width.
 *   D.colors()             the page's colors, light or dark, read from CSS.
 *   D.onChange(fn)         call fn when the size or color scheme changes.
 *   D.axes(ctx, box, opt)  draw axes, return { x(v), y(v) } to map data.
 *   D.slider(root, id, format, onInput)   wire a range input and its output.
 *   D.seg(root, onPick)    wire a group of [data-value] toggle buttons.
 *   D.rng(seed)            seeded uniform random numbers in [0, 1).
 *   D.gauss(rand)          standard normal numbers from a uniform source.
 *   D.poisson(rand, mean)  Poisson counts.
 *   D.reduceMotion         true when the reader asked for less motion.
 *   D.say(root, text)      announce text to screen readers (#...-status).
 */
(function () {
    'use strict';
    const listeners = new Set();
    const reduceMQ = window.matchMedia('(prefers-reduced-motion: reduce)');
    const darkMQ = window.matchMedia('(prefers-color-scheme: dark)');
    const fire = () => listeners.forEach(fn => { try { fn(); } catch (e) { console.error(e); } });
    darkMQ.addEventListener('change', fire);
    reduceMQ.addEventListener('change', fire);

    function colors() {
        const cs = getComputedStyle(document.documentElement);
        const v = n => cs.getPropertyValue(n).trim();
        const dark = darkMQ.matches;
        return {
            ink: v('--ink'), muted: v('--muted'), line: v('--line'), soft: v('--soft'), surface: v('--surface'),
            accent: v('--accent'), accentSoft: v('--accent-soft'), warn: v('--warn'),
            // A second and third series color that read on both backgrounds.
            second: dark ? '#e0a96d' : '#b4572e', third: dark ? '#9fb4ff' : '#3a55b4',
            font: `11px ${v('--sans') || 'system-ui, sans-serif'}`, dark,
        };
    }

    function canvas(el, height) {
        const ctx = el.getContext('2d');
        const out = { ctx, w: 0, h: 0, el };
        function fit() {
            const dpr = window.devicePixelRatio || 1;
            const parent = el.parentElement;
            const cs = getComputedStyle(parent);
            const w = Math.max(200, Math.floor(parent.clientWidth - parseFloat(cs.paddingLeft) - parseFloat(cs.paddingRight)));
            const h = Math.round(typeof height === 'function' ? height(w) : height);
            if (w === out.w && h === out.h && el.width === Math.round(w * dpr)) return false;
            out.w = w; out.h = h;
            el.style.width = w + 'px'; el.style.height = h + 'px';
            el.width = Math.round(w * dpr); el.height = Math.round(h * dpr);
            ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
            return true;
        }
        fit();
        let pending = false;
        new ResizeObserver(() => {
            if (pending) return;
            pending = true;
            requestAnimationFrame(() => { pending = false; if (fit()) fire(); });
        }).observe(el.parentElement);
        return out;
    }

    // Axes inside box = { x, y, w, h } (the plot area, CSS px). opt: xmin, xmax,
    // ymin, ymax, xticks, yticks (arrays), xlabel, ylabel, grid, xfmt, yfmt.
    function axes(ctx, box, opt) {
        const c = colors();
        const X = v => box.x + (v - opt.xmin) / (opt.xmax - opt.xmin) * box.w;
        const Y = v => box.y + box.h - (v - opt.ymin) / (opt.ymax - opt.ymin) * box.h;
        ctx.save();
        ctx.font = c.font; ctx.lineWidth = 1;
        const xf = opt.xfmt || (v => String(v)), yf = opt.yfmt || (v => String(v));
        ctx.strokeStyle = c.line; ctx.fillStyle = c.muted;
        ctx.textAlign = 'center'; ctx.textBaseline = 'top';
        for (const t of opt.xticks || []) {
            const x = Math.round(X(t)) + 0.5;
            if (opt.grid) { ctx.globalAlpha = 0.5; ctx.beginPath(); ctx.moveTo(x, box.y); ctx.lineTo(x, box.y + box.h); ctx.stroke(); ctx.globalAlpha = 1; }
            ctx.beginPath(); ctx.moveTo(x, box.y + box.h); ctx.lineTo(x, box.y + box.h + 4); ctx.stroke();
            ctx.fillText(xf(t), x, box.y + box.h + 6);
        }
        ctx.textAlign = 'right'; ctx.textBaseline = 'middle';
        for (const t of opt.yticks || []) {
            const y = Math.round(Y(t)) + 0.5;
            if (opt.grid) { ctx.globalAlpha = 0.5; ctx.beginPath(); ctx.moveTo(box.x, y); ctx.lineTo(box.x + box.w, y); ctx.stroke(); ctx.globalAlpha = 1; }
            ctx.beginPath(); ctx.moveTo(box.x - 4, y); ctx.lineTo(box.x, y); ctx.stroke();
            ctx.fillText(yf(t), box.x - 6, y);
        }
        ctx.strokeStyle = c.muted;
        ctx.beginPath();
        ctx.moveTo(box.x + 0.5, box.y); ctx.lineTo(box.x + 0.5, box.y + box.h + 0.5); ctx.lineTo(box.x + box.w, box.y + box.h + 0.5);
        ctx.stroke();
        if (opt.xlabel) { ctx.textAlign = 'right'; ctx.textBaseline = 'bottom'; ctx.fillText(opt.xlabel, box.x + box.w, box.y + box.h - 3); }
        if (opt.ylabel) { ctx.textAlign = 'left'; ctx.textBaseline = 'top'; ctx.fillText(opt.ylabel, box.x + 4, box.y); }
        ctx.restore();
        return { x: X, y: Y };
    }

    function slider(root, id, format, onInput) {
        const input = root.querySelector('#' + id);
        const out = root.querySelector('#' + id + '-out');
        const show = () => {
            const text = format(+input.value);
            if (out) out.textContent = text;
            input.setAttribute('aria-valuetext', text);
        };
        input.addEventListener('input', () => { show(); onInput(+input.value); });
        show();
        return { get value() { return +input.value; }, set(v) { input.value = v; show(); }, input };
    }

    function seg(root, onPick) {
        const btns = [...root.querySelectorAll('[data-value]')];
        const pick = (b, call) => {
            btns.forEach(x => x.setAttribute('aria-pressed', String(x === b)));
            if (call) onPick(b.dataset.value);
        };
        btns.forEach(b => b.addEventListener('click', () => pick(b, true)));
        return { get value() { const b = btns.find(x => x.getAttribute('aria-pressed') === 'true'); return b && b.dataset.value; }, set(v) { const b = btns.find(x => x.dataset.value === v); if (b) pick(b, false); } };
    }

    function rng(seed) {
        let a = seed >>> 0;
        return function () {
            a = (a + 0x6D2B79F5) >>> 0;
            let t = a;
            t = Math.imul(t ^ (t >>> 15), t | 1);
            t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
        };
    }
    function gauss(rand) {
        let spare = null;
        return function () {
            if (spare !== null) { const s = spare; spare = null; return s; }
            let u, v, s;
            do { u = 2 * rand() - 1; v = 2 * rand() - 1; s = u * u + v * v; } while (s >= 1 || s === 0);
            const m = Math.sqrt(-2 * Math.log(s) / s);
            spare = v * m;
            return u * m;
        };
    }
    function poisson(rand, mean) {
        if (mean <= 0) return 0;
        if (mean > 30) { // normal approximation, plenty for drawing
            const g = Math.sqrt(-2 * Math.log(rand() || 1e-12)) * Math.cos(2 * Math.PI * rand());
            return Math.max(0, Math.round(mean + Math.sqrt(mean) * g));
        }
        const L = Math.exp(-mean);
        let k = 0, p = 1;
        do { k++; p *= rand(); } while (p > L);
        return k - 1;
    }

    function say(root, text) {
        const s = root.querySelector('[aria-live]');
        if (s) s.textContent = text;
    }

    function mount(id, init) {
        const go = () => {
            const root = document.getElementById(id);
            if (!root) return;
            try { init(root, window.Demo); }
            catch (e) {
                console.error(e);
                const p = document.createElement('p');
                p.className = 'warning';
                p.textContent = 'This demo could not start in your browser.';
                root.prepend(p);
            }
        };
        if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', go);
        else go();
    }

    window.Demo = {
        canvas, colors, axes, slider, seg, rng, gauss, poisson, say, mount,
        onChange: fn => listeners.add(fn),
        get reduceMotion() { return reduceMQ.matches; },
    };
})();
