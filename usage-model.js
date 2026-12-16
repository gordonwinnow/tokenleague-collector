// Shared usage model: turns the collector's payload into rows, 5-hour blocks, weekly windows and a
// calibration (how many API-equivalent dollars make 100% of a window). Used by the local dashboard
// (inlined into dashboard.html) and by collect.js for league uploads, so both agree on the numbers.
(function (root) {
  'use strict';
  const H = 36e5, DAY = 864e5, WEEK = 7 * DAY, H5 = 5 * H;

  function build(D, NOW) {
    NOW = NOW || Date.now();
    const rows = D.rows.map(r => {
      const pr = D.prices[r[1]];
      const o = { t: r[0] * D.bucketMs, m: r[1], p: r[2], i: r[3], o: r[4], w5: r[5], w1: r[6], cr: r[7], n: r[8] };
      o.cIn = o.i * pr[0] / 1e6; o.cOut = o.o * pr[1] / 1e6; o.cW = (o.w5 * pr[2] + o.w1 * pr[3]) / 1e6; o.cR = o.cr * pr[4] / 1e6;
      o.c = o.cIn + o.cOut + o.cW + o.cR;
      o.tok = o.i + o.o + o.w5 + o.w1 + o.cr;
      return o;
    }).sort((a, b) => a.t - b.t);
    const samples = (D.samples || []).slice().sort((a, b) => a.t - b.t);
    const hits = D.limitHits || [];
    const firstT = rows.length ? rows[0].t : NOW - 30 * DAY;

    // Weekly windows: aligned to the known weekly reset time.
    let anchor = D.anchors && D.anchors.weeklyResetAt;
    if (!anchor) { const wr = samples.filter(s => s.rw).pop(); anchor = wr ? wr.rw : null; }
    if (!anchor) { const wh = hits.filter(h => h.type === 'seven_day' && h.resetsAt).pop(); anchor = wh ? wh.resetsAt : null; }
    const anchorKnown = !!anchor;
    if (!anchor) { const d = new Date(NOW); d.setHours(0, 0, 0, 0); anchor = d.getTime(); }
    const weekStart = t => anchor - Math.ceil((anchor - t) / WEEK) * WEEK;

    // 5-hour windows: start on the hour of the first message after the previous window ended,
    // or exactly where an official reading says the window was.
    const known = samples.filter(s => s.r5).map(s => ({ start: s.r5 - H5, end: s.r5 }));
    const blocks = [];
    { let cur = null;
      for (const r of rows) {
        if (!cur || r.t >= cur.end) {
          const k = known.find(w => r.t >= w.start && r.t < w.end);
          let start = k ? k.start : Math.floor(r.t / H) * H;
          if (cur && start < cur.end) start = cur.end;
          let end = k ? k.end : start + H5;
          if (end <= start) end = start + H5;
          cur = { start, end };
          blocks.push(cur);
        }
      }
    }
    const blockAt = t => blocks.find(b => t >= b.start && t < b.end);

    function lowerIdx(t) { let lo = 0, hi = rows.length; while (lo < hi) { const m = (lo + hi) >> 1; if (rows[m].t < t) lo = m + 1; else hi = m; } return lo; }
    function sumRange(a, b, inclusiveEnd) {
      const s = { c: 0, tok: 0, i: 0, o: 0, w: 0, cr: 0, n: 0, cIn: 0, cOut: 0, cW: 0, cR: 0, byM: {}, byP: {}, byMt: {}, byPt: {} };
      for (let k = lowerIdx(a); k < rows.length; k++) {
        const r = rows[k];
        if (inclusiveEnd ? r.t > b : r.t >= b) break;
        s.c += r.c; s.tok += r.tok; s.i += r.i; s.o += r.o; s.w += r.w5 + r.w1; s.cr += r.cr; s.n += r.n;
        s.cIn += r.cIn; s.cOut += r.cOut; s.cW += r.cW; s.cR += r.cR;
        s.byM[r.m] = (s.byM[r.m] || 0) + r.c; s.byP[r.p] = (s.byP[r.p] || 0) + r.c;
        s.byMt[r.m] = (s.byMt[r.m] || 0) + r.tok; s.byPt[r.p] = (s.byPt[r.p] || 0) + r.tok;
      }
      return s;
    }

    // ---------- calibration: how big is 100% in API-equivalent $? ----------
    // Usage outside this computer (claude.ai chat, phone, other computers) only pushes the implied size
    // down, so the largest well-measured value is the best estimate.
    const calib = { week: null, five: null, weekFrom: null, fiveFrom: null };
    {
      const byW = new Map();
      for (const s of samples) if (s.sd != null) { const w = weekStart(s.t); if (!byW.has(w)) byW.set(w, []); byW.get(w).push(s); }
      for (const [w, ss] of byW) {
        let peak = null, prev = -1;
        for (const s of ss) { if (s.sd < prev - 2) break; prev = s.sd; if (!peak || s.sd >= peak.sd) peak = s; }
        if (!peak || peak.sd < 40) continue;
        const c = sumRange(w, peak.t, true).c;
        const v = c / (peak.sd / 100);
        if (c > 0 && (!calib.week || v > calib.week)) { calib.week = v; calib.weekFrom = peak; }
      }
      // 5-hour: count from the window start, or from a reset seen inside it (a reading that dropped).
      let runStart = null, prevB = null, prevFh = null;
      for (const s of samples) {
        if (s.fh == null) continue;
        const b = s.r5 ? { start: s.r5 - H5 } : blockAt(s.t);
        if (!b) { prevB = null; continue; }
        if (b.start !== prevB) { runStart = b.start; prevFh = null; }
        if (prevFh != null && s.fh < prevFh - 2) runStart = Math.ceil(s.t / D.bucketMs) * D.bucketMs;
        prevB = b.start; prevFh = s.fh;
        if (s.fh < 15) continue;
        const c = sumRange(runStart, s.t, true).c;
        const v = c / (s.fh / 100);
        if (c > 0 && (!calib.five || v > calib.five)) { calib.five = v; calib.fiveFrom = s; }
      }
      // Lower bounds: a finished window that never hit its limit used less than 100% of it. Not a window
      // where a reading dropped mid-week: a reset used then lets it go past 100% without a hit.
      const dropped = (key, a, b) => { let top = null; for (const s of samples) { if (s[key] == null || s.t < a || s.t >= b) continue; if (top != null && s[key] < top - 2) return true; top = Math.max(top || 0, s[key]); } return false; };
      for (let w = weekStart(firstT); w + WEEK <= NOW; w += WEEK) {
        const we = w + WEEK;
        if (hits.some(h => h.type === 'seven_day' && h.t >= w && h.t < we) || samples.some(s => s.sd >= 95 && s.t >= w && s.t < we) || dropped('sd', w, we)) continue;
        const c = sumRange(w, we).c;
        if (c > (calib.week || 0)) { calib.week = c; calib.weekFrom = { bound: true, t: w }; }
      }
      for (const b of blocks) {
        if (b.end > NOW) continue;
        if (hits.some(h => h.type === 'five_hour' && h.t >= b.start && h.t < b.end) || samples.some(s => s.fh >= 95 && s.t >= b.start && s.t < b.end) || dropped('fh', b.start, b.end)) continue;
        const c = sumRange(b.start, b.end).c;
        if (c > (calib.five || 0)) { calib.five = c; calib.fiveFrom = { bound: true, t: b.start }; }
      }
    }

    return { rows, samples, hits, firstT, anchor, anchorKnown, weekStart, blocks, blockAt, sumRange, calib, NOW };
  }

  // Model family for the league's model mix.
  function family(model) {
    const m = String(model).toLowerCase();
    if (m.includes('fable') || m.includes('mythos')) return 'Fable';
    if (m.includes('opus')) return 'Opus';
    if (m.includes('sonnet')) return 'Sonnet';
    if (m.includes('haiku')) return 'Haiku';
    return 'Other';
  }

  const pad = n => String(n).padStart(2, '0');
  const localDay = t => { const d = new Date(t); return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()); };

  // Where a finished week most likely ended. Readings come every few hours, so use in the last hours before
  // the reset is often missed: take the week's last reading and add the use after it, at the rate that same
  // week's readings show (% per API-equivalent $). Null when it can't tell: no reading, a reset used mid-week
  // (a reading dropped), already at the limit, or nothing used after the last reading.
  function weekEnd(M, w, total) {
    const we = w + WEEK;
    if (we > M.NOW) return null;
    const ss = M.samples.filter(x => x.sd != null && x.t >= w && x.t < we && !(x.rw && x.rw <= w + 3 * H));
    if (!ss.length) return null;
    let top = 0;
    for (const x of ss) { if (x.sd < top - 2) return null; top = Math.max(top, x.sd); }
    const last = ss[ss.length - 1];
    if (last.sd < 10 || last.sd >= 100) return null;
    const before = M.sumRange(w, last.t, true).c, after = total - before;
    if (before <= 0 || after <= 0) return null;
    return Math.round(Math.min(100, last.sd + after * last.sd / before) * 10) / 10;
  }

  // What the league receives: daily totals, weekly windows and official readings. No project names,
  // prompts or file contents.
  function leagueSummary(D, M, opts) {
    opts = opts || {};
    const days = opts.days || 120;
    const NOW = M.NOW, since = NOW - days * DAY;
    const byDay = new Map();
    for (const r of M.rows) {
      if (r.t < since) continue;
      const k = localDay(r.t);
      let d = byDay.get(k);
      if (!d) byDay.set(k, d = { d: k, cost: 0, msgs: 0, tin: 0, tout: 0, tcw: 0, tcr: 0, models: {}, mtok: {} });
      d.cost += r.c; d.msgs += r.n; d.tin += r.i; d.tout += r.o; d.tcw += r.w5 + r.w1; d.tcr += r.cr;
      if (opts.shareModels !== false) { const f = family(D.models[r.m]); d.models[f] = (d.models[f] || 0) + r.c; d.mtok[f] = (d.mtok[f] || 0) + r.i + r.o + r.w5 + r.w1 + r.cr; }
    }
    const round = (v, k) => Math.round(v * Math.pow(10, k)) / Math.pow(10, k);
    const dayList = [...byDay.values()].sort((a, b) => a.d < b.d ? -1 : 1).map(d => {
      for (const f in d.models) d.models[f] = round(d.models[f], 4);
      if (opts.shareModels === false) delete d.mtok;
      d.cost = round(d.cost, 4);
      return d;
    });
    const weeks = [];
    const firstW = M.weekStart(Math.max(M.firstT, since));
    for (let w = firstW; w <= NOW; w += WEEK) {
      const s = M.sumRange(w, w + WEEK);
      if (!weeks.length && !s.n && w + WEEK <= NOW) continue; // nothing before the first active week
      weeks.push({ start: w, end: w + WEEK, cost: round(s.c, 4), msgs: s.n, est: M.calib.week ? round(s.c / M.calib.week * 100, 2) : null, fin: weekEnd(M, w, s.c) });
    }
    const keep = x => x.t >= since;
    return {
      v: 1,
      generatedAt: NOW,
      anchorWeek: M.anchorKnown ? M.anchor : null,
      calib: { week: M.calib.week ? round(M.calib.week, 2) : null, five: M.calib.five ? round(M.calib.five, 2) : null },
      days: dayList,
      weeks,
      samples: M.samples.filter(keep).map(s => ({ t: s.t, fh: s.fh ?? null, sd: s.sd ?? null, r5: s.r5 || null, rw: s.rw || null, src: s.src || null })),
      limitHits: M.hits.filter(keep).map(h => ({ t: h.t, type: h.type, resetsAt: h.resetsAt || null })),
    };
  }

  const api = { build, family, leagueSummary, H, DAY, WEEK, H5 };
  if (typeof module === 'object' && module.exports) module.exports = api;
  else root.UsageModel = api;
})(typeof globalThis !== 'undefined' ? globalThis : this);
