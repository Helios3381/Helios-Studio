#!/usr/bin/env python3
"""Draws Lio, the Helios Studio mascot (a round little sun), as SVG.

Writes assets/generated/mascot/lio-<pose>.svg (400x400, transparent background)
and lio-sheet.svg (all poses, top row on the light site background, bottom row on the dark one).
Colours follow the logo: polished gold sun, navy ink, warm cream.
Usage: python3 tools/make-mascot.py
"""
import math
import os

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'generated', 'mascot')

GOLD_HI, GOLD, GOLD_MID, GOLD_DEEP = '#fff1c4', '#f0cd7a', '#d9a046', '#a8732a'
NAVY, NAVY2, BLUSH, DROP = '#1c2333', '#222c47', '#f28b6b', '#8fc3ee'
CX, CY, R = 200, 212, 92

DEFS = f'''<defs>
  <radialGradient id="m-body" cx=".36" cy=".3" r=".75"><stop offset="0" stop-color="{GOLD_HI}"/><stop offset=".45" stop-color="{GOLD}"/><stop offset="1" stop-color="{GOLD_MID}"/></radialGradient>
  <linearGradient id="m-ray" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6dc95"/><stop offset=".55" stop-color="{GOLD_MID}"/><stop offset="1" stop-color="{GOLD_DEEP}"/></linearGradient>
  <radialGradient id="m-halo" r=".5"><stop offset="0" stop-color="{GOLD}" stop-opacity=".35"/><stop offset="1" stop-color="{GOLD}" stop-opacity="0"/></radialGradient>
</defs>'''


def rays(cy, tips):
    """Crown of tapered logo rays over the top only, leaving room for the feet.

    Wide bases and round joins keep the crown soft rather than spiky.
    """
    span, step, r_in, half_w = 112.5, 22.5, 92, 17
    d = ''
    for i in range(int(2 * span / step) + 1):
        t = math.radians(-90 - span + i * step)
        dw, tip = half_w / r_in, tips[i % len(tips)]
        p = [(CX + r_in * math.cos(t - dw), cy + r_in * math.sin(t - dw)),
             (CX + tip * math.cos(t), cy + tip * math.sin(t)),
             (CX + r_in * math.cos(t + dw), cy + r_in * math.sin(t + dw))]
        d += 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in p) + 'Z'
    return f'<path d="{d}" fill="url(#m-ray)" stroke="{GOLD_MID}" stroke-width="9" stroke-linejoin="round"/>'


def arm(cy, deg):
    """Stubby arm on the body edge pointing outwards at `deg` (0 = right, -90 = up)."""
    t = math.radians(deg)
    # Far enough out that the arm clears the body and reads over the rays
    x, y = CX + (R + 14) * math.cos(t), cy + (R + 14) * math.sin(t)
    return (f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="16" ry="28" fill="{GOLD}" stroke="{GOLD_DEEP}" stroke-width="3" '
            f'transform="rotate({deg - 90} {x:.1f} {y:.1f})"/>')


def hand(x, y):
    return f'<circle cx="{x}" cy="{y}" r="13" fill="{GOLD}" stroke="{GOLD_DEEP}" stroke-width="3"/>'


def eyes(cy, kind, gx=0, gy=0):
    """Eye styles; gx/gy shift the gaze."""
    y, out = cy - 4, ''
    for x in (170, 230):
        if kind == 'open':
            ex, ey = x + gx, y + gy
            out += (f'<ellipse cx="{ex}" cy="{ey}" rx="12" ry="16" fill="{NAVY}"/>'
                    f'<circle cx="{ex - 3.8:.1f}" cy="{ey - 6:.1f}" r="5" fill="#fff"/>'
                    f'<circle cx="{ex + 4.2:.1f}" cy="{ey + 6.4:.1f}" r="2.4" fill="#fff" opacity=".8"/>')
        elif kind == 'happy':
            out += f'<path d="M{x - 13} {y + 5}Q{x} {y - 12} {x + 13} {y + 5}" fill="none" stroke="{NAVY}" stroke-width="5.5" stroke-linecap="round"/>'
        elif kind == 'squeeze':
            s = 1 if x < CX else -1
            out += f'<path d="M{x - 11 * s} {y - 9}L{x + 9 * s} {y}L{x - 11 * s} {y + 9}" fill="none" stroke="{NAVY}" stroke-width="5.5" stroke-linecap="round" stroke-linejoin="round"/>'
        elif kind == 'sleep':
            out += f'<path d="M{x - 13} {y}Q{x} {y + 11} {x + 13} {y}" fill="none" stroke="{NAVY}" stroke-width="5" stroke-linecap="round"/>'
    return out


