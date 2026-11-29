.pragma library
// The Octo mascot engine (Pictures/Mascots/engine/mascot.js) without the SVG DOM: the same springs,
// skinned body and expression blending, but frame() returns path strings and numbers for Octo.qml.
//   const m = Octo.create(OctoData.DATA, seed); m.setState('scan'); m.step(dt); const f = m.frame();
// states: idle | scan | success | fail | unlock. events (m.onEvent): success-done, fail-done, locked-out, unlocked
const TAU = Math.PI * 2;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const backOut = (t) => { const c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(t - 1, 3) + c1 * Math.pow(t - 1, 2); };
const mulberry = (a) => () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a);
  t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };

  class Spring {
    constructor(x, w, z) { this.x = x; this.v = 0; this.t = x; this.w = w; this.z = z; this.dw = w; this.dz = z; }
    step(dt) { const a = this.w * this.w * (this.t - this.x) - 2 * this.z * this.w * this.v; this.v += a * dt; this.x += this.v * dt; }
  }

  // closed Catmull-Rom -> cubic Bezier path through points
  // closed Catmull-Rom -> cubic Bezier path through points (whole numbers: the picture is 1760 units wide)
  function pathCR(P) {
    const n = P.length, r = Math.round, out = new Array(n + 1);
    out[0] = 'M' + r(P[0][0]) + ' ' + r(P[0][1]);
    for (let i = 0; i < n; i++) {
      const p0 = P[(i - 1 + n) % n], p1 = P[i], p2 = P[(i + 1) % n], p3 = P[(i + 2) % n];
      out[i + 1] = 'C' + r(p1[0] + (p2[0] - p0[0]) / 6) + ' ' + r(p1[1] + (p2[1] - p0[1]) / 6) + ' ' +
                   r(p2[0] - (p3[0] - p1[0]) / 6) + ' ' + r(p2[1] - (p3[1] - p1[1]) / 6) + ' ' + r(p2[0]) + ' ' + r(p2[1]);
    }
    return out.join('') + 'Z';
  }

  // spring defaults: [omega, zeta]
  const DEF = {
    ty: [24, .8], sy: [26, .7], tx: [20, .9], rot: [20, .8],
    headTh: [16, .8], headDy: [18, .7], armL: [20, .65], armR: [20, .65],
    gazeX: [28, .75], gazeY: [28, .75], blink: [60, .9], ambAmp: [8, 1],
    gs: [18, .8], gx: [14, .9], gy: [14, .9], galpha: [14, 1],
    bScale: [18, .7], bOpacity: [16, 1], bClose: [16, 1], bShake: [60, .5], scanOn: [14, 1],
    rays: [14, 1], qOn: [20, .6]
  };

  class OctoMascot {
    constructor(data, opts) {
      opts = opts || {};
      this.d = data; this.rand = mulberry(opts.seed || 7); this.reduced = !!opts.reduced;
      this.time = 0; this.stateT = 0; this.state = 'none'; this.queue = []; this.handlers = {};
      this.timeScale = 1; this.paused = false; this.stats = { maxStretch: 1, maxSquash: 1 };
      this.P = {}; for (const k in DEF) this.P[k] = new Spring(k === 'sy' || k === 'gs' || k === 'galpha' ? 1 : 0, DEF[k][0], DEF[k][1]);
      this.expNames = Object.keys(data.expressions); this.E = {};
      this.expNames.forEach((n) => { this.E[n] = new Spring(n === 'sleepy' ? 1 : 0, 16, 1); });
      this.lobePh = [0, 2.1, 4.2];
      this._weights();
      this.heartGlyphs = data.hearts || []; this.hearts = []; this.heartN = 0;
      this.heartPool = []; for (let i = 0; i < 14; i++) this.heartPool.push({ used: false, gi: 0 });
      this.setState('idle');
    }

    // ---------- skeleton ----------
    _weights() {
      const d = this.d, names = ['head', 'armL', 'armR', 'lobeL', 'lobeM', 'lobeR']; this.boneNames = names;
      const R = d.rest, n = R.length; this.n = n; this.W = names.map(() => new Float32Array(n)); this.Wb = new Float32Array(n);
      for (let i = 0; i < n; i++) {
        let sum = d.base; const w = [];
        names.forEach((nm) => { const b = d.bones[nm]; const a = b.joint, t = b.tip;
          const abx = t[0] - a[0], aby = t[1] - a[1]; let u = ((R[i][0] - a[0]) * abx + (R[i][1] - a[1]) * aby) / (abx * abx + aby * aby);
          u = clamp(u, 0, 1); const dx = R[i][0] - (a[0] + u * abx), dy = R[i][1] - (a[1] + u * aby);
          const ww = Math.exp(-Math.pow(Math.hypot(dx, dy) / b.sigma, 2)); w.push(ww); sum += ww; });
        names.forEach((_, k) => { this.W[k][i] = w[k] / sum; }); this.Wb[i] = d.base / sum;
      }
      this.restSeg = new Float32Array(n);
      for (let i = 0; i < n; i++) { const a = R[i], b = R[(i + 1) % n]; this.restSeg[i] = Math.hypot(b[0] - a[0], b[1] - a[1]); }
    }
    _pose() {
      const P = this.P, a = this.ambient || [0, 0, 0];
      const sy = clamp(P.sy.x, .91, 1.0), sx = Math.pow(sy, -0.5);   // never stretches; squash capped
      return { th: { head: clamp(P.headTh.x, -.08, .08), armL: clamp(P.armL.x, -.26, .26), armR: clamp(P.armR.x, -.26, .26), lobeL: a[0], lobeM: a[1], lobeR: a[2] },
               headDy: P.headDy.x, tx: P.tx.x, ty: P.ty.x, rot: P.rot.x, sx, sy };
    }
    // the outline is drawn from every second point (the curve stays smooth), so only those are skinned
    _skinBody(pose) {
      const d = this.d, R = d.rest, n = this.n, out = new Array(n >> 1), W = this.W, Wb = this.Wb;
      const bs = this.boneNames.map((nm) => { const th = pose.th[nm], c = Math.cos(th), s = Math.sin(th), j = d.bones[nm].joint;
        return { c, s, jx: j[0], jy: j[1], dy: nm === 'head' ? pose.headDy : 0 }; });
      const rc = Math.cos(pose.rot), rs = Math.sin(pose.rot), px = d.pivot[0], py = d.pivot[1];
      const sx = pose.sx, sy = pose.sy, tx = pose.tx, ty = pose.ty;
      for (let i = 0, o = 0; i < n; i += 2, o++) {
        const x = R[i][0], y = R[i][1]; let ax = Wb[i] * x, ay = Wb[i] * y;
        for (let k = 0; k < 6; k++) { const b = bs[k], w = W[k][i], dx = x - b.jx, dy = y - b.jy;
          ax += w * (b.jx + b.c * dx - b.s * dy); ay += w * (b.jy + b.s * dx + b.c * dy + b.dy); }
        const qx = (ax - px) * sx, qy = (ay - py) * sy;
        out[o] = [px + rc * qx - rs * qy + tx, py + rs * qx + rc * qy + ty];
      }
      return out;
    }
    _headFn(pose) {   // head bone, then root  (used for the face and decorations)
      const d = this.d, j = d.bones.head.joint, c = Math.cos(pose.th.head), s = Math.sin(pose.th.head);
      const rc = Math.cos(pose.rot), rs = Math.sin(pose.rot), px = d.pivot[0], py = d.pivot[1];
      return (x, y) => { const dx = x - j[0], dy = y - j[1];
        const ax = j[0] + c * dx - s * dy, ay = j[1] + s * dx + c * dy + pose.headDy;
        const qx = (ax - px) * pose.sx, qy = (ay - py) * pose.sy;
        return [px + rc * qx - rs * qy + pose.tx, py + rs * qx + rc * qy + pose.ty]; };
    }

    // where the eyes look while it scans: gaze offsets (x -90..90, y -64..64), or null for free glances
    setLook(x, y) { this.look = x === null ? null : [Math.max(-90, Math.min(90, x)), Math.max(-64, Math.min(64, y))]; }

    // a tracked face as a gaze offset, or null when none is seen
    setTrack(x, y) { this.track = x === null ? null : [Math.max(-90, Math.min(90, x)), Math.max(-64, Math.min(64, y))]; }

    viewBox() { const d = this.d; return [-120, -280, d.W + 240, d.H + 540]; }

    // ---------- state machine ----------
    on(ev, fn) { (this.handlers[ev] = this.handlers[ev] || []).push(fn); return this; }
    emit(ev) { (this.handlers[ev] || []).forEach((f) => f(ev)); if (this.onEvent) this.onEvent(ev); }
    set(k, t, w, z) { const s = this.P[k]; s.t = t; s.w = w === undefined ? s.dw : w; s.z = z === undefined ? s.dz : z; }
    expr(name, w) { this.expNames.forEach((n) => { const s = this.E[n]; s.t = n === name ? 1 : 0; s.w = w || 16; s.z = 1; }); this.expName = name; }
    at(t, fn) { this.queue.push({ t, fn }); this.queue.sort((a, b) => a.t - b.t); }
    wave(arm, start, cycles, amp, period, base) {
      for (let i = 0; i < cycles * 2; i++) this.at(start + i * period / 2, () => {
        const sgn = i % 2 ? -1 : 1; this.set(arm, base + sgn * amp, 30, .55);
        this.set('headTh', sgn * .05, 20, .7); this.set('rot', sgn * .022, 18, .75);   // nod + sway: makes the wave read without stretching the arm
      });
      this.at(start + cycles * period, () => { this.set(arm, 0, 16, .7); this.set('headTh', 0, 14, .8); this.set('rot', 0, 14, .8); });
    }
    blinkNow() { this.set('blink', 1, 70, .9); this.at(this.stateT + .09, () => this.set('blink', 0, 40, .9)); }
    reset(hard) { ['gs', 'galpha'].forEach((k) => { this.set(k, 1); if (hard) { this.P[k].x = 1; this.P[k].v = 0; } });
      ['gx', 'gy'].forEach((k) => { this.set(k, 0); if (hard) { this.P[k].x = 0; this.P[k].v = 0; } }); }

    setState(s, opts) {
      if (s === 'sleep') s = 'idle';
      opts = opts || {}; const prev = this.state; this.queue = []; this.state = s; this.stateT = 0; this.phase = ''; this.lastTy = 0; this.ringT = -1;
      const R = this.reduced, P = this.P;
      if (s !== 'scan') { this.set('rays', 0, 30, 1); this.set('qOn', 0, 20, 1); }
      this.set('ambAmp', s === 'idle' ? .05 : s === 'awake' ? .05 : s === 'scan' ? .07 : s === 'success' ? .1 : .02);
      if (s === 'idle') {
        this.expr('sleepy', 12); this.reset(this.P.galpha.x < .05); this.set('bOpacity', 0); this.set('scanOn', 0); this.set('bClose', 0);
        this.set('ty', 0); this.set('sy', 1); this.set('headTh', 0); this.set('armL', 0); this.set('armR', 0); this.set('gazeX', 0); this.set('gazeY', 0);
        this.set('bScale', 1); this.set('rot', 0); this.set('tx', 0); this.set('headDy', 0);
      }
      if (s === 'awake') {                                               // awake and calm: eyes open, slow breathing, lazy looks, slow blinks, a tiny fidget now and then
        this.reset(this.P.galpha.x < .05); this.set('bOpacity', 0); this.set('scanOn', 0); this.set('bClose', 0);
        this.set('ty', 0); this.set('sy', 1); this.set('headTh', 0); this.set('armL', 0); this.set('armR', 0); this.set('gazeX', 0); this.set('gazeY', 0);
        this.set('bScale', 1); this.set('rot', 0); this.set('tx', 0); this.set('headDy', 0);
        this.gazeTimer = 1.1; this.blinkTimer = 1.4 + this.rand() * 2; this.fidgetTimer = 7 + this.rand() * 5; this.sleepAfter = opts.sleepAfter || 0;
        const fromSleep = prev === 'idle' || prev === 'none';
        this.expr('surprised', fromSleep ? 14 : 12);
        if (fromSleep && !R) {                                          // soft wake-up: a small stretch-hop, then a blink
          this.set('sy', .96, 34, .65); this.at(.1, () => { this.set('ty', -34, 32, .75); this.set('sy', 1, 26, .7); });
          this.at(.26, () => this.set('ty', 0, 16, .9)); this.at(.46, () => this.set('sy', .95, 40, .6)); this.at(.55, () => this.set('sy', 1, 16, .65)); this.at(.75, () => this.blinkNow());
        }
      }
      if (s === 'scan') {
        this.reset(); this.set('bOpacity', 1); this.set('scanOn', 1); this.set('bClose', 0);
        this.set('headTh', 0); this.set('armL', 0); this.set('armR', 0); this.set('ty', 0); this.set('sy', 1); this.set('bShake', 0);
        this.gazeTimer = .3; this.blinkTimer = 1.2 + this.rand() * 1.5; this.qTimer = 1.1; this.locked = false;
        const fromSleep = prev === 'idle' || prev === 'none';
        if (fromSleep && !R) {                                          // wake up: small hop and a jolt
          this.expr('surprised', 22); this.set('rays', 1, 30, 1); this.at(.9, () => this.set('rays', 0, 10, 1)); this.set('bScale', 1.14, 14, .7); this.set('sy', .94, 40, .6);
          this.at(.1, () => { this.set('ty', -60, 36, .7); this.set('sy', 1, 30, .7); });
          this.at(.24, () => { this.set('ty', 0, 18, .85); });
          this.at(.46, () => { this.set('sy', .93, 45, .55); this.set('bScale', 1, 18, .6); });
          this.at(.55, () => { this.set('sy', 1, 18, .65); });
        } else { this.expr('surprised', fromSleep ? 18 : 14); this.set('bScale', 1); }
      }
      if (s === 'success') {
        this.set('scanOn', 0); this.set('gazeX', 0); this.set('gazeY', 0); this.set('bScale', .9, 20, .7); this.set('bClose', 1);
        this.set('headTh', 0);
        if (R) { this.expr('happy', 14); this.spawnHearts(.2, 2, .45); this.at(1.2, () => this.emit('success-done')); return; }
        this.expr('surprised', 22);
        this.set('sy', .95, 34, .7); this.set('armL', -.06); this.set('armR', .06);
        this.at(.15, () => { this.expr('heartEyes', 14); this.set('sy', 1, 30, .7); this.set('ty', -165, 21, .8); this.set('armL', .2, 24, .75); this.set('armR', -.2, 24, .75); this.phase = 'rise'; });
        this.spawnHearts(.17, 1, 0); this.spawnHearts(.42, 1, 0);
        this.at(.44, () => { this.set('ty', 0, 7.2, .88); this.phase = 'fall'; });
        this.at(.55, () => { this.expr('happy', 16); });
        this.at(.5, () => { this.set('bOpacity', 0, 9, 1); });
        this.at(3.4, () => this.emit('success-done'));
      }
      if (s === 'fail') {
        this.attempt = (opts.attempt || 1); this.set('scanOn', 0); this.set('bScale', 1.04, 30, .6); this.set('bClose', 0);
        this.expr('sweat', 24);
        if (!R) {
          this.set('sy', .96, 40, .6); this.set('armL', -.1); this.set('armR', .1);
          [[0, -.07], [.13, .07], [.26, -.055], [.39, .035], [.5, 0]].forEach(([t, v]) => this.at(t, () => this.set('headTh', v, 34, .7)));
          [[0, 38], [.07, -30], [.14, 22], [.21, -14], [.28, 6], [.34, 0]].forEach(([t, v]) => this.at(t, () => this.set('bShake', v, 70, .45)));
          this.at(.1, () => this.set('sy', 1, 20, .6)); this.at(.55, () => { this.set('armL', 0); this.set('armR', 0); });
        }
        if (this.attempt >= 3) { this.at(.9, () => { this.expr('angry', 14); this.emit('locked-out'); }); }
        else { this.at(1.4, () => this.emit('fail-done')); }
      }
      if (s === 'unlock') {
        this.set('scanOn', 0); this.ringT = -1;
        if (R) { this.at(.2, () => this.set('galpha', 0, 10, 1)); this.at(.9, () => this.emit('unlocked')); return; }
        this.expr('laugh', 16); this.set('armL', .12);
        this.wave('armR', .05, 2, .09, .44, -.2);
        this.at(.6, () => { this.set('gs', 1.08, 26, .65); this.set('sy', .95, 34, .65); this.set('bOpacity', 0, 14, 1); });
        this.at(.88, () => { this.set('gs', .5, 11, .9); this.set('gx', 520, 9, .95); this.set('gy', 700, 9, .95); this.set('galpha', 0, 7.5, 1); this.set('sy', 1, 22, .7); this.ringT = 0; });
        this.at(1.7, () => this.emit('unlocked'));
      }
    }

    // ---------- hearts (free floating: they start at the head, then live their own life) ----------
    spawnHeart() {
      const slot = this.heartPool.find((h) => !h.used); if (!slot || !this.heartGlyphs.length) return;
      const hc = this.d.head, r = this.rand, fn = this._headFn(this._pose());
      this.heartN++; const th = (((this.heartN * .618) % 1) - .5) * 2.0 + (r() - .5) * .2;   // spread evenly around the top of the head, a bit more to the right
      const R = hc.r * 1.04, p = fn(hc.c[0] + R * Math.sin(th), hc.c[1] - R * Math.cos(th));
      const sp = 170 + r() * 90, vx = sp * Math.sin(th) * .85, vy = -(sp * Math.cos(th) * .9 + 90);
      slot.used = true; slot.gi = Math.floor(r() * this.heartGlyphs.length);
      this.hearts.push({ slot: slot, g: this.heartGlyphs[slot.gi], x: p[0], y: p[1], vx: vx, vy: vy, rot: (r() - .5) * .6, vr: (r() - .5) * .7,
        sz: 130 + r() * 80, sway: 8 + r() * 12, sf: 1.5 + r() * .9, ph: r() * TAU, age: 0, life: 2 + r() * .7 });
    }
    spawnHearts(t0, n, gap) { for (let i = 0; i < n; i++) this.at(t0 + i * gap, () => this.spawnHeart()); }
    _hearts(dt) {
      for (let i = this.hearts.length - 1; i >= 0; i--) { const h = this.hearts[i]; h.age += dt;
        const k = 1 - Math.exp(-1.1 * dt); h.vx += (0 - h.vx) * k * .75; h.vy += (-60 - h.vy) * k; h.y += h.vy * dt; h.x += h.vx * dt; h.rot += h.vr * dt;
        if (h.age >= h.life) { h.slot.used = false; this.hearts.splice(i, 1); } }
    }

    // ---------- simulation ----------
    _sim(dt) {
      this.time += dt; this.stateT += dt; const P = this.P, s = this.state;
      while (this.queue.length && this.queue[0].t <= this.stateT) this.queue.shift().fn();
      // ambient life
      const amp = this.P.ambAmp.x; const sway = (i) => amp * Math.sin(TAU * this.time / 1.4 + this.lobePh[i]) * (1 + .5 * Math.sin(this.time * .7 + i));
      this.ambient = [sway(0), sway(1), sway(2)];
      this.breath = Math.sin(TAU * this.time / 3.6);
      if (s === 'idle') {                                                 // asleep: slow breath, head droops a little on each breath, gentle sway
        this.set('sy', 1 - .02 * (.5 + .5 * this.breath), 6, 1); this.set('headDy', 7 * this.breath, 6, 1);
        this.set('headTh', .014 * Math.sin(TAU * this.time / 7), 5, 1); this.set('rot', .006 * Math.sin(TAU * this.time / 5.2), 5, 1);
      }
      if (s === 'awake') {
        this.set('sy', 1 - .012 * (.5 + .5 * this.breath), 8, 1); this.set('headDy', 3 * this.breath, 8, 1);
        this.gazeTimer -= dt;
        if (this.gazeTimer <= 0) { const pts = [[-46, -6], [48, -10], [0, -30], [-30, 16], [36, 14], [0, 4]]; const p = pts[Math.floor(this.rand() * pts.length)];
          this.set('gazeX', p[0], 16, .85); this.set('gazeY', p[1], 16, .85); this.set('headTh', (this.rand() - .5) * .06, 8, .9); this.gazeTimer = 1.3 + this.rand() * 2.2; }
        this.blinkTimer -= dt; if (this.blinkTimer <= 0) { this.blinkNow(); if (this.rand() < .2) this.at(this.stateT + .28, () => this.blinkNow()); this.blinkTimer = 2.4 + this.rand() * 3; }
        this.fidgetTimer -= dt; if (this.fidgetTimer <= 0 && !this.reduced) { const t = this.stateT; this.fidgetTimer = 9 + this.rand() * 7;
          this.set('ty', -26, 30, .7); this.at(t + .15, () => this.set('ty', 0, 16, .9)); this.at(t + .32, () => this.set('sy', .96, 40, .6)); this.at(t + .42, () => this.set('sy', 1, 16, .65)); }
        if (this.sleepAfter && this.stateT > this.sleepAfter) this.setState('idle');
      }
      if (s === 'scan') {
        this.qTimer -= dt; if (this.qTimer <= 0) { this.set('qOn', 1, 22, .55); this.at(this.stateT + .95, () => this.set('qOn', 0, 16, 1)); this.qTimer = 2.6 + this.rand() * 1.4; }
        // it looks around first; once it has had a good look (about 1.8 s) it settles on the face in the camera
        const T = this.stateT > 1.8 ? this.track : null;
        if (T) {
          if (!this.locked) { this.locked = true; this.blinkNow(); }   // a blink as it notices you                                                          // a face in front of the camera: the eyes follow it
          this.set('gazeX', T[0], 22, .8); this.set('gazeY', T[1], 22, .8); this.set('headTh', clamp(T[0] / 90 * .035, -.04, .04), 10, .85); this.gazeTimer = .3;
        } else {
        this.gazeTimer -= dt;
        if (this.gazeTimer <= 0) {
          const pts = [[-76, -12], [78, -22], [0, -64], [-48, 30], [54, 34], [0, 6], [-90, 10], [90, 4]];
          const L = this.stateT > 1.8 ? this.look : null;
          // with a look target (the camera) the eyes stay on it, with tiny jitters and now and then a glance away
          const onIt = L && this.rand() < .78;
          const p = onIt ? [L[0] + (this.rand() - .5) * 16, L[1] + (this.rand() - .5) * 10] : pts[Math.floor(this.rand() * pts.length)];
          this.set('gazeX', p[0], 30, .7); this.set('gazeY', p[1], 30, .7); this.set('headTh', (this.rand() - .5) * (onIt ? .03 : .1), 12, .8);
          this.gazeTimer = onIt ? .8 + this.rand() * 1.1 : .45 + this.rand() * .75;
        }
        }
        this.blinkTimer -= dt; if (this.blinkTimer <= 0) { this.blinkNow(); if (this.rand() < .25) this.at(this.stateT + .25, () => this.blinkNow()); this.blinkTimer = 1.8 + this.rand() * 2.2; }
      }
      if (s === 'success' && this.phase === 'fall' && P.ty.x > -10 && P.ty.v > 0) {            // landing
        this.phase = 'landed'; const t0 = this.stateT; this.emit('landed');
        this.set('sy', .94, 42, .65); this.at(t0 + .11, () => this.set('sy', 1, 16, .6));
        this.at(t0 + .35, () => { this.set('headTh', .045, 12, .8); this.set('armL', .08); });
        this.wave('armR', t0 + .35, 3, .09, .5, -.2);
        this.spawnHearts(t0, 3, .11); this.spawnHearts(t0 + .6, 4, .42);
        this.at(t0 + 1.9, () => this.set('headTh', 0, 14, .8));
      }
      this._hearts(dt);
      for (const k in P) P[k].step(dt);
      for (const n of this.expNames) this.E[n].step(dt);
    }
    step(dt) { if (this.paused) return; dt *= this.timeScale; const sub = 1 / 240; let n = Math.max(1, Math.round(dt / sub)); const h = dt / n; for (let i = 0; i < n; i++) this._sim(h); }
    stepTo(t) { const sub = 1 / 240; while (this.time < t - 1e-9) this._sim(sub); this.render(); }
    // run a script [[time,'state',opts?], …] up to time t (deterministic; for tests and previews)
    runScript(script, t) { script = script.slice().sort((a, b) => a[0] - b[0]); let i = 0; const sub = 1 / 240;
      while (this.time < t - 1e-9) { while (i < script.length && script[i][0] <= this.time + 1e-9) { this.setState(script[i][1], script[i][2]); i++; } this._sim(sub); } this.render(); }

    // ---------- drawing ----------
    // everything Octo.qml draws this frame
    frame() {
      const d = this.d, P = this.P, pose = this._pose(), pts = this._skinBody(pose), F = {};
      F.body = pathCR(pts);
      let bottom = -1e9; for (let i = 0; i < pts.length; i++) if (pts[i][1] > bottom) bottom = pts[i][1];
      let sum = 0; this.expNames.forEach((n) => { sum += Math.max(0, this.E[n].x); }); if (sum < 1e-6) sum = 1;
      const wgt = {}; this.expNames.forEach((n) => { wgt[n] = Math.max(0, this.E[n].x) / sum; });
      const fn = this._headFn(pose); const live = this.expNames.filter((n) => wgt[n] >= 1e-4);
      const mix = (key) => { const out = new Array(72);
        for (let i = 0; i < 72; i++) { let x = 0, y = 0; for (let k = 0; k < live.length; k++) { const n = live[k], p = d.expressions[n][key][i], w = wgt[n]; x += w * p[0]; y += w * p[1]; } out[i] = [x, y]; } return out; };
      const open = (wgt.surprised || 0) + (wgt.angry || 0) + (wgt.heartEyes || 0) + .5 * (wgt.sweat || 0);
      const gazeS = clamp((wgt.surprised || 0) + (wgt.angry || 0) + (wgt.sweat || 0) + .6 * (wgt.heartEyes || 0), 0, 1);
      const gx = P.gazeX.x * gazeS, gy = P.gazeY.x * gazeS, bl = clamp(P.blink.x, 0, 1) * clamp(open, 0, 1);
      const eye = (key) => { let A = mix(key); let cx = 0, cy = 0; A.forEach((p) => { cx += p[0]; cy += p[1]; }); cx /= 72; cy /= 72;
        return A.map((p) => { const y = cy + (p[1] - cy) * (1 - .9 * bl); return fn(p[0] + gx, y + gy); }); };
      F.eyeL = pathCR(eye('L')); F.eyeR = pathCR(eye('R')); F.eyeStroke = 16 * bl;
      const M = mix('M'); let mcy = 0; M.forEach((p) => { mcy += p[1]; }); mcy /= 72; const msc = 1 + .16 * this.breath * (wgt.sleepy || 0);
      F.mouth = pathCR(M.map((p) => fn(p[0] + gx * .5, mcy + (p[1] - mcy) * msc + gy * .5)));
      // decorations follow the head: matrix(a b c d e f) of the head transform
      const o = fn(0, 0), ex = fn(1, 0), ey = fn(0, 1);
      F.head = [ex[0] - o[0], ex[1] - o[1], ey[0] - o[0], ey[1] - o[1], o[0], o[1]];
      F.deco = {};
      for (const n of this.expNames) { if (!d.expressions[n].deco || (n === 'sleepy' && d.zs) || n === 'happy' || n === 'heartEyes') continue;
        const w = wgt[n] || 0; let op = clamp((w - .3) / .5, 0, 1); if (n === 'surprised') op *= clamp(P.rays.x, 0, 1);
        F.deco[n] = [op, .4 + .6 * op]; }
      F.he = wgt.heartEyes || 0;   // 0..1: the eyes turn heart-coloured
      F.hearts = this.heartPool.map(() => ({ op: 0, x: 0, y: 0, rot: 0, k: 1, gi: 0 }));
      this.hearts.forEach((h) => { const u = h.age / h.life, pop = backOut(clamp(h.age / .34, 0, 1)), o = F.hearts[this.heartPool.indexOf(h.slot)];
        o.k = (h.sz / h.g.w) * (.15 + .85 * pop) * (1 + .05 * Math.sin(h.age * 6 + h.ph)); o.op = smooth(0, .1, u) * (1 - smooth(.62, 1, u));
        o.x = h.x + h.sway * Math.sin(h.age * h.sf + h.ph); o.y = h.y; o.rot = h.rot * 57.3; o.gi = h.slot.gi; });
      F.z = [];
      if (d.zs) {
        const zi = this.zInfo || (this.zInfo = (() => { const zg = d.zs[d.zs.length - 1], z0 = d.zs[0], z1 = d.zs[1]; return { p0: [z0.cx, z0.cy], p1: [z1.cx + 90, z1.cy - 250], c: [zg.cx, zg.cy] }; })());
        const sl = clamp(((wgt.sleepy || 0) - .2) / .6, 0, 1), sm = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
        for (let i = 0; i < 3; i++) {
          const u = ((this.time / 4.5) + i / 3) % 1, e = 1 - Math.pow(1 - u, 1.7);
          const x = zi.p0[0] + (zi.p1[0] - zi.p0[0]) * e + 24 * Math.sin(TAU * (u * 1.2 + i * .3)), y = zi.p0[1] + (zi.p1[1] - zi.p0[1]) * e, sc = .5 + 1.0 * (1 - Math.pow(1 - u, 1.5));
          F.z.push({ op: sm(0, .16, u) * (1 - sm(.68, 1, u)) * sl, x: x, y: y, rot: Math.sin(TAU * (u + i * .33)) * 7, sc: sc, cx: zi.c[0], cy: zi.c[1] });
        }
      }
      const rise = -P.ty.v, al = clamp((rise - 120) / 160, 0, 1);
      F.lines = { op: al, x: d.pivot[0] + P.tx.x, y: bottom + d.lineW / 2 + 36, sy: .6 + .6 * al };
      const qv = clamp(P.qOn.x, 0, 1); F.q = [qv, .4 + .6 * qv];
      F.scene = { x: P.gx.x, y: P.gy.x, s: P.gs.x, op: clamp(P.galpha.x, 0, 1) };
      return F;
    }
  }
  function create(data, seed, reduced) { return new OctoMascot(data, { seed: seed, reduced: reduced }); }
