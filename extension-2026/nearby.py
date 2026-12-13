"""Screen nearby stations without imputing unobserved days."""
from pathlib import Path
import calendar,json,hashlib
import numpy as np
import pandas as pd
ROOT=Path(__file__).resolve().parent
rows=[]
for station,name in [('USC00087429','Quincy 3 SSW'),('USC00085880','Monticello 10 SW'),
                     ('USC00081502','Chattahoochee 1 W'),('USC00085879','Monticello 5 SE')]:
    records=[]
    for s in (ROOT/'data'/f'{station}.dly').read_text().splitlines():
        y,m,e=int(s[11:15]),int(s[15:17]),s[17:21]
        if e not in ['TMAX','TMIN'] or y>2025:continue
        for j in range(calendar.monthrange(y,m)[1]):
            z=s[21+8*j:29+8*j];v=int(z[:5])
            if v!=-9999 and z[6]==' ':
                records.append(dict(year=y,element=e,value=np.floor((v/10*1.8+32)+.5)))
    a=pd.DataFrame(records,columns=['year','element','value'])
    for (y,e),g in a.groupby(['year','element']):
        expected=366 if calendar.isleap(y) else 365
        rows.append(dict(station=station,name=name,year=y,element=e,valid_days=len(g),expected_days=expected,
                         complete=len(g)==expected,count_observed=int((g.value>=(100 if e=='TMAX' else 77)).sum())))
pd.DataFrame(rows).to_csv(ROOT/'data/nearby_annual_counts.csv',index=False)
p=ROOT/'data/source_manifest.json';manifest=json.loads(p.read_text())
for fn in ['USC00087429.dly','USC00085880.dly','USC00081502.dly','USC00085879.dly','ghcnd-stations.txt']:
    base='all/' if fn.endswith('.dly') else ''
    manifest[fn]=dict(url='https://www.ncei.noaa.gov/pub/data/ghcn/daily/'+base+fn,
                      sha256=hashlib.sha256((ROOT/'data'/fn).read_bytes()).hexdigest(),retrieved='2026-10-22')
p.write_text(json.dumps(manifest,indent=2))
print(pd.DataFrame(rows).query('complete').groupby(['name','element']).agg(n=('year','size'),start=('year','min'),end=('year','max')).to_string())
