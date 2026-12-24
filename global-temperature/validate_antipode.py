"""Independently verify all linear correlation maps from scalar sufficient statistics."""
from pathlib import Path
import csv,gzip,json,math
from collections import defaultdict
OUT=Path(__file__).resolve().parent.parent/'local-data/global-temperature/antipode-2026-12-23/analysis-v1'
PERIODS={'Full':(1962,2025),'Early':(1962,1993),'Late':(1994,2025)}
METRICS=dict(zip(['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'],[[i] for i in range(1,13)]))
METRICS.update(YearRound=list(range(1,13)),DJF=[12,1,2],MAM=[3,4,5],JJA=[6,7,8],SON=[9,10,11])

def main():
    local={}
    with (OUT/'local_monthly_temperatures.csv').open() as f:
        for r in csv.DictReader(f):local[(int(r['Year']),int(r['Month']))]=float(r['LocalC'])
    # n, sum(t), sum(x), sum(t^2), sum(x^2), sum(tx)
    moments={}
    for period,(lo,hi) in PERIODS.items():
        for month in range(1,13):
            a=[(y-2000,local[(y,month)]) for y in range(lo,hi+1)]
            moments[(period,month)]=(len(a),sum(t for t,x in a),sum(x for t,x in a),sum(t*t for t,x in a),sum(x*x for t,x in a),sum(t*x for t,x in a))
    sums={}
    with gzip.open(OUT/'gridded_monthly_anomalies_1962_2025.csv.gz','rt') as f:
        reader=csv.reader(f);header=next(reader);cells=[int(s[4:]) for s in header[2:]]
        for p in PERIODS:
            for m in range(1,13):sums[(p,m)]=[[0.,0.,0.,0.] for _ in cells]
        for r in reader:
            year,month=map(int,r[:2]);t=year-2000;x=local[(year,month)]
            for p,(lo,hi) in PERIODS.items():
                if not lo<=year<=hi:continue
                agg=sums[(p,month)]
                for j,s in enumerate(r[2:]):
                    v=float(s);a=agg[j];a[0]+=v;a[1]+=v*v;a[2]+=t*v;a[3]+=x*v
    correlations={}
    for p in PERIODS:
        for m in range(1,13):
            n,st,sx,stt,sxx,stx=moments[(p,m)]
            vt=stt-st*st/n;vx=sxx-sx*sx/n;xt=stx-st*sx/n
            for cell,(sy,syy,sty,sxy) in zip(cells,sums[(p,m)]):
                vy=syy-sy*sy/n;yt=sty-st*sy/n;xy=sxy-sx*sy/n
                correlations[(p,m,cell)]=(xy-xt*yt/vt)/math.sqrt((vx-xt*xt/vt)*(vy-yt*yt/vt))
    errors=[];field={}
    with gzip.open(OUT/'correlation_fields.csv.gz','rt') as f:
        for r in csv.DictReader(f):
            p=r['Period']
            if p not in PERIODS:continue
            cell=int(r['Cell']);metric=r['Metric']
            independent=sum(correlations[(p,m,cell)] for m in METRICS[metric])/len(METRICS[metric])
            errors.append(abs(independent-float(r['R'])));field[(p,metric,cell)]=independent
    assert max(errors)<1e-8
    with (OUT/'eligible_grid_cells.csv').open() as f:grid={int(r['Cell']):r for r in csv.DictReader(f)}
    with (OUT/'split_period_discovery_validation.csv').open() as f:
        splits=list(csv.DictReader(f))
        for r in splits:
            eligible=cells if r['Domain']=='AllSurface' else [c for c in cells if float(grid[c]['LandFraction'])>=.5]
            best=min(eligible,key=lambda c:(field[(r['Discovery'],r['Metric'],c)],c))
            assert best==int(r['Cell'])
            assert abs(field[(r['Validation'],r['Metric'],best)]-float(r['ValidationR']))<1e-8
    result=dict(AllLinearMapValuesVerified=len(errors),MaximumCorrelationDifference=max(errors),
      SplitDiscoveryAndValidationSelectionsVerified=len(splits),MonthlyAndPooledDefinitionsVerified=True,Cells=len(cells))
    (OUT/'independent_verification.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2))

if __name__=='__main__':main()