def mouth(cy, kind):
    y = cy + 22
    if kind == 'smile':
        return (f'<path d="M184 {y}Q200 {y + 24} 216 {y}Z" fill="{NAVY}" stroke="{NAVY}" stroke-width="4" stroke-linejoin="round"/>'
                f'<path d="M192 {y + 11}Q200 {y + 6} 208 {y + 11}Q204 {y + 18} 200 {y + 18}Q196 {y + 18} 192 {y + 11}Z" fill="{BLUSH}"/>')
    if kind == 'grin':
        return (f'<path d="M178 {y - 2}Q200 {y + 36} 222 {y - 2}Z" fill="{NAVY}" stroke="{NAVY}" stroke-width="4" stroke-linejoin="round"/>'
                f'<path d="M188 {y + 16}Q200 {y + 8} 212 {y + 16}Q206 {y + 27} 200 {y + 27}Q194 {y + 27} 188 {y + 16}Z" fill="{BLUSH}"/>')
    if kind == 'o':
        return f'<ellipse cx="208" cy="{y + 6}" rx="6" ry="7.5" fill="{NAVY}"/>'
    if kind == 'wavy':
        return f'<path d="M182 {y + 8}q4.5-7 9 0t9 0t9 0t9 0" fill="none" stroke="{NAVY}" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>'
    if kind == 'calm':
        return f'<path d="M190 {y + 4}Q200 {y + 12} 210 {y + 4}" fill="none" stroke="{NAVY}" stroke-width="4.5" stroke-linecap="round"/>'
    return ''


def sparkle(x, y, s, fill=GOLD):
    return f'<path d="M{x} {y - s}Q{x} {y} {x + s} {y}Q{x} {y} {x} {y + s}Q{x} {y} {x - s} {y}Q{x} {y} {x} {y - s}Z" fill="{fill}"/>'


def lio(eye='open', gaze=(0, 0), mouth_kind='smile', arms=(-155, 35), lift=0, tips=(148, 126),
        behind='', front='', feet=True):
    """Builds one pose; `behind` is drawn before the body, `front` after the face."""
    cy = CY - lift
    parts = [f'<circle cx="{CX}" cy="{cy - 10}" r="175" fill="url(#m-halo)"/>',
             f'<ellipse cx="200" cy="334" rx="{72 - lift}" ry="9" fill="{NAVY}" opacity=".14"/>',
             behind, rays(cy, tips)]
    if feet:
        parts.append(f'<ellipse cx="172" cy="{cy + 94}" rx="22" ry="13" fill="{GOLD_MID}"/><ellipse cx="228" cy="{cy + 94}" rx="22" ry="13" fill="{GOLD_MID}"/>')
    parts += [arm(cy, a) for a in arms]
    parts += [f'<circle cx="{CX}" cy="{cy}" r="{R}" fill="url(#m-body)" stroke="{GOLD_DEEP}" stroke-width="3"/>',
              f'<ellipse cx="164" cy="{cy - 52}" rx="30" ry="15" fill="#fff" opacity=".5" transform="rotate(-32 164 {cy - 52})"/>',
              eyes(cy, eye, *gaze),
              ''.join(f'<ellipse cx="{x}" cy="{cy + 24}" rx="14" ry="8" fill="{BLUSH}" opacity=".5"/>' for x in (146, 254)),
              mouth(cy, mouth_kind), front]
    return ''.join(parts)


