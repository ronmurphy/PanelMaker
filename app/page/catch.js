// Runs before everything else in a page Panel Maker opens unseen: presses its Save GLB, and keeps the model where page.gd fetches it.
(() => {
  for (const T of [Array, String, Object.getPrototypeOf(Int8Array)]) if (!T.prototype.at) T.prototype.at = function (i) { return this[i < 0 ? this.length + i : i]; }; // our kit uses it, and a web view older than 2021 hasn't got it
  const P = window.PM = { data: '', wrong: '' }, wrong = (m, wait = 2500) => setTimeout(() => { P.wrong = P.wrong || String(m && m.message || m || 'something').slice(0, 160); }, wait); // a mistake counts only when no model comes
  addEventListener('error', e => { if (e.message) wrong(e.message); else if (e.target && e.target.type === 'module') wrong('its code can\'t be read'); }, true);
  addEventListener('unhandledrejection', e => wrong(e.reason));
  window.alert = m => wrong(m); window.confirm = () => true; window.prompt = () => ''; window.open = () => null;
  const made = URL.createObjectURL;
  URL.createObjectURL = b => { if (b instanceof Blob) b.slice(0, 4).text().then(t => { if (t !== 'glTF') return; const r = new FileReader(); r.onload = () => { P.data = r.result.slice(r.result.indexOf(',') + 1); }; r.readAsDataURL(b); }); return made.call(URL, b); };
  HTMLAnchorElement.prototype.click = () => {};
  addEventListener('load', () => setTimeout(() => { const b = document.getElementById('save') || [...document.querySelectorAll('button')].find(x => /glb/i.test(x.textContent)); if (b) b.click(); else wrong('it has no button Save GLB'); }, 50));
})();
