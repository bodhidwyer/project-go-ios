// Stride website. Plain JS, no dependencies. Everything here is progressive:
// the page reads fine with scripts off.
(function () {
  "use strict";

  var doc = document.documentElement;
  doc.classList.remove("no-js");
  var reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Nav gets a backdrop once you scroll off the top.
  var nav = document.getElementById("nav");
  if (nav) {
    var onScroll = function () { nav.classList.toggle("scrolled", window.scrollY > 8); };
    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll();
  }

  // Stagger delays come from data-d so the markup needs no inline styles (CSP).
  document.querySelectorAll("[data-d]").forEach(function (el) {
    el.style.setProperty("--d", (Number(el.getAttribute("data-d")) * 0.08) + "s");
  });

  // ---------- Rings ----------
  var SVGNS = "http://www.w3.org/2000/svg";
  function buildRing(host) {
    var svg = document.createElementNS(SVGNS, "svg");
    svg.setAttribute("viewBox", "0 0 120 120");
    svg.setAttribute("aria-hidden", "true");
    var track = document.createElementNS(SVGNS, "circle");
    var fill = document.createElementNS(SVGNS, "circle");
    [track, fill].forEach(function (c) {
      c.setAttribute("cx", "60"); c.setAttribute("cy", "60"); c.setAttribute("r", "52");
      c.setAttribute("fill", "none"); c.setAttribute("stroke-width", "11");
      c.setAttribute("pathLength", "100");
    });
    track.setAttribute("class", "track");
    fill.setAttribute("class", "fill");
    fill.style.stroke = host.getAttribute("data-color") || "#fff";
    svg.appendChild(track); svg.appendChild(fill);
    var num = document.createElement("div");
    num.className = "num";
    host.appendChild(svg); host.appendChild(num);
    host._fill = fill; host._num = num;
    return host;
  }

  function setNum(host, v) {
    host._num.innerHTML = "";
    host._num.appendChild(document.createTextNode(String(v)));
    var pct = document.createElement("small");
    pct.textContent = "%";
    host._num.appendChild(pct);
  }

  function setRing(host, value, animate) {
    host._fill.style.strokeDashoffset = String(100 - value);
    if (!animate || reduce) { setNum(host, value); return; }
    var start = null, from = host._value || 0, dur = 1400;
    host._value = value;
    function step(t) {
      if (start === null) start = t;
      var k = Math.min(1, (t - start) / dur);
      var e = 1 - Math.pow(1 - k, 3);
      setNum(host, Math.round(from + (value - from) * e));
      if (k < 1) requestAnimationFrame(step);
    }
    requestAnimationFrame(step);
  }

  var scoreRings = Array.prototype.map.call(document.querySelectorAll("[data-ring]"), buildRing);
  scoreRings.forEach(function (r) { setNum(r, 0); });

  // ---------- Reveal on scroll ----------
  var revealables = document.querySelectorAll(".rv");
  if (!("IntersectionObserver" in window) || reduce) {
    revealables.forEach(function (el) { el.classList.add("in"); });
    scoreRings.forEach(function (r) { setRing(r, Number(r.getAttribute("data-ring")), false); });
  } else {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (en) {
        if (!en.isIntersecting) return;
        en.target.classList.add("in");
        io.unobserve(en.target);
      });
    }, { rootMargin: "0px 0px -8% 0px", threshold: 0.12 });
    revealables.forEach(function (el) { io.observe(el); });

    var ringIO = new IntersectionObserver(function (entries) {
      entries.forEach(function (en) {
        if (!en.isIntersecting) return;
        var r = en.target;
        setTimeout(function () { setRing(r, Number(r.getAttribute("data-ring")), true); }, 250);
        ringIO.unobserve(r);
      });
    }, { threshold: 0.5 });
    scoreRings.forEach(function (r) { ringIO.observe(r); });
  }

  // ---------- Recovery lab ----------
  // Port of Packages/ProjectGoKit/Sources/ProjectGoKit/Scores/RecoveryScore.swift.
  // The app measures the spread from your own 30 days; these are typical values.
  var HRV_LOG_SD = 0.12;   // day-to-day spread of ln(HRV)
  var RHR_SD = 2.5;        // bpm, the app floors this at 1.5
  function clamp(x, lo, hi) { return Math.min(hi, Math.max(lo, x)); }
  function recovery(hrvPct, rhrDelta, sleep) {
    var parts = [
      [Math.log(1 + hrvPct / 100) / Math.max(HRV_LOG_SD, 0.05), 0.6],
      [-rhrDelta / Math.max(RHR_SD, 1.5), 0.25],
      [(sleep - 70) / 15, 0.15]
    ];
    var w = 0, c = 0;
    parts.forEach(function (p) { w += p[1]; c += clamp(p[0], -3, 3) * p[1]; });
    var combined = c / w;
    var raw = 100 / (1 + Math.exp(-(1.1 * combined + 0.5)));
    return clamp(Math.round(raw), 1, 99);
  }
  function band(v) {
    if (v >= 67) return { name: "High", color: "var(--recovery)", target: "60 to 85%" };
    if (v >= 34) return { name: "Moderate", color: "var(--activity)", target: "40 to 65%" };
    return { name: "Low", color: "var(--strain)", target: "15 to 40%" };
  }

  var labRing = document.getElementById("labRing");
  if (labRing) {
    buildRing(labRing);
    var hrv = document.getElementById("hrv");
    var rhr = document.getElementById("rhr");
    var slp = document.getElementById("slp");
    var verdict = document.getElementById("labVerdict");
    var signed = function (n) { return (n > 0 ? "+" : n < 0 ? "−" : "") + Math.abs(n); };
    var fillTrack = function (input) {
      var p = (input.value - input.min) / (input.max - input.min) * 100;
      input.style.setProperty("--p", p + "%");
    };
    var update = function () {
      var h = Number(hrv.value), r = Number(rhr.value), s = Number(slp.value);
      document.getElementById("hrvOut").textContent = signed(h) + "%";
      document.getElementById("rhrOut").textContent = signed(r) + " bpm";
      document.getElementById("slpOut").textContent = String(s);
      [hrv, rhr, slp].forEach(fillTrack);
      var v = recovery(h, r, s), b = band(v);
      labRing._fill.style.stroke = b.color;
      verdict.style.color = b.color;
      verdict.textContent = b.name + " · strain target " + b.target;
      setRing(labRing, v, false);
    };
    [hrv, rhr, slp].forEach(function (i) { i.addEventListener("input", update); });
    update();
  }

  // ---------- Screen rail ----------
  var rail = document.getElementById("rail");
  document.querySelectorAll(".rail-btns button").forEach(function (btn) {
    btn.addEventListener("click", function () {
      if (!rail) return;
      var fig = rail.querySelector("figure");
      var stepPx = fig ? fig.getBoundingClientRect().width + 22 : 300;
      rail.scrollBy({ left: Number(btn.getAttribute("data-dir")) * stepPx * 2, behavior: reduce ? "auto" : "smooth" });
    });
  });

  // ---------- Coach chat plays once when it comes into view ----------
  var chat = document.getElementById("chat");
  if (chat) {
    var items = chat.querySelectorAll(".msg, .typing");
    var play = function () {
      var t = 200;
      items.forEach(function (el, i) {
        var isTyping = el.classList.contains("typing");
        setTimeout(function () { el.classList.add("in"); }, t);
        if (isTyping) {
          t += 1300;
          setTimeout(function () { el.hidden = true; }, t);
        } else {
          t += i === 0 ? 700 : 1100;
        }
      });
    };
    if (reduce || !("IntersectionObserver" in window)) {
      items.forEach(function (el) { if (el.classList.contains("typing")) el.hidden = true; else el.classList.add("in"); });
    } else {
      var chatIO = new IntersectionObserver(function (entries) {
        if (entries[0].isIntersecting) { play(); chatIO.disconnect(); }
      }, { threshold: 0.4 });
      chatIO.observe(chat);
    }
  }
})();
