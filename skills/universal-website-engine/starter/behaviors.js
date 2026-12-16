/* Optional behaviours. Use only what the project needs. Observe wrappers, never elements clipped with clip-path. */
(function () {
  var $ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };
  /* reveal on scroll, with a scroll-based fallback */
  var io = 'IntersectionObserver' in window ? new IntersectionObserver(function (es) { es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); } }); }, { threshold: .1 }) : null;
  $('.reveal').forEach(function (e) { if (io) io.observe(e); else e.classList.add('in'); });
  addEventListener('scroll', function () { $('.reveal:not(.in)').forEach(function (e) { var r = e.getBoundingClientRect(); if (r.top < innerHeight * .92 && r.bottom > 0) e.classList.add('in'); }); }, { passive: true });
  /* mobile nav: <button data-nav-toggle aria-controls="nav" aria-expanded="false"> + <nav id="nav" hidden> */
  $('[data-nav-toggle]').forEach(function (b) { b.addEventListener('click', function () { var open = b.getAttribute('aria-expanded') === 'true'; b.setAttribute('aria-expanded', String(!open)); document.getElementById(b.getAttribute('aria-controls')).hidden = open; }); });
  /* tabs: [data-tabs] > [role=tab][aria-controls] and [role=tabpanel] */
  $('[data-tabs]').forEach(function (t) { var tabs = $('[role=tab]', t); tabs.forEach(function (tab) { tab.addEventListener('click', function () { tabs.forEach(function (x) { x.setAttribute('aria-selected', String(x === tab)); document.getElementById(x.getAttribute('aria-controls')).hidden = x !== tab; }); }); }); });
  /* lightbox: <img data-lightbox src="..."> opens a <dialog id="lb"><img id="lbi"></dialog> */
  var lb = document.getElementById('lb'), lbi = document.getElementById('lbi');
  if (lb && lbi) { $('[data-lightbox]').forEach(function (im) { im.style.cursor = 'zoom-in'; im.addEventListener('click', function () { lbi.src = im.currentSrc || im.src; lbi.alt = im.alt; lb.showModal(); }); }); lb.addEventListener('click', function () { lb.close(); }); }
  /* optional hash router: router({home:fn, about:fn}) calls the view function; unknown hash = home. Also handle clicks, not only hashchange. */
  window.router = function (views) {
    function go(h) { (views[h] || views.home)(); }
    document.addEventListener('click', function (e) { var a = e.target.closest && e.target.closest('a[href^="#"]'); if (!a) return; var h = a.getAttribute('href').slice(1); if (views[h]) { e.preventDefault(); location.hash = h; go(h); } });
    addEventListener('hashchange', function () { go(location.hash.slice(1)); });
    go(location.hash.slice(1));
  };
})();
