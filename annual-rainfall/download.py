"""Freeze a fresh, local-only GHCN-Daily airport snapshot for annual rainfall.

Existing source snapshots elsewhere in this repository are never replaced.
An existing release is hash-verified without a network refresh.
"""
from pathlib import Path
import datetime as dt
import hashlib
import json
import subprocess

REPO = Path(__file__).resolve().parent.parent
ROOT = REPO / 'local-data/daily-weather/ghcnd-2026-12-15'
SOURCES = (
    ('USW00093805.dly', 'https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly'),
    ('ghcnd_readme.txt', 'https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt'),
)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    ROOT.mkdir(parents=True, exist_ok=True)
    if subprocess.run(['git', 'check-ignore', '-q', str(ROOT)], cwd=REPO).returncode:
        raise SystemExit('Daily data destination must be Git-ignored')
    if subprocess.check_output(['git', 'ls-files', '--', 'local-data'], cwd=REPO).strip():
        raise SystemExit('Downloaded local-data files must remain untracked')
    manifest = ROOT / 'download_manifest.json'
    if manifest.exists():
        for item in json.loads(manifest.read_text())['files']:
            path = ROOT / item['file']
            if not path.is_file() or sha256(path) != item['sha256']:
                raise SystemExit('Daily release hash mismatch: ' + str(path))
        print('Verified existing daily snapshot:', ROOT)
        return
    records = []
    for name, url in SOURCES:
        path = ROOT / name
        if not path.exists():
            partial = path.with_name(path.name + '.partial')
            subprocess.run(['curl', '-fsSL', '--retry', '2', '--connect-timeout', '15',
                            '--max-time', '180', '-D', str(path) + '.headers',
                            '-o', str(partial), url], check=True)
            partial.replace(path)
        if name.endswith('.dly'):
            first = path.read_text().splitlines()[0]
            if len(first) != 269 or first[:11] != 'USW00093805':
                raise SystemExit('Unexpected GHCN-Daily format')
        records.append(dict(file=name, url=url, bytes=path.stat().st_size, sha256=sha256(path)))
    manifest.write_text(json.dumps(dict(release='2026-12-15', station='USW00093805',
        retrieval_completed_utc=dt.datetime.now(dt.timezone.utc).isoformat(), files=records,
        storage='Git-ignored local-data; source preserved separately from prior analyses'), indent=2)+'\n')
    print('Saved daily snapshot:', ROOT)


if __name__ == '__main__':
    main()
