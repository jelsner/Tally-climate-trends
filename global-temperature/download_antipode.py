"""Cache/verify the Berkeley Earth 5-degree field for the antipode exploration."""
from pathlib import Path
import datetime as dt
import hashlib,json,subprocess
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'local-data/global-temperature/antipode-2026-12-23/source'
BASE='https://storage.googleapis.com/berkeley-earth-temperature-hr/global/gridded/'
FILES=['Global_TAVG_Gridded_5deg.nc','High-Res_Gridded_README.txt']

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    subprocess.run(['git','check-ignore','-q',str(OUT)],cwd=ROOT,check=True)
    assert not subprocess.check_output(['git','ls-files','--','local-data'],cwd=ROOT,text=True).strip()
    manifest=OUT/'download_manifest.json'
    if manifest.exists():
        for item in json.loads(manifest.read_text())['files']:
            p=OUT/item['file']
            assert hashlib.sha256(p.read_bytes()).hexdigest()==item['sha256'], 'Frozen field source hash mismatch'
        print('Verified frozen gridded source.')
        return
    records=[]
    for name in FILES:
        p=OUT/name
        if not p.exists():
            part=p.with_suffix(p.suffix+'.partial')
            subprocess.run(['curl','-fsSL','--retry','2','--connect-timeout','15','--max-time','120',
              '-D',str(p)+'.headers','-o',str(part),BASE+name],check=True)
            part.replace(p)
        if name.endswith('.nc'):
            assert p.read_bytes()[:8]==b'\x89HDF\r\n\x1a\n'
        else:assert 'Berkeley Earth' in p.read_text()
        records.append(dict(file=name,url=BASE+name,sha256=hashlib.sha256(p.read_bytes()).hexdigest(),bytes=p.stat().st_size))
    manifest.write_text(json.dumps(dict(retrieved_utc=dt.datetime.now(dt.timezone.utc).isoformat(),
      access_page='https://berkeleyearth.org/data/',status='BEST-HR beta, 5-degree grid',files=records),indent=2)+'\n')
    print('Saved gridded source manifest.')

if __name__=='__main__':main()
