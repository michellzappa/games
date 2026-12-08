// The studio's one page list. Every studio page loads this script, which
// draws the same bar at the top: add a page here, not in each page.
//
//   <script src="../nav.js"></script>   (path relative to the page)

const STUDIO_PAGES = [
  { href: 'index.html', label: 'Studio' },
  { href: 'appstore/index.html', label: 'App Store pages', note: 'Every game\'s store panels, search result and listing limits.' },
  { href: 'alibi/icon.html', label: 'ALIBI icon', note: 'Icon concepts from the game\'s tiles. Choose one here.' },
  { href: 'alibi/index.html', label: 'ALIBI pixel board', note: 'Real cases drawn in pixel art, the same way the app draws them.' },
];

(() => {
  const root = new URL('.', document.currentScript.src);
  const here = location.pathname.replace(/\/$/, '/index.html');
  const nav = document.createElement('nav');
  nav.className = 'studio-nav';
  for (const page of STUDIO_PAGES) {
    const url = new URL(page.href, root);
    const a = document.createElement('a');
    a.href = url.pathname;
    a.textContent = page.label;
    if (url.pathname === here) a.setAttribute('aria-current', 'page');
    nav.append(a);
  }
  const style = document.createElement('style');
  style.textContent = `
    .studio-nav { display: flex; gap: 4px; flex-wrap: wrap; margin: -8px 0 18px; font: 13px -apple-system, system-ui, sans-serif; }
    .studio-nav a { padding: 5px 11px; border-radius: 99px; text-decoration: none; color: inherit; opacity: .65; }
    .studio-nav a:hover { opacity: 1; background: rgba(127,127,127,.15); }
    .studio-nav a[aria-current] { opacity: 1; background: rgba(127,127,127,.22); font-weight: 600; }`;
  document.head.append(style);
  document.body.prepend(nav);
})();

