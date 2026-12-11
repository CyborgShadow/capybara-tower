// Service worker registration and the update button (kept out of index.html so the CSP
// can forbid inline scripts).
// Updates: sw.js fetches the app network-first, so a normal reload is always current.
// A copy left open checks again when it comes back into view and offers a one-tap refresh.
if ('serviceWorker' in navigator && location.protocol === 'https:') {
  const hadSW = !!navigator.serviceWorker.controller;
  navigator.serviceWorker.register('sw.js', {updateViaCache: 'none'}).then(reg => {
    document.addEventListener('visibilitychange', () => { if (!document.hidden) reg.update().catch(() => {}); });
  }).catch(() => {});
  navigator.serviceWorker.addEventListener('controllerchange', () => {
    if (!hadSW) return;
    const b = document.getElementById('upd');
    b.style.display = 'block';
    b.onclick = () => location.reload();
  });
}
window.addEventListener('flutter-first-frame', () => {
  const s = document.getElementById('splash');
  s.style.opacity = 0; setTimeout(() => s.remove(), 350);
});
