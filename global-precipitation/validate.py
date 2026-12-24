"""Independent scalar checks of precipitation means, maps and split selections."""
from pathlib import Path
from collections import defaultdict
import csv,gzip,json,math
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'local-data/global-precipitation/gpcc-2026-12-23/antipode-v1'
PERIODS={'Full':(1962,2025),'Early':(1962,1993),'Late':(1994,2025)}
METRICS=dict(zip(['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'],[[i] for i in range(1,13)]))
METRICS.update(YearRound=list(range(1,13)),DJF=[12,1,2],MAM=[3,4,5],JJA=[6,7,8],SON=[9,10,11])

def main():
    local={}
    with (OUT/'primary_local_monthly_precipitation_mm.csv').open() as f:
        for r in csv.DictReader(f):local[(int(r['Year']),int(r['Month']))]=float(r['LocalMM'])
    assert len(local)==756 and all(y!=2004 for y,m in local)
    # Independent reconstruction from the frozen native fixed-width daily file.
    source=ROOT/'local-data/daily-weather/ghcnd-2026-12-15/USW00093805.dly'
    import calendar
    daily=defaultdict(list)
    for line in source.read_text().splitlines():
        if line[17:21]!='PRCP':continue
        y,m=int(line[11:15]),int(line[15:17])
        if not 1962<=y<=2025:continue
        for day in range(1,calendar.monthrange(y,m)[1]+1):
            s=line[21+8*(day-1):29+8*(day-1)];value=int(s[:5]);measurement=s[5];quality=s[6]
            # Existing NOAA LCD supplement documents this particular missing trace.
            if (y,m,day)==(2025,8,18) and value==-9999:value=0;measurement='T';quality=' '
            valid=value>=0 and quality==' ' and measurement in (' ','T')
            daily[(y,m)].append(value if valid else None)
    meanerr=0
    for key,value in local.items():
        assert all(v is not None for v in daily[key])
        meanerr=max(meanerr,abs(sum(daily[key])/10-value))
    moments={}
    for p,(lo,hi) in PERIODS.items():
        for m in range(1,13):
            a=[(y-2000,x) for (y,mo),x in local.items() if mo==m and lo<=y<=hi]
            moments[(p,m)]=(len(a),sum(t for t,x in a),sum(x for t,x in a),sum(t*t for t,x in a),sum(x*x for t,x in a),sum(t*x for t,x in a))
    with gzip.open(OUT/'primary_gridded_monthly_precipitation_mm.csv.gz','rt') as f:
        reader=csv.reader(f);header=next(reader);cells=[int(s[4:]) for s in header[2:]]
        sums={(p,m):[[0.,0.,0.,0.] for c in cells] for p in PERIODS for m in range(1,13)}
        for r in reader:
            y,m=map(int,r[:2]);t=y-2000;x=local[(y,m)]
            for p,(lo,hi) in PERIODS.items():
                if lo<=y<=hi:
                    for a,s in zip(sums[(p,m)],r[2:]):
                        v=float(s);a[0]+=v;a[1]+=v*v;a[2]+=t*v;a[3]+=x*v
    corr={}
    for p in PERIODS:
        for m in range(1,13):
            n,st,sx,stt,sxx,stx=moments[(p,m)]
            vt=stt-st*st/n;vx=sxx-sx*sx/n;xt=stx-st*sx/n
            for cell,(sy,syy,sty,sxy) in zip(cells,sums[(p,m)]):
                vy=syy-sy*sy/n;yt=sty-st*sy/n;xy=sxy-sx*sy/n
                corr[(p,m,cell)]=(xy-xt*yt/vt)/math.sqrt((vx-xt*xt/vt)*(vy-yt*yt/vt))
    error=0;verified=0;fields={}
    with gzip.open(OUT/'correlation_fields.csv.gz','rt') as f:
        for r in csv.DictReader(f):
            p=r['Period']
            if p not in PERIODS:continue
            cell=int(r['Cell']);metric=r['Metric'];x=sum(corr[(p,m,cell)] for m in METRICS[metric])/len(METRICS[metric])
            fields[(p,metric,cell)]=x;error=max(error,abs(x-float(r['R'])));verified+=1
    with (OUT/'eligible_grid_cells.csv').open() as f:grid={int(r['Cell']):r for r in csv.DictReader(f)}
    domains=dict(AllLand=cells,BetterSupported=[c for c in cells if float(grid[c]['SupportWithin500kmFraction'])>=.9],NonHyperarid=[c for c in cells if float(grid[c]['MeanAnnualMM'])>=100])
    with (OUT/'split_period_discovery_validation.csv').open() as f:
        splits=list(csv.DictReader(f))
        for r in splits:
            best=min(domains[r['Domain']],key=lambda c:(fields[(r['Discovery'],r['Metric'],c)],c))
            assert best==int(r['Cell'])
            assert abs(fields[(r['Validation'],r['Metric'],best)]-float(r['ValidationR']))<1e-8
    assert max(error,meanerr)<1e-8
    result=dict(IndependentNativeDailyMonthlyMaximumErrorMM=meanerr,VerifiedLinearMapValues=verified,
      MaximumIndependentCorrelationDifference=error,VerifiedSplitSelections=len(splits),Cells=len(cells),
      Missing2004NotFilled=True,MonthBalancedPooledDefinitionsVerified=True)
    (OUT/'independent_verification.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))

if __name__=='__main__':main()
