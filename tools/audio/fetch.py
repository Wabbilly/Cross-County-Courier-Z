"""Fetches the sources again: python3 fetch.py <folder>. Reads each sound's own page on Freesound (licence, author), then its public preview.
Slow on purpose, one request every few seconds. Freesound often refuses requests from cloud machines: it simply tries again later, at most six rounds.
To add a source: put "<id>": {"url": "<the sound's page>"} in sources.json first. Only CC0, or CC BY with a credit; read the licence it prints."""
import subprocess, json, re, os, time, sys, html
HERE = os.path.dirname(os.path.abspath(__file__)); D = sys.argv[1]; F = HERE + '/sources.json'; S = json.load(open(F)); os.makedirs(D, exist_ok=True)
def get(u, o): return subprocess.run(['curl', '-s', '-m', '40', '-o', o, '-w', '%{http_code}', u], capture_output=True, text=True).stdout
for round in range(6):
    left = [i for i in S if not os.path.exists(f'{D}/{i}.ogg')]
    for i in left:
        p = f'{D}/page.html'; c = get(S[i]['url'], p); time.sleep(2.5)
        if c != '200': continue
        t = open(p, errors='ignore').read(); lic = re.search(r'href="(https?://creativecommons\.org/[^"]+)"[^>]*class="bw-link--black', t); pv = re.search(r'data-static-file-url="([^"]+)-hq\.mp3"', t)
        if not (lic and pv): print(i, 'page not understood, or the sound is gone'); continue
        m = lambda k: html.unescape((re.search(k + r'" content="([^"]*)"', t) or [0, ''])[1])
        S[i].update(title=m('og:audio:title'), author=m('og:audio:artist'), license=lic[1]); print(i, get(pv[1] + '-hq.ogg', f'{D}/{i}.ogg'), S[i]['license'])
json.dump(S, open(F, 'w'), indent=1, ensure_ascii=False)
