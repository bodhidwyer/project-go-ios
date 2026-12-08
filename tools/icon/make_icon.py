"""Draws the PROJECT GO app icon as SVG: one score ring whose colour runs
from sleep lavender through recovery mint and steps gold to strain ember,
with a lit tip, in light, dark and tinted versions plus the Watch icon.

Run `python3 make_icon.py`, then `node render.js` (needs Playwright) to
get 1024 px PNGs. The PNGs in the asset catalogues must have no alpha.
"""
import math

def pt(cx, cy, r, a):
    t = math.radians(a - 90)
    return cx + r * math.cos(t), cy + r * math.sin(t)

def lerp(c0, c1, t):
    return tuple(round(c0[i] + (c1[i] - c0[i]) * t) for i in range(3))

def hexrgb(h):
    h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

import colorsys
def hsv_lerp(c0, c1, t):
    h0, s0, v0 = colorsys.rgb_to_hsv(*[x / 255 for x in c0])
    h1, s1, v1 = colorsys.rgb_to_hsv(*[x / 255 for x in c1])
    dh = h1 - h0
    if dh > 0.5: dh -= 1
    if dh < -0.5: dh += 1
    h = (h0 + dh * t) % 1
    r, g, b = colorsys.hsv_to_rgb(h, s0 + (s1 - s0) * t, v0 + (v1 - v0) * t)
    return (round(r * 255), round(g * 255), round(b * 255))

def color_at(stops, t):
    for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
        if t <= t1:
            u = (t - t0) / (t1 - t0) if t1 > t0 else 0
            a, b = hexrgb(c0), hexrgb(c1)
            return lerp(a, b, u)
    return hexrgb(stops[-1][1])

def svg(variant, size=1024, watch=False):
    cx = cy = size / 2
    r = 300 if not watch else 282
    w = 132 if not watch else 124
    sweep = 296  # degrees filled, like a score of 82
    if variant == "dark":
        bg = '<radialGradient id="bg" cx="50%" cy="36%" r="78%"><stop offset="0" stop-color="#1F1F29"/><stop offset="0.62" stop-color="#0C0C11"/><stop offset="1" stop-color="#040406"/></radialGradient>'
        stops = [(0, "#9C8CFF"), (0.42, "#3FE0A4"), (0.72, "#F5CD4B"), (1, "#FF6A3D")]
        track = ("#FFFFFF", 0.07); glow = 0.6; disc = True
    elif variant == "light":
        bg = '<radialGradient id="bg" cx="50%" cy="34%" r="82%"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.7" stop-color="#F2F2F6"/><stop offset="1" stop-color="#E4E4EC"/></radialGradient>'
        stops = LIGHT_STOPS
        track = ("#14141A", 0.07); glow = 0.3; disc = False
    else:
        bg = '<radialGradient id="bg" cx="50%" cy="40%" r="75%"><stop offset="0" stop-color="#101010"/><stop offset="1" stop-color="#000000"/></radialGradient>'
        stops = [(0, "#8E8E8E"), (1, "#FFFFFF")]
        track = ("#FFFFFF", 0.1); glow = 0.0; disc = False

    segs, glows = [], []
    n = 300
    for i in range(n):
        a0 = sweep * i / n
        a1 = sweep * (i + 1) / n + 0.6
        x0, y0 = pt(cx, cy, r, a0); x1, y1 = pt(cx, cy, r, min(a1, sweep))
        c = '#%02X%02X%02X' % color_at(stops, i / (n - 1))
        d = f'M {x0:.2f} {y0:.2f} A {r} {r} 0 0 1 {x1:.2f} {y1:.2f}'
        segs.append(f'<path d="{d}" stroke="{c}"/>')
    start_c = '#%02X%02X%02X' % color_at(stops, 0)
    end_c = '#%02X%02X%02X' % color_at(stops, 1)
    sx, sy = pt(cx, cy, r, 0); ex, ey = pt(cx, cy, r, sweep)

    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">', '<defs>', bg,
             '<filter id="blur" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="54"/></filter>',
             '<filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="12"/></filter>',
             '<radialGradient id="disc" cx="50%" cy="20%" r="90%"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.08"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0.01"/></radialGradient>',
             '<linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.32"/><stop offset="0.55" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>',
             '</defs>', f'<rect width="{size}" height="{size}" fill="url(#bg)"/>']
    ring = f'<g fill="none" stroke-width="{w}" stroke-linecap="butt">{"".join(segs)}</g>' \
           f'<circle cx="{sx:.2f}" cy="{sy:.2f}" r="{w/2}" fill="{start_c}"/>' \
           f'<circle cx="{ex:.2f}" cy="{ey:.2f}" r="{w/2}" fill="{end_c}"/>'
    if glow:
        parts.append(f'<g opacity="{glow}" filter="url(#blur)">{ring}</g>')
    # track for the unfilled part
    tx0, ty0 = pt(cx, cy, r, sweep); tx1, ty1 = pt(cx, cy, r, 360)
    parts.append(f'<path d="M {tx0:.2f} {ty0:.2f} A {r} {r} 0 0 1 {tx1:.2f} {ty1:.2f}" fill="none" stroke="{track[0]}" stroke-opacity="{track[1]}" stroke-width="{w}"/>')
    if disc:
        dr = r - w / 2 - 40
        parts.append(f'<circle cx="{cx}" cy="{cy}" r="{dr:.1f}" fill="url(#disc)"/>')
        parts.append(f'<circle cx="{cx}" cy="{cy}" r="{dr - 1.5:.1f}" fill="none" stroke="url(#rim)" stroke-width="3"/>')
    # Draw the start cap under the ring so the track doesn't cover it.
    parts.append(ring)
    if variant != "tinted":
        tip = "#FFE6D8" if variant == "dark" else "#FFF4EC"
        parts.append(f'<circle cx="{ex:.1f}" cy="{ey:.1f}" r="{w*0.22:.1f}" fill="{tip}" opacity="0.85" filter="url(#soft)"/>')
        parts.append(f'<circle cx="{ex:.1f}" cy="{ey:.1f}" r="{w*0.13:.1f}" fill="{tip}"/>')
    else:
        parts.append(f'<circle cx="{ex:.1f}" cy="{ey:.1f}" r="{w*0.13:.1f}" fill="#FFFFFF"/>')
    parts.append('</svg>')
    return "\n".join(parts)

LIGHT_STOPS = [(0, "#8F7DFF"), (0.42, "#2DD597"), (0.72, "#F2C230"), (1, "#FF6533")]

if __name__ == "__main__":
    for variant in ["light", "dark", "tinted"]:
        open(f"{variant}.svg", "w").write(svg(variant))
    open("watch.svg", "w").write(svg("dark", watch=True))
    print("Wrote light.svg, dark.svg, tinted.svg and watch.svg. Render them with: node render.js")
