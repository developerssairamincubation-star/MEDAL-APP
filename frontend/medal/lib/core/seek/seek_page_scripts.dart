// lib/core/seek/seek_page_scripts.dart
// JavaScript injected into the SEEK course pages (framerspace.com) and into the
// Canva video player. Both talk back to Flutter through the `MedalBridge`
// JavaScript channel with small JSON messages.
//
// Watching is measured as coverage: the seconds of a video that actually played
// in order. Jumps (seeking ahead) add nothing, so dragging the slider to the end
// does not count as watching. A video is complete at 95% coverage.

import 'dart:convert';

/// Share of a video's seconds that must have played for it to count as watched.
const double kSeekWatchedThreshold = 0.95;

/// Script for a FramerSpace chapter page.
///
/// * hides the site's own header, breadcrumbs, course rail and "Mark as Done"
///   button (they need a FramerSpace login and would navigate away);
/// * tracks every YouTube video in the page through the YouTube embed API;
/// * replaces every Canva video with a card that asks Flutter to open it in
///   the Canva player screen (a cross-origin iframe cannot be tracked);
/// * reports `{type:'videos', videos:[...], ready}` whenever something changes,
///   `{type:'done', id}` when a video is finished, `{type:'openCanva', id, url}`
///   when a Canva card is tapped and `{type:'scrolledEnd'}` at the page end.
///
/// [watchedIds] are videos already finished earlier; they start as done.
String seekChapterPageScript(Iterable<String> watchedIds) {
  final done = jsonEncode(watchedIds.toList());
  return '''
(function(){
  var preset = $done;
  if (window.__medal) { window.__medal.preset(preset); window.__medal.scan(); return; }
  var THRESHOLD = $kSeekWatchedThreshold;
  function post(o){ try { MedalBridge.postMessage(JSON.stringify(o)); } catch(e){} }

  var css = document.createElement('style');
  css.textContent =
    'header.new-site-header,#new-site-primary-navigation,nav.cl-breadcrumbs,nav.cl-rail,' +
    '.MuiDrawer-root,.medal-hidden{display:none!important}' +
    '.medal-canva-card{box-sizing:border-box;width:100%;min-height:180px;border-radius:14px;' +
    'background:#0f2a44;color:#fff;display:flex;flex-direction:column;align-items:center;' +
    'justify-content:center;gap:8px;cursor:pointer;font-family:Inter,Roboto,sans-serif;padding:16px;text-align:center}' +
    '.medal-canva-card .medal-play{width:56px;height:56px;border-radius:50%;background:#0467B6;' +
    'display:flex;align-items:center;justify-content:center;font-size:26px}' +
    '.medal-canva-card.medal-done{background:#14532d}' +
    '.medal-canva-card .medal-title{font-weight:700;font-size:15px}' +
    '.medal-canva-card .medal-status{font-size:12.5px;opacity:.85}';
  (document.head || document.documentElement).appendChild(css);

  var doneSet = {};
  preset.forEach(function(id){ doneSet[id] = true; });
  var vids = {};      // id -> state
  var order = [];     // ids in page order
  var ytFrames = [];  // tracked YouTube iframes

  function ytId(src){ var m = /youtube(?:-nocookie)?\\.com\\/embed\\/([\\w-]{6,})/.exec(src || ''); return m && m[1]; }
  function canvaId(src){ var m = /canva\\.com\\/design\\/([\\w-]+)\\/[^\\/]+\\/watch/.exec(src || ''); return m && m[1]; }

  function video(id, kind){
    if (!vids[id]) {
      vids[id] = { id: id, kind: kind, cov: {}, covered: 0, dur: 0, last: null, done: !!doneSet[id], pct: doneSet[id] ? 1 : 0 };
      order.push(id);
    }
    return vids[id];
  }

  // The module has rendered: plenty of text, or (like the surveys) a little
  // text plus embedded content.
  function contentReady(){
    var main = document.querySelector('main');
    if (!main) return false;
    var len = (main.innerText || '').length;
    return len > 300 || (len > 20 && !!main.querySelector('iframe'));
  }

  var reportTimer = null;
  function report(){
    clearTimeout(reportTimer);
    reportTimer = setTimeout(function(){
      post({ type: 'videos', ready: contentReady(), videos: order.map(function(id){
        var v = vids[id]; return { id: id, kind: v.kind, done: v.done, pct: v.pct };
      })});
    }, 250);
  }

  function finish(v){
    if (v.done) return;
    v.done = true; v.pct = 1;
    post({ type: 'done', id: v.id });
    paintCard(v);
    report();
  }

  // Records playback at time t (seconds). Only steps of up to 3 s count, so
  // seeking forward never adds coverage.
  function track(v, t){
    if (typeof t !== 'number' || isNaN(t)) return;
    if (v.last !== null) {
      var dt = t - v.last;
      if (dt > 0 && dt <= 3) {
        for (var s = Math.floor(v.last); s < Math.floor(t) + (t >= v.dur - 1 ? 1 : 0); s++) {
          if (!v.cov[s]) { v.cov[s] = 1; v.covered++; }
        }
      }
    }
    v.last = t;
    if (v.dur > 0 && !v.done) {
      var need = Math.max(1, Math.floor(v.dur));
      var pct = Math.min(1, v.covered / need);
      if (Math.abs(pct - v.pct) >= 0.02) { v.pct = pct; report(); }
      if (pct >= THRESHOLD) finish(v);
    }
  }

  function setupYouTube(f, id){
    if (f.__medal) return; f.__medal = true;
    var v = video('yt:' + id, 'youtube');
    f.__medalVideo = v;
    ytFrames.push(f);
    try {
      var u = new URL(f.src, location.href);
      if (u.searchParams.get('enablejsapi') !== '1') {
        u.searchParams.set('enablejsapi', '1');
        u.searchParams.set('origin', location.origin);
        f.src = u.toString();
      }
    } catch(e) {}
    var tries = 0;
    var hs = setInterval(function(){
      if (f.__medalListening || tries++ > 60 || !f.isConnected) { clearInterval(hs); return; }
      try { f.contentWindow.postMessage(JSON.stringify({ event: 'listening', id: v.id, channel: 'widget' }), '*'); } catch(e) {}
    }, 500);
  }

  window.addEventListener('message', function(e){
    if (!/youtube(-nocookie)?\\.com\$/.test(String(e.origin))) return;
    var f = null;
    for (var i = 0; i < ytFrames.length; i++) { if (ytFrames[i].contentWindow === e.source) { f = ytFrames[i]; break; } }
    if (!f) return;
    f.__medalListening = true;
    var d; try { d = typeof e.data === 'string' ? JSON.parse(e.data) : e.data; } catch(x) { return; }
    if (!d || !d.info) return;
    var v = f.__medalVideo, info = d.info;
    if (typeof info.duration === 'number' && info.duration > 0) v.dur = info.duration;
    if (typeof info.currentTime === 'number') track(v, info.currentTime);
    if (info.playerState === 0 && v.dur > 0) track(v, v.dur);
  });

  function paintCard(v){
    if (!v.card) return;
    var n = 0; for (var i = 0; i < order.length; i++) { if (vids[order[i]].kind === 'canva') { n++; if (order[i] === v.id) break; } }
    v.card.className = 'medal-canva-card' + (v.done ? ' medal-done' : '');
    var status = v.done ? 'Watched \\u2713' : (v.pct > 0 ? 'Not finished (' + Math.round(v.pct * 100) + '% watched). Tap to watch it to the end' : 'Tap to play');
    v.card.innerHTML = '<div class="medal-play">' + (v.done ? '\\u2713' : '\\u25B6') + '</div>' +
      '<div class="medal-title">Video ' + n + '</div><div class="medal-status">' + status + '</div>';
  }

  function setupCanva(f, id, src){
    if (f.__medal) return; f.__medal = true;
    var v = video('canva:' + id, 'canva');
    var card = document.createElement('div');
    var abs = getComputedStyle(f).position === 'absolute';
    if (abs) { card.style.position = 'absolute'; card.style.inset = '0'; card.style.minHeight = '0'; }
    else if (f.offsetHeight > 180) { card.style.height = f.offsetHeight + 'px'; }
    card.addEventListener('click', function(ev){ ev.preventDefault(); post({ type: 'openCanva', id: v.id, url: src }); });
    f.parentNode.insertBefore(card, f);
    f.classList.add('medal-hidden');
    f.src = 'about:blank';
    v.card = card;
    paintCard(v);
  }

  function scan(){
    var frames = document.querySelectorAll('iframe');
    for (var i = 0; i < frames.length; i++) {
      var f = frames[i], src = f.getAttribute('src') || '';
      var y = ytId(src); if (y) { setupYouTube(f, y); continue; }
      var c = canvaId(src); if (c) setupCanva(f, c, src);
    }
    var buttons = document.querySelectorAll('button');
    for (var j = 0; j < buttons.length; j++) {
      if (/^mark as (done|complete)/i.test((buttons[j].innerText || '').trim())) buttons[j].classList.add('medal-hidden');
    }
    report();
    checkEnd();
  }

  var scanTimer = null;
  new MutationObserver(function(){ clearTimeout(scanTimer); scanTimer = setTimeout(scan, 400); })
    .observe(document.documentElement, { childList: true, subtree: true });

  // Reached when the reader scrolls to the bottom, or at once for a page too
  // short to scroll.
  var endSent = false;
  function checkEnd(){
    if (endSent || !contentReady()) return;
    var el = document.scrollingElement || document.documentElement;
    if (window.innerHeight + window.scrollY >= el.scrollHeight - 300) { endSent = true; post({ type: 'scrolledEnd' }); }
  }
  window.addEventListener('scroll', checkEnd, { passive: true });

  window.__medal = {
    scan: scan,
    preset: function(ids){ ids.forEach(function(id){ doneSet[id] = true; if (vids[id]) { vids[id].done = true; vids[id].pct = 1; paintCard(vids[id]); } }); report(); },
    canvaProgress: function(id, pct, done){
      var v = vids[id]; if (!v) return;
      if (done) { finish(v); return; }
      v.pct = Math.max(v.pct, pct); paintCard(v); report();
    }
  };
  scan();
})();
''';
}

