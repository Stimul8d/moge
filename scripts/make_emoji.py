"""Turn iamcal/emoji-data's emoji.json into the compact file Moge loads."""
import json, sys
src, dst = sys.argv[1:3]
ch = lambda u: ''.join(chr(int(x, 16)) for x in u.split('-'))
TONES = ['1F3FB', '1F3FC', '1F3FD', '1F3FE', '1F3FF']
out = []
for e in sorted(json.load(open(src)), key=lambda e: (e['category'] == 'Component', e['sort_order'])):
    if e['category'] == 'Component':
        continue
    v = e.get('skin_variations') or {}
    tones = [ch(v[t]['unified']) for t in TONES if t in v]
    item = {'emoji': ch(e['unified']), 'names': e['short_names'], 'title': (e['name'] or '').lower()}
    if len(tones) == 5:
        item['tones'] = tones
    out.append(item)
json.dump(out, open(dst, 'w'), ensure_ascii=False, separators=(',', ':'))
print(len(out), 'emoji')
