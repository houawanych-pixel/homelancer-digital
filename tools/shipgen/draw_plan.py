#!/usr/bin/env python3
"""draw_plan.py <ship>: the decks of a shipgen ship as one check sheet (white walls on black, the in-game map colours:
red mech rooms and ways, blue pilot rooms, yellow lifts, door squares in the card colour)."""
import json, sys, os
from PIL import Image, ImageDraw, ImageFont
ship = sys.argv[1] if len(sys.argv) > 1 else 'imperium_capital'
root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
B = json.load(open(os.path.join(root, 'assets', 'facilities' if ship.startswith('facility') else 'holodeck', ship + '.json')))['board']
R, F = B['rooms'], B['fleet']
lock = {}
for l in F['locks']: lock[l['rooms'][0]] = l['key']
KEY = [(60, 220, 90), (255, 220, 40), (255, 140, 30), (255, 50, 50), (190, 70, 255)]
decks = B['info']['deck_names']
S = 0.5 if B["info"].get("setmap") else 0.26 if ship.startswith("station") else 0.36; W, H = int(B['src_w'] * S) + 40, int(B['src_h'] * S) + 70
img = Image.new('RGB', (W * len(decks), H), (0, 0, 0)); d = ImageDraw.Draw(img)
try: font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 11); big = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 15)
except Exception: font = big = None
for n, (y, name) in enumerate(decks):
    ox, oz = n * W + W / 2, H / 2 + 15
    P = lambda x, z: (ox + x * S, oz + z * S)
    d.text((n * W + 10, 6), name, fill=(255, 255, 255), font=big)
    for k, v in R.items():
        if v['y'][0] != y: continue
        r = v['r']; cx, cz, hw, hd = (r[0] + r[1]) / 2, (r[2] + r[3]) / 2, (r[1] - r[0]) / 2, (r[3] - r[2]) / 2
        col = (255, 215, 0) if v['kind'] == 'lift' else (40, 90, 200) if v['kind'] == 'pilot' else (150, 30, 30)
        if v.get('flow'): col = tuple(int(c * 0.6) for c in col)
        if v.get('conn'):
            d.rectangle([P(r[0], r[2]), P(r[1], r[3])], fill=KEY[lock.get(k, 0)])
            continue
        pts = [P(cx + px * hw, cz + pz * hd) for px, pz in v['poly']] if 'poly' in v else [P(r[0], r[2]), P(r[1], r[2]), P(r[1], r[3]), P(r[0], r[3])]
        d.polygon(pts, fill=col, outline=None if v.get('flow') else (255, 255, 255))
        if not v.get('flow'):
            d.line(pts + [pts[0]], fill=(255, 255, 255), width=2)
            lab = v['label'].replace(' ', '\n')
            d.multiline_text(P(cx, cz), lab, fill=(255, 255, 255), font=font, anchor='mm', align='center', spacing=1)
    for c in F['cards']:
        if c['at'][1] == y: p = P(c['at'][0], c['at'][2] + 34); d.ellipse([p[0] - 7, p[1] - 7, p[0] + 7, p[1] + 7], fill=KEY[c['key']], outline=(0, 0, 0))
    for t, v in F['targets'].items():
        if v['at'][1] == y: p = P(v['at'][0], v['at'][2] - 40); d.text(p, 'X ' + t, fill=(0, 255, 255), font=font, anchor='mm')
out = os.path.join('/tmp' if ship.startswith('facility') else os.path.join(root, 'tools', 'shipgen'), ship + '_plan.png'); img.save(out); print(out, img.size)