/// Script for a Canva "watch" embed opened on its own. Canva has no playback
/// API, but its player shows the elapsed time and the length: on phones as two
/// <time> elements ("0:18", "3:49"), on desktop as one "0:18 / 3:49" label.
/// They are read every 700 ms. Posts `{t, dur, pct}` (seconds, seconds, 0..1).
const String seekCanvaPlayerScript = r'''
(function(){
  if (window.__medalCanva) return; window.__medalCanva = true;
  var clock = /^\d+(:\d\d)+$/, pair = /^\d+(:\d\d)+ \/ \d+(:\d\d)+$/;
  function secs(s){ return s.split(':').reduce(function(a, b){ return a * 60 + (+b); }, 0); }
  var label = null, cov = {}, covered = 0, last = null;
  function findLabel(){
    var els = document.querySelectorAll('label, span, div, p');
    for (var i = 0; i < els.length; i++) {
      var e = els[i];
      if (e.children.length === 0 && pair.test((e.textContent || '').trim())) return e;
    }
    return null;
  }
  // Returns [elapsed, length] in seconds, or null when the player shows no time.
  function readTime(){
    var times = [].filter.call(document.querySelectorAll('time'), function(e){ return clock.test((e.textContent || '').trim()); });
    if (times.length >= 2) return [secs(times[0].textContent.trim()), secs(times[times.length - 1].textContent.trim())];
    if (!label || !label.isConnected) label = findLabel();
    if (!label) return null;
    var parts = label.textContent.trim().split(' / ');
    return [secs(parts[0]), secs(parts[1])];
  }
  setInterval(function(){
    var time = readTime();
    if (!time) return;
    var t = time[0], dur = time[1];
    if (!dur) return;
    if (last !== null) {
      var dt = t - last;
      if (dt > 0 && dt <= 3) {
        for (var s = last; s < t + (t >= dur ? 1 : 0); s++) {
          if (s < dur && !cov[s]) { cov[s] = 1; covered++; }
        }
      }
    }
    last = t;
    try { MedalBridge.postMessage(JSON.stringify({ t: t, dur: dur, pct: Math.min(1, covered / dur) })); } catch(e) {}
  }, 700);
})();
''';
