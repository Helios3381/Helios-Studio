// --- Entry point for 404.html: icons, language and copyright only (the page has no menu or form) ---
import { COPYRIGHT } from './config.js';
import { initI18n, setLang } from './i18n.js';
import { loadSprite } from './sprite.js';

loadSprite();

document.getElementById('copyright').textContent = COPYRIGHT;
initI18n();
document.querySelectorAll('[data-lang]').forEach(b => b.addEventListener('click', () => setLang(b.dataset.lang)));
