/* The hero bloodstream: plasma currents, fine vessels and red cells drifting behind the line. */
(function () {
  "use strict";
  var canvas = document.getElementById("hero-flow");
  if (!canvas || !canvas.getContext) return;
  var ctx = canvas.getContext("2d");
  if (!ctx) return;

  var calm = !!(window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches);
  var w = 0;
  var h = 0;
  var dpr = 1;
  var seed = 0x51f15e;
  function rnd() {
    seed = (seed * 1664525 + 1013904223) >>> 0;
    return seed / 4294967296;
  }
  function between(a, b) { return a + (b - a) * rnd(); }

  var cells = [];
  var dots = [];
  var vessels = [];
  var sprites = [];

  function makeCellSprite(size) {
    var c = document.createElement("canvas");
    c.width = size;
    c.height = size;
    var x = c.getContext("2d");
    var r = size / 2;
    // A biconcave disc: a soft dark centre, a bright thick rim, and a thin inner crease.
    var body = x.createRadialGradient(r, r, r * 0.06, r, r, r * 0.92);
    body.addColorStop(0, "rgba(72,6,8,0.62)");
    body.addColorStop(0.38, "rgba(126,13,16,0.68)");
    body.addColorStop(0.68, "rgba(214,34,34,0.86)");
    body.addColorStop(0.84, "rgba(174,22,24,0.72)");
    body.addColorStop(1, "rgba(68,8,10,0)");
    x.fillStyle = body;
    x.beginPath();
    x.ellipse(r, r, r * 0.86, r * 0.72, 0, 0, Math.PI * 2);
    x.fill();
    var dent = x.createRadialGradient(r, r, 0, r, r, r * 0.46);
    dent.addColorStop(0, "rgba(38,2,4,0.52)");
    dent.addColorStop(0.55, "rgba(78,6,8,0.22)");
    dent.addColorStop(1, "rgba(78,6,8,0)");
    x.fillStyle = dent;
    x.beginPath();
    x.ellipse(r, r, r * 0.45, r * 0.34, 0, 0, Math.PI * 2);
    x.fill();
    x.lineWidth = Math.max(1, r * 0.035);
    x.strokeStyle = "rgba(255,122,112,0.22)";
    x.beginPath();
    x.ellipse(r, r, r * 0.76, r * 0.62, 0, Math.PI * 1.05, Math.PI * 1.62);
    x.stroke();
    return c;
  }

  function build() {
    seed = 0x51f15e;
    var area = Math.max(1, w * h);
    var cellCount = Math.min(46, Math.max(18, Math.round(area / 26000)));
    var dotCount = Math.min(70, Math.max(28, Math.round(area / 16000)));
    cells = [];
    dots = [];
    vessels = [];
    sprites = [makeCellSprite(64), makeCellSprite(96), makeCellSprite(144)];
    for (var i = 0; i < cellCount; i++) {
      var depth = rnd();
      cells.push({
        x: between(-80, w + 80),
        y: between(0, h),
        r: between(8, 24) * (0.55 + depth * 0.65),
        depth: depth,
        layer: depth > 0.72 ? 2 : (depth > 0.36 ? 1 : 0),
        rot: between(0, Math.PI * 2),
        spin: between(-0.14, 0.14),
        phase: between(0, Math.PI * 2),
        wobble: between(7, 24),
        speed: between(10, 26) * (0.55 + depth * 0.8),
        alpha: between(0.2, 0.55) * (0.55 + depth * 0.55)
      });
    }
    for (var j = 0; j < dotCount; j++) {
      dots.push({
        x: between(-20, w + 20),
        y: between(0, h),
        r: between(0.7, 2.2),
        speed: between(5, 28),
        drift: between(0.4, 1.6),
        phase: between(0, Math.PI * 2),
        alpha: between(0.12, 0.46)
      });
    }
    var lanes = 5;
    for (var k = 0; k < lanes; k++) {
      vessels.push({
        y: (k + 0.5) / lanes * h,
        amp: between(26, 70),
        freq: between(0.0012, 0.0027),
        phase: between(0, Math.PI * 2),
        speed: between(0.05, 0.16),
        alpha: between(0.09, 0.22),
        width: between(0.7, 1.8)
      });
    }
  }

  function resize() {
    var rect = canvas.getBoundingClientRect();
    w = Math.max(1, Math.round(rect.width));
    h = Math.max(1, Math.round(rect.height));
    dpr = Math.min(2, window.devicePixelRatio || 1);
    canvas.width = Math.round(w * dpr);
    canvas.height = Math.round(h * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    build();
    if (calm) draw(0);
  }

  function drawVessels(t) {
    for (var i = 0; i < vessels.length; i++) {
      var v = vessels[i];
      ctx.beginPath();
      for (var x = -40; x <= w + 40; x += 24) {
        var y = v.y + Math.sin(x * v.freq + t * v.speed + v.phase) * v.amp
          + Math.sin(x * v.freq * 2.7 - t * v.speed * 0.6 + v.phase) * v.amp * 0.26;
        if (x === -40) ctx.moveTo(x, y); else ctx.lineTo(x, y);
      }
      ctx.strokeStyle = "rgba(190,24,28," + v.alpha + ")";
      ctx.lineWidth = v.width;
      ctx.stroke();
    }
  }

  function drawDots(t) {
    ctx.fillStyle = "#f87171";
    for (var i = 0; i < dots.length; i++) {
      var d = dots[i];
      var y = d.y + Math.sin(d.x * 0.004 + t * d.drift + d.phase) * 14;
      ctx.globalAlpha = d.alpha;
      ctx.beginPath();
      ctx.arc(d.x, y, d.r, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;
  }

  function drawCells(t, move) {
    for (var i = 0; i < cells.length; i++) {
      var c = cells[i];
      var x = c.x + (move ? t * c.speed : 0);
      var y = c.y + Math.sin(x * 0.003 + t * 0.22 + c.phase) * c.wobble;
      var rot = c.rot + (move ? t * c.spin : 0);
      var sprite = sprites[c.layer || 0];
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(rot);
      ctx.globalAlpha = c.alpha;
      ctx.drawImage(sprite, -c.r * 1.2, -c.r, c.r * 2.4, c.r * 2);
      ctx.restore();
    }
    ctx.globalAlpha = 1;
  }

  function wrap(move, dt) {
    if (!move) return;
    for (var i = 0; i < cells.length; i++) {
      var c = cells[i];
      c.x += c.speed * dt;
      if (c.x > w + 50) c.x = -60 - rnd() * 80;
    }
    for (var j = 0; j < dots.length; j++) {
      var d = dots[j];
      d.x += d.speed * dt;
      if (d.x > w + 12) { d.x = -12; d.y = rnd() * h; }
    }
  }

  function draw(t) {
    ctx.clearRect(0, 0, w, h);
    drawVessels(t);
    drawDots(t);
    drawCells(t, !calm);
  }

  var last = 0;
  var vis = true;
  function frame(now) {
    if (!vis || document.hidden) { last = 0; requestAnimationFrame(frame); return; }
    var t = now / 1000;
    var dt = last ? Math.min(0.05, t - last) : 0;
    last = t;
    wrap(true, dt);
    draw(t);
    requestAnimationFrame(frame);
  }

  resize();
  if (!calm) {
    draw(0);
    if (window.IntersectionObserver) {
      new IntersectionObserver(function (entries) { vis = entries[0].isIntersecting; }, { threshold: 0.01 }).observe(canvas);
    }
    requestAnimationFrame(frame);
  }
  window.addEventListener("resize", function () { resize(); }, { passive: true });
})();
