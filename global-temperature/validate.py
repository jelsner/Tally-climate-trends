"""Independent standard-library checks of monthly means and partial correlations."""
from pathlib import Path
from collections import defaultdict
from statistics import mean
import csv,json,math,gzip
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'local-data/global-temperature/berkeley-2026-12-23/monthly-correlation-v1'

def corr(x,y):
    a=mean(x);b=mean(y)
    return sum((u-a)*(v-b) for u,v in zip(x,y))/math.sqrt(sum((u-a)**2 for u in x)*sum((v-b)**2 for v in y))

def residual(t,x):
    a=mean(t);b=mean(x);slope=sum((u-a)*(v-b) for u,v in zip(t,x))/sum((u-a)**2 for u in t)
    return [v-b-slope*(u-a) for u,v in zip(t,x)]

def qtype7(x,p):
    v=sorted(x);pos=(len(v)-1)*p;lo=math.floor(pos);hi=math.ceil(pos)
    return v[lo]+(pos-lo)*(v[hi]-v[lo])

def main():
    daily=defaultdict(list)
    with (ROOT/'extension-2026/data/airport_daily_analysis.csv').open() as f:
        for r in csv.DictReader(f):
            yr,mo=map(int,r['DATE'].split('-')[:2])
            if 1962<=yr<=2025:daily[(yr,mo)].append(((float(r['TMIN'])+float(r['TMAX']))/2-32)/1.8)
    with (OUT/'primary_monthly_pairs.csv').open() as f:pairs=list(csv.DictReader(f))
    assert len(pairs)==768
    monthlyerr=max(abs(float(r['LocalC'])-mean(daily[(int(r['Year']),int(r['Month']))])) for r in pairs)
    with (OUT/'monthly_correlations_and_probabilities.csv').open() as f:results=list(csv.DictReader(f))
    errors=[];partialerrs=[]
    for out in results:
        mo=int(out['Month']);a=sorted((r for r in pairs if int(r['Month'])==mo),key=lambda r:int(r['Year']))
        t=[int(r['Year']) for r in a];l=[float(r['LocalC']) for r in a];g=[float(r['GlobalC']) for r in a]
        lr=residual(t,l);gr=residual(t,g)
        r=corr(lr,gr);errors.append(abs(r-float(out['R'])))
        # Algebraic partial correlation identity, distinct from residual fitting.
        rlg=corr(l,g);rlt=corr(l,t);rgt=corr(g,t)
        partial=(rlg-rlt*rgt)/math.sqrt((1-rlt*rlt)*(1-rgt*rgt))
        partialerrs.append(abs(r-partial))
        n=sum(v>0 for v in gr);both=sum(u>0 and v>0 for u,v in zip(lr,gr))
        assert n==int(out['GlobalAboveN']) and both==int(out['BothAboveN'])
        assert abs(both/n-float(out['PAboveGivenGlobalAbove']))<1e-12
    with gzip.open(OUT/'paired_year_block_bootstrap_draws.csv.gz','rt') as f:
        draws=defaultdict(list)
        for r in csv.DictReader(f):
            for metric in ('R','PAboveGivenGlobalAbove','BaselineAbove','ProbabilityDifference'):
                draws[(int(r['Month']),int(r['BlockYears']),metric)].append(float(r[metric]))
    cie=0
    with (OUT/'bootstrap_intervals.csv').open() as f:
        for r in csv.DictReader(f):
            x=draws[(int(r['Month']),int(r['BlockYears']),r['Metric'])]
            assert len(x)==int(r['Replicates'])
            cie=max(cie,abs(qtype7(x,.025)-float(r['Lower'])),abs(qtype7(x,.975)-float(r['Upper'])))
    assert max(monthlyerr,max(errors),max(partialerrs),cie)<1e-9
    result=dict(IndependentDailyToMonthlyMaxErrorC=monthlyerr,IndependentDetrendedCorrelationMaxError=max(errors),
      PartialCorrelationFormulaMaxError=max(partialerrs),ConditionalEventCountsMatch=True,
      IndependentBootstrapQuantileMaxError=cie,VerifiedMonthlyPairs=len(pairs))
    (OUT/'independent_verification.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2))

if __name__=='__main__':main()
