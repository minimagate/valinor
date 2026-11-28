// The page comes into focus as one text: a single wave sweeps every word and the
// logo in reading order, on load.
const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
const WAVE = 1.6; // seconds for the wave to sweep the whole page
const main = document.querySelector('main')!;
if (!reduce) {
  const items = main.querySelectorAll<HTMLElement>('[data-words], .logo');
  let total = 0;
  items.forEach((el) => {
    if (el.matches('[data-words]')) total += (el.textContent?.match(/\S/g) || []).length;
  });
  const step = WAVE / Math.max(total, 1);
  let i = 0;
  const at = () => `${(0.15 + i * step).toFixed(3)}s`;
  const wrap = (node: Node, into: Node) => {
    (node.textContent || '').split(/(\s+)/).forEach((part) => {
      if (!part) return;
      if (/^\s+$/.test(part)) return into.appendChild(document.createTextNode(part));
      const w = document.createElement('span');
      w.className = 'word';
      w.textContent = part;
      w.style.animationDelay = at();
      i += part.length;
      into.appendChild(w);
    });
  };
  items.forEach((el) => {
    if (!el.matches('[data-words]')) return el.style.setProperty('--d', at());
    const nodes = [...el.childNodes];
    el.textContent = '';
    nodes.forEach((n) => {
      if (n.nodeType === Node.TEXT_NODE) return wrap(n, el);
      const c = n.cloneNode(false);
      wrap(n, c);
      el.appendChild(c);
    });
  });
}
requestAnimationFrame(() => requestAnimationFrame(() => main.classList.add('in')));
document.documentElement.classList.add('ready');