def headphones(cy=CY):
    return (f'<path d="M106 {cy - 6}A94 94 0 0 1 294 {cy - 6}" fill="none" stroke="{NAVY2}" stroke-width="11" stroke-linecap="round"/>'
            f'<rect x="88" y="{cy - 28}" width="30" height="54" rx="13" fill="{NAVY2}"/><rect x="282" y="{cy - 28}" width="30" height="54" rx="13" fill="{NAVY2}"/>'
            f'<circle cx="103" cy="{cy - 1}" r="6" fill="{GOLD}"/><circle cx="297" cy="{cy - 1}" r="6" fill="{GOLD}"/>')


def controller(cy=CY):
    y = cy + 46
    return (f'<rect x="146" y="{y}" width="108" height="46" rx="22" fill="{NAVY2}" stroke="#0a0e18" stroke-width="2"/>'
            f'<path d="M169 {y + 14}h6v6h6v6h-6v6h-6v-6h-6v-6h6z" fill="{GOLD}"/>'
            f'<circle cx="226" cy="{y + 16}" r="5.5" fill="{GOLD}"/><circle cx="238" cy="{y + 28}" r="5.5" fill="{BLUSH}"/>'
            + hand(146, y + 30) + hand(254, y + 30))


POSES = {
    # Greeting: the default pose for the site and introductions
    'wave': lio(),
    # Celebrating: launches, thank-you pages, finished forms
    'cheer': lio(eye='happy', mouth_kind='grin', arms=(-138, -42), lift=14, tips=(156, 132),
                 front=sparkle(96, 92, 14) + sparkle(312, 78, 11) + sparkle(326, 150, 8, '#f6dc95') + sparkle(78, 160, 8, '#f6dc95')),
    # Thinking: FAQ, "how we work", loading
    'think': lio(gaze=(6, -6), mouth_kind='o', arms=(150,),
                 front=hand(248, 258) + ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{GOLD}" opacity=".85"/>'
                                                for x, y, r in ((290, 104, 6), (312, 78, 9), (338, 46, 13)))),
    # Oops: 404 and error pages
    'oops': lio(eye='squeeze', mouth_kind='wavy', arms=(160, 20), tips=(136, 118),
                front=f'<path d="M296 112Q306 128 306 136A10 10 0 0 1 286 136Q286 128 296 112Z" fill="{DROP}"/>'),
    # Playing: games, the studio at work
    'play': lio(eye='happy', mouth_kind='smile', arms=(), front=headphones() + controller()),
    # Sleeping: offline, maintenance, quiet states
    'sleep': lio(eye='sleep', mouth_kind='calm', arms=(150, 30), tips=(140, 122),
                 front=''.join(f'<path d="M{x} {y}h{s}l-{s} {s}h{s}" fill="none" stroke="#8fb4ee" stroke-width="{s / 5:.1f}" stroke-linecap="round" stroke-linejoin="round"/>'
                               for x, y, s in ((290, 118, 16), (318, 86, 22), (346, 46, 28)))),
}


def svg(body, w=400, h=400):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{DEFS}{body}</svg>\n'


def sheet(names):
    """All poses in a grid: first row on the light site background, second row on the dark one."""
    cols, w, pad = 3, 400, 20
    rows = (len(names) + cols - 1) // cols
    out = [f'<rect width="{cols * w + (cols + 1) * pad}" height="{rows * w + (rows + 1) * pad}" fill="#f3ead9"/>']
    for i, n in enumerate(names):
        x, y = pad + (i % cols) * (w + pad), pad + (i // cols) * (w + pad)
        bg = '#fffdf9' if i // cols % 2 == 0 else '#182134'
        out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{w}" rx="24" fill="{bg}"/><g transform="translate({x} {y})">{POSES[n]}</g>')
    return svg(''.join(out), cols * w + (cols + 1) * pad, rows * w + (rows + 1) * pad)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for name, body in POSES.items():
        with open(os.path.join(OUT, f'lio-{name}.svg'), 'w', encoding='utf-8') as f:
            f.write(svg(body))
    with open(os.path.join(OUT, 'lio-sheet.svg'), 'w', encoding='utf-8') as f:
        f.write(sheet(list(POSES)))
    print('wrote', os.path.normpath(OUT))
