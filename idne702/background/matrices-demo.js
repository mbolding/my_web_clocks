/*
 * A matrix primer, "Try it": what the four numbers of a 2 by 2 covariance
 * matrix say. 400 pairs of errors (position in cm, velocity in cm/s) are
 * drawn from a Gaussian with the chosen spreads and correlation; the table
 * is computed from the drawn dots. "Measure the velocity" keeps the trials
 * whose velocity error is near +1 SD, to show what that says about position:
 * the mean becomes cov / var(v) times the measured error, and the variance
 * shrinks by the factor 1 - r^2. Plain canvas, nothing fetched.
 */
(function () {
    'use strict';
    Demo.mount('demo-matrices', init);
    function init(root, D) {
        const $ = s => root.querySelector(s), M = 400;
        const P = { sp: 2, sv: 8, r: 0.8, seed: 7, know: false };
        const cv = D.canvas($('#demo-matrices-plot'), w => Math.round(Math.min(380, Math.max(280, w * 0.62))));
        const readout = $('#demo-matrices-readout'), know = $('#demo-matrices-know');
        D.slider(root, 'demo-matrices-sp', v => `${v} cm`, v => { P.sp = v; draw(); });
        D.slider(root, 'demo-matrices-sv', v => `${v} cm/s`, v => { P.sv = v; draw(); });
        D.slider(root, 'demo-matrices-r', v => v.toFixed(2).replace('-', '\u2212'), v => { P.r = v; draw(); });
        P.sp = +$('#demo-matrices-sp').value; P.sv = +$('#demo-matrices-sv').value; P.r = +$('#demo-matrices-r').value;
        know.addEventListener('click', () => { P.know = !P.know; know.setAttribute('aria-pressed', String(P.know)); draw(); });
        $('#demo-matrices-new').addEventListener('click', () => { P.seed++; draw(); });
        const f = (v, d) => (Math.abs(v) < 0.5 * 10 ** -d ? 0 : v).toFixed(d).replace('-', '\u2212');

        function draw() {
            const g = D.gauss(D.rng(P.seed)), c = D.colors(), { ctx, w, h } = cv, pts = [];
            for (let i = 0; i < M; i++) { const a = g(), b = g(); pts.push([P.sp * a, P.sv * (P.r * a + Math.sqrt(1 - P.r * P.r) * b)]); }
            const mean = (xs) => xs.reduce((s, v) => s + v, 0) / xs.length;
            const mp = mean(pts.map(p => p[0])), mv = mean(pts.map(p => p[1]));
            const vp = mean(pts.map(p => (p[0] - mp) ** 2)), vv = mean(pts.map(p => (p[1] - mv) ** 2)), cpv = mean(pts.map(p => (p[0] - mp) * (p[1] - mv)));
            const kept = pts.filter(p => Math.abs(p[1] - P.sv) < 0.25 * P.sv);
            ctx.clearRect(0, 0, w, h);
            const box = { x: 40, y: 12, w: w - 52, h: h - 42 };
            const ax = D.axes(ctx, box, { xmin: -10, xmax: 10, ymin: -40, ymax: 40, xticks: [-10, -5, 0, 5, 10], yticks: [-40, -20, 0, 20, 40], grid: true,
                xfmt: v => f(v, 0), yfmt: v => f(v, 0), xlabel: 'Position error (cm)', ylabel: 'Velocity error (cm/s)' });
            ctx.save(); ctx.beginPath(); ctx.rect(box.x, box.y, box.w, box.h); ctx.clip();
            const dot = (p, col, a, r) => { ctx.globalAlpha = a; ctx.fillStyle = col; ctx.beginPath(); ctx.arc(ax.x(p[0]), ax.y(p[1]), r, 0, 7); ctx.fill(); };
            if (P.know) { ctx.globalAlpha = 0.18; ctx.fillStyle = c.second; ctx.fillRect(box.x, ax.y(1.25 * P.sv), box.w, ax.y(0.75 * P.sv) - ax.y(1.25 * P.sv)); }
            pts.forEach(p => dot(p, c.accent, P.know ? 0.15 : 0.5, 2));
            if (P.know) kept.forEach(p => dot(p, c.second, 0.9, 2.6));
            // The ellipse that holds about 95 percent: radius sqrt(5.99) in standard units.
            ctx.globalAlpha = 1; ctx.strokeStyle = c.ink; ctx.lineWidth = 1.5; ctx.beginPath();
            for (let i = 0; i <= 90; i++) { const t = i / 90 * 2 * Math.PI, a = 2.448 * Math.cos(t), b = 2.448 * Math.sin(t); ctx.lineTo(ax.x(P.sp * a), ax.y(P.sv * (P.r * a + Math.sqrt(1 - P.r * P.r) * b))); }
            ctx.stroke(); ctx.restore();
            let extra = '';
            if (P.know && kept.length > 1) {
                const km = mean(kept.map(p => p[0])), ks = Math.sqrt(mean(kept.map(p => (p[0] - km) ** 2)));
                extra = `<br>Velocity error measured near ${f(P.sv, 0)} cm/s (${kept.length} trials): the position error there averages ${f(km, 1)} cm with a spread of ${f(ks, 1)} cm, against ${f(mp, 1)} cm with a spread of ${f(Math.sqrt(vp), 1)} cm over all the trials.`;
            }
            readout.innerHTML = `<span class="matrix-live"><b>Position</b> variance ${f(vp, 1)} cm&sup2; &middot; <b>velocity</b> variance ${f(vv, 0)} (cm/s)&sup2; &middot; <b>covariance</b> ${f(cpv, 1)} cm &times; cm/s<br>As a matrix: [ ${f(vp, 1)}, ${f(cpv, 1)} ; ${f(cpv, 1)}, ${f(vv, 0)} ]</span>${extra}`;
            D.say(root, readout.textContent);
        }
        D.onChange(draw); draw();
    }
}());
