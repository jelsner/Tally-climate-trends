"""Freeze GPCC Monthly V2025 2.5-degree land precipitation, 1961–2025.
Uses GPCC's compressed-file MD5 checksums and local SHA256 provenance.
All downloaded and unpacked bytes stay under Git-ignored local-data/.
"""
from pathlib import Path
from html.parser import HTMLParser
from concurrent.futures import ThreadPoolExecutor
import datetime as dt,gzip,hashlib,json,re,shutil,subprocess
REPO=Path(__file__).resolve().parent.parent
ROOT=REPO/'local-data/global-precipitation/gpcc-2026-12-23/source'
BASE='https://opendata.dwd.de/climate_environment/GPCC/GPCC_Precipitation_Analysis_Monthly/Version_2025/250_degree/'
DOC='https://opendata.dwd.de/climate_environment/GPCC/html/gpcc_precipitation_analysis_monthly_v2025_doi_download.html'

def digest(p,algorithm='sha256'):
    h=hashlib.new(algorithm)
    with p.open('rb') as f:
        for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
    return h.hexdigest()

def fetch(url,p):
    if p.exists():return
    q=p.with_name(p.name+'.partial')
    subprocess.run(['curl','-fsSL','--retry','2','--connect-timeout','15','--max-time','180','-D',str(p)+'.headers','-o',str(q),url],check=True)
    q.replace(p)

class Links(HTMLParser):
    def __init__(self):super().__init__();self.links=[]
    def handle_starttag(self,tag,attrs):
        if tag=='a':self.links.extend(v for k,v in attrs if k=='href')

def main():
    ROOT.mkdir(parents=True,exist_ok=True)
    subprocess.run(['git','check-ignore','-q',str(ROOT)],cwd=REPO,check=True)
    assert not subprocess.check_output(['git','ls-files','--','local-data'],cwd=REPO,text=True).strip()
    mf=ROOT/'download_manifest.json'
    if mf.exists():
        for r in json.loads(mf.read_text())['files']:
            p=ROOT/r['file'];assert p.exists() and digest(p)==r['sha256'], 'Frozen GPCC source hash mismatch: '+str(p)
        print('Verified frozen GPCC archive, checksums and unpacked fields.')
        return
    fetch(BASE,ROOT/'directory.html');fetch(DOC,ROOT/'product_description.html')
    parser=Links();parser.feed((ROOT/'directory.html').read_text())
    names=[]
    for name in parser.links:
        match=re.fullmatch(r'gpcc_precipitation_analysis_monthly_(\d{4})_(\d{2,4})_v2025_250.nc.gz',name)
        if match and 1961<=int(match[1])<=2025:names.append(name)
    names=sorted(names);assert len(names)==25 and '2025_12' in names[-1]
    def acquire(name):
        stem=name.removeprefix('gpcc_precipitation_analysis_monthly_').removesuffix('.nc.gz')
        checksum='readme_md5_'+stem+'.txt'
        fetch(BASE+checksum,ROOT/checksum);md5,listed=(ROOT/checksum).read_text().split()
        assert listed==name
        fetch(BASE+name,ROOT/name);assert digest(ROOT/name,'md5')==md5, 'Publisher MD5 mismatch: '+name
        unpacked=ROOT/name.removesuffix('.gz')
        if not unpacked.exists():
            partial=unpacked.with_name(unpacked.name+'.partial')
            with gzip.open(ROOT/name,'rb') as src,partial.open('wb') as dst:shutil.copyfileobj(src,dst)
            partial.replace(unpacked)
        result=[]
        for file,url in [(checksum,BASE+checksum),(name,BASE+name),(unpacked.name,BASE+name)]:
            p=ROOT/file;result.append(dict(file=file,url=url,bytes=p.stat().st_size,sha256=digest(p)))
        return result
    records=[]
    with ThreadPoolExecutor(max_workers=4) as pool:
        for result in pool.map(acquire,names):records.extend(result)
    for file,url in [('directory.html',BASE),('product_description.html',DOC)]:
        p=ROOT/file;records.append(dict(file=file,url=url,bytes=p.stat().st_size,sha256=digest(p)))
    mf.write_text(json.dumps(dict(retrieved_utc=dt.datetime.now(dt.timezone.utc).isoformat(),product='GPCC Precipitation Analysis Monthly Version 2025, 2.5 degrees',
      doi='10.5676/DWD_GPCC/MONTHLY_V2025_250',publisher_checksums='All 25 compressed archives matched their published MD5 files',
      variable='precip; climatological precip_infill is not used',files=records),indent=2)+'\n')
    print('Cached 25 MD5-verified GPCC archives and their unpacked NetCDF files.')

if __name__=='__main__':main()
