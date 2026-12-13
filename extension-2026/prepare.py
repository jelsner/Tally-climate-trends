"""Prepare versioned source data without modifying source snapshots."""
from pathlib import Path
import calendar, hashlib, json
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent
DATA = ROOT / 'data'
OUT = ROOT / 'results'
OUT.mkdir(exist_ok=True)
CUTOFF = pd.Timestamp('2026-10-18')
archive = pd.read_csv(DATA / 'TLH_SOD1892-original.csv', parse_dates=['DATE'])
assert not archive.duplicated(['STATION', 'DATE']).any()
airport = archive.loc[archive.STATION.eq('USW00093805'), ['DATE', 'TMAX', 'TMIN']].set_index('DATE').copy()
repairs = [('2005-07-08', 'TMAX', 96.), ('2005-07-08', 'TMIN', 71.),
           ('2002-10-08', 'TMIN', float(airport.loc['2002-10-07', 'TMIN']))]
for dt, e, v in repairs:
    assert pd.isna(airport.loc[dt, e])
    airport.loc[dt, e] = v
assert not airport.isna().any().any()
airport.to_csv(DATA / 'airport_1940_2018_reproduction.csv')
archive.loc[archive.STATION.eq('USC00088754')].to_csv(DATA / 'downtown_original.csv', index=False)

records = []
for line in (DATA / 'USW00093805.dly').read_text().splitlines():
    y, m, e = int(line[11:15]), int(line[15:17]), line[17:21]
    if e not in ['TMAX', 'TMIN']:
        continue
    for j in range(calendar.monthrange(y, m)[1]):
        dt = pd.Timestamp(y, m, j+1)
        if dt < pd.Timestamp('1940-03-01') or dt > CUTOFF:
            continue
        z = line[21+8*j:29+8*j]
        raw = int(z[:5])
        valid = raw != -9999 and z[6] == ' '
        f = raw / 10 * 1.8 + 32 if valid else np.nan
        records.append(dict(DATE=dt, element=e, raw_tenths_C=raw, measurement_flag=z[5].strip(),
                            quality_flag=z[6].strip(), source_flag=z[7].strip(), valid=valid,
                            fahrenheit=f, fahrenheit_integer=np.floor(f+.5) if valid else np.nan))
long = pd.DataFrame(records)
assert not long.duplicated(['DATE','element']).any()
long.to_csv(DATA / 'ghcn_daily_audit.csv', index=False)
modern = long.pivot(index='DATE', columns='element', values='fahrenheit_integer')
modern.columns.name = None
modern = modern.reindex(pd.date_range('1940-03-01', CUTOFF, name='DATE'))
fix2025 = [('2025-08-18','TMAX',94),('2025-08-18','TMIN',75),('2025-08-28','TMIN',66)]
for dt,e,v in fix2025:
    assert pd.isna(modern.loc[dt,e])
    modern.loc[dt,e] = v
# Primary series preserves the original observations through publication, then extends.
daily = pd.concat([airport, modern.loc['2019-01-01':]])
assert not daily.isna().any().any()
daily['source'] = np.where(daily.index.year <= 2018, 'archived_original_with_documented_repairs', 'GHCN_QC_pass_round_to_integer_F')
for dt,e,v in fix2025:
    daily.loc[dt,'source'] = 'GHCN_with_NOAA_LCD_2025_08_repair'
daily.to_csv(DATA / 'airport_daily_analysis.csv')

diff = []
for e,threshold in [('TMAX',100),('TMIN',77)]:
    joined = airport[[e]].join(modern[[e]], lsuffix='_original', rsuffix='_modern').dropna()
    changed = joined[e+'_original'] != joined[e+'_modern']
    for dt,r in joined.loc[changed].iterrows():
        diff.append(dict(DATE=dt,element=e,original_F=r.iloc[0],modern_F=r.iloc[1],
                         endpoint_changed=bool((r.iloc[0]>=threshold)!=(r.iloc[1]>=threshold))))
pd.DataFrame(diff,columns=['DATE','element','original_F','modern_F','endpoint_changed']).to_csv(OUT/'archive_revisions.csv',index=False)

annual=[]
for y,g in daily.groupby(daily.index.year):
    r = dict(year=y,observed_days=len(g),assumed_no_events_after_cutoff=y==2026)
    for e,thresholds in [('TMAX',[99,100,101]),('TMIN',[76,77,78])]:
        for th in thresholds:
            r[f'{e}_{th}'] = int((g[e]>=th).sum())
    annual.append(r)
pd.DataFrame(annual).to_csv(DATA/'annual_counts.csv',index=False)
# No unobserved daily temperature rows are created for the rest of 2026.
invalid = long.loc[~long.valid].copy()
invalid['archived_F'] = [airport.loc[dt,e] if dt in airport.index else np.nan for dt,e in zip(invalid.DATE,invalid.element)]
invalid.to_csv(OUT/'missing_flagged_observations.csv',index=False)
source_urls = {
 'hot-days-original.Rmd':'https://raw.githubusercontent.com/jelsner/hot-days/master/hot-days.Rmd',
 'TLH_SOD1892-original.csv':'https://raw.githubusercontent.com/jelsner/hot-days/master/TLH_SOD1892.csv',
 'USW00093805.dly':'https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly',
 'NOAA_LCD_2025_08.pdf':'https://climatecenter.fsu.edu/images/fcc/data/lcdtables/2025_TLH%2008.pdf',
 'HOMR_USW00093805.json':'https://www.ncei.noaa.gov/access/homr/services/station/search?qid=GHCND:USW00093805&date=all&phrData=false'}
manifest = {name:dict(url=url,sha256=hashlib.sha256((DATA/name).read_bytes()).hexdigest(),retrieved='2026-10-22') for name,url in source_urls.items()}
(DATA/'source_manifest.json').write_text(json.dumps(manifest,indent=2))
audit = dict(cutoff=str(CUTOFF.date()),original_repairs=repairs,lcd_2025_repairs=fix2025,
             archived_numeric_revisions=len(diff),archived_endpoint_revisions=sum(r['endpoint_changed'] for r in diff),
             modern_flagged_or_missing=len(invalid),primary_missing=int(daily[['TMAX','TMIN']].isna().sum().sum()),
             original_hot_day_total=int((airport.TMAX>=100).sum()),original_hot_night_total=int((airport.TMIN>=77).sum()))
(OUT/'coverage_audit.json').write_text(json.dumps(audit,indent=2))
print(json.dumps(audit,indent=2))
print(pd.DataFrame(annual).tail(8).to_string(index=False))
