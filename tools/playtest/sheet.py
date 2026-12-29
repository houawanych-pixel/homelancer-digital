#!/usr/bin/env python3
"""sheet.py out.png in.png ...: pictures two across, to look at a whole run in one go."""
import sys
from PIL import Image
P = [Image.open(f).convert('RGB') for f in sys.argv[2:]]; w, h = P[0].size; S = Image.new('RGB', (w * 2, h * ((len(P) + 1) // 2)))
for i, p in enumerate(P): S.paste(p.resize((w, h)), (w * (i % 2), h * (i // 2)))
S.save(sys.argv[1])
