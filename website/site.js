(function () {
  var KEY = 'getscore_theme', root = document.documentElement;
  // Opened inside the app (Settings > Privacy policy / Terms): app=1 hides the
  // site menu and footer, theme=light|dark matches the app.
  var q = new URLSearchParams(location.search), forced = q.get('theme');
  var inApp = q.get('app') === '1';
  if (inApp) root.classList.add('inapp');
  function get() {
    if (forced === 'dark' || forced === 'light') return forced;
    try { return localStorage.getItem(KEY) || 'dark'; } catch (e) { return 'dark'; }
  }
  function apply(t) { if (t === 'dark') root.setAttribute('data-theme', 'dark'); else root.removeAttribute('data-theme'); }
  apply(get());
  root.classList.add('js');
  document.addEventListener('DOMContentLoaded', function () {
    if (inApp) document.querySelectorAll('a[href="/privacy"],a[href="/terms"]').forEach(function (a) {
      a.setAttribute('href', a.getAttribute('href') + location.search);
    });
    var tg = document.getElementById('theme-btn');
    if (tg) tg.addEventListener('click', function () {
      var n = get() === 'dark' ? 'light' : 'dark';
      try { localStorage.setItem(KEY, n); } catch (e) {}
      apply(n);
    });
    var btn = document.getElementById('menu-btn'), closeBtn = document.getElementById('menu-close'),
        ov = document.getElementById('overlay'), dr = document.getElementById('drawer');
    function setOpen(o) {
      dr.classList.toggle('open', o); ov.classList.toggle('open', o);
      document.body.style.overflow = o ? 'hidden' : '';
      btn.setAttribute('aria-expanded', o ? 'true' : 'false');
    }
    if (btn && dr && ov) {
      btn.addEventListener('click', function () { setOpen(true); });
      closeBtn.addEventListener('click', function () { setOpen(false); });
      ov.addEventListener('click', function () { setOpen(false); });
      dr.querySelectorAll('a').forEach(function (a) { a.addEventListener('click', function () { setOpen(false); }); });
      document.addEventListener('keydown', function (e) { if (e.key === 'Escape') setOpen(false); });
    }
    var items = document.querySelectorAll('.rv');
    if (!('IntersectionObserver' in window)) { items.forEach(function (e) { e.classList.add('in'); }); return; }
    var io = new IntersectionObserver(function (es) {
      es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); } });
    }, { threshold: 0.08 });
    items.forEach(function (e) { io.observe(e); });
  });
})();
