"""Writes assets/audio/CREDITS.md and the Dev Tool's data/sounds.json from built.json (what was made from what) and sources.json (who recorded it).
python3 credits.py <folder for sounds.json>. Fails if a source has no licence or one the game may not use."""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); sys.path.insert(0, HERE)
import recipes as R
B = json.load(open(HERE + '/built.json')); S = json.load(open(HERE + '/sources.json'))
NAME = {'http://creativecommons.org/publicdomain/zero/1.0/': 'CC0', 'https://creativecommons.org/publicdomain/zero/1.0/': 'CC0', 'http://creativecommons.org/licenses/by/3.0/': 'CC BY 3.0', 'http://creativecommons.org/licenses/by/4.0/': 'CC BY 4.0', 'https://creativecommons.org/licenses/by/4.0/': 'CC BY 4.0'}
lic = lambda i: NAME[S[i]['license']]
game = {k: v for k, v in B.items() if '/' not in k and v['name'] in R.SOUNDS}; alt = {k: v for k, v in B.items() if '/' in k and v['name'] in R.B}
have = set(f for f in os.listdir(ROOT + '/assets/audio') if f.rsplit('.')[-1] in ('ogg', 'wav')); assert have == set(game), ('files and built.json differ', have ^ set(game))
used = sorted({i for v in game.values() for i in v['from']}, key=int); by = [i for i in used if lic(i) != 'CC0']
def line(i): return f"\"{S[i]['title']}\" by {S[i]['author']} (freesound.org/s/{i}), {lic(i)}, changed"
o = ['# Sound credits', '', f"{len(game)} files, {len(R.SOUNDS)} sounds, made from {len(used)} recordings on Freesound. Every licence was read on the sound's own page. Nothing is generated.", '',
     'Credit the game must show: ' + ('none. Every recording in the game is CC0 (public domain).' if not by else '; '.join(line(i) for i in by)), '',
     'What was changed, for all of them: mixed to mono, cut, filtered, levelled to one loudness, often pitched or layered with others, loops closed. The exact steps of each file are in `tools/audio/recipes.py`.',
     'The sources are the 192 kbps Ogg previews Freesound offers without signing in.', '', 'The music is not in here. It is our own: `assets/music/README.md`.', '', '## Files', '', '| File | Made from | Built |', '|---|---|---|']
for f in sorted(game): o.append(f"| {f} | {', '.join(f'[{i}](https://freesound.org/s/{i}/)' for i in sorted(game[f]['from'], key=int))} | {game[f]['made']} |")
o += ['', '## Recordings', '', '| Freesound | Title | Author | Licence |', '|---|---|---|---|']
esc = lambda t: t.replace('|', '/')
for i in used: o.append(f"| [{i}]({S[i]['url']}) | {esc(S[i]['title'])} | {esc(S[i]['author'])} | {lic(i)} |")
open(ROOT + '/assets/audio/CREDITS.md', 'w').write('\n'.join(o) + '\n')
if len(sys.argv) > 1:
    out = {'groups': []}; seen = set()
    for g, rows in R.ABOUT:
        L = []
        for name, words, where in rows:
            seen.add(name); pick = lambda T: [f for f, v in sorted(T.items(), key=lambda kv: kv[1]['take']) if v['name'] == name]
            ids = sorted({i for f in pick(game) + pick(alt) for i in B[f]['from']}, key=int)
            L.append({'id': name, 'n': words, 'w': where, 'loop': name in R.LOOPS, 'f': pick(game), 'b': pick(alt), 'src': ids})
        out['groups'].append({'n': g, 's': L})
    assert seen == set(R.SOUNDS), seen ^ set(R.SOUNDS)
    ids = sorted({i for v in list(game.values()) + list(alt.values()) for i in v['from']}, key=int); out['src'] = {i: [S[i]['title'], S[i]['author'], lic(i), S[i]['url']] for i in ids}
    json.dump(out, open(sys.argv[1] + '/sounds.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print(len(game), 'files', len(used), 'sources; needing credit:', by, '; in the runners-up:', sorted({i for v in alt.values() for i in v['from'] if lic(i) != 'CC0'}))
