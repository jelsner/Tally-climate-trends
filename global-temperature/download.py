"""Cache and verify public Berkeley Earth monthly summaries in Git-ignored storage.
Run from the repository: python3 global-temperature/download.py
Existing snapshots are verified, never silently refreshed.
"""
from pathlib import Path
import datetime as dt
import hashlib
import json
import subprocess

REPO=Path(__file__).resolve().parent.parent
ROOT=REPO/'local-data/global-temperature/berkeley-2026-12-23/source'
SOURCES={
 'Global_TAVG_monthly.txt':'https://storage.googleapis.com/berkeley-earth-temperature-hr/global/Global_TAVG_monthly.txt',
 'Land_and_Ocean_complete.txt':'https://storage.googleapis.com/berkeley-earth-temperature/Global/Land_and_Ocean_complete.txt',
}

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    ROOT.mkdir(parents=True,exist_ok=True)
    assert not subprocess.check_output(['git','ls-files','--','local-data'],cwd=REPO,text=True).strip()
    subprocess.run(['git','check-ignore','-q',str(ROOT)],cwd=REPO,check=True)
    manifest=ROOT/'download_manifest.json'
    if manifest.exists():
        saved=json.loads(manifest.read_text())
        for r in saved['files']:
            p=ROOT/r['file']
            assert p.exists() and digest(p)==r['sha256'], 'Frozen Berkeley source hash mismatch: '+str(p)
        print('Verified frozen Berkeley Earth sources.')
        return
    records=[]
    for name,url in SOURCES.items():
        path=ROOT/name
        if not path.exists():
            partial=path.with_suffix(path.suffix+'.partial')
            subprocess.run(['curl','-fsSL','--retry','2','--connect-timeout','15','--max-time','90','-D',str(path)+'.headers','-o',str(partial),url],check=True)
            partial.replace(path)
        text=path.read_text()
        assert text.startswith('%') and 'Berkeley' in text
        rows=[s.split() for s in text.splitlines() if s.strip() and not s.startswith('%')]
        assert len(rows)>1500 and all(len(r)==12 for r in rows)
        keys=[(r[0],r[1]) for r in rows]
        if name=='Land_and_Ocean_complete.txt':
            # Two explicitly documented sections: air above sea ice, then water.
            half=len(rows)//2
            assert len(rows)%2==0 and keys[:half]==keys[half:]
            assert len(set(keys[:half]))==half
            assert text.index('Inferred from Air Temperatures') < text.index('Inferred from Water Temperatures')
        else:
            assert len(set(keys))==len(rows)
        records.append(dict(file=name,url=url,bytes=path.stat().st_size,sha256=digest(path),last_month='-'.join(rows[-1][:2])))
    manifest.write_text(json.dumps(dict(retrieval_completed_utc=dt.datetime.now(dt.timezone.utc).isoformat(),
      access_page='https://berkeleyearth.org/data/',high_resolution_status='Beta release, methodology under review; see source header',
      files=records),indent=2)+'\n')
    print('Saved Berkeley Earth source hashes.')

if __name__=='__main__':main()
