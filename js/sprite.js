// --- Icons and illustrations are SVG symbols in the generated assets folder; once inserted, <use href="#…"> works ---
export function loadSprite() {
  fetch('assets/generated/icons/sprite.svg').then(r => r.text()).then(svg => {
    const box = document.createElement('div');
    // Not display:none — gradients inside hidden symbols would stop rendering
    box.style.cssText = 'position:absolute;width:0;height:0;overflow:hidden';
    box.setAttribute('aria-hidden', 'true');
    box.innerHTML = svg;
    document.body.prepend(box);
  }).catch(e => console.warn('[sprite]', e));
}
