"""Reconstruct pre-1940 counts using the original logistic prior specification.

Adaptive multivariate-t importance integration replaces brms/Stan; diagnostics
and weighted posterior draws are saved so numerical adequacy can be reviewed.
"""
from pathlib import Path
import json
import numpy as np
import pandas as pd
from scipy import optimize, special, stats
from scipy.optimize._numdiff import approx_derivative

ROOT=Path(__file__).resolve().parent
DATA=ROOT/'data';OUT=ROOT/'results'
RNG=np.random.default_rng(711713)
a=pd.read_csv(DATA/'TLH_SOD1892-original.csv',parse_dates=['DATE'])
d=a[a.STATION.eq('USC00088754')].set_index('DATE')
t=pd.read_csv(DATA/'airport_1940_2018_reproduction.csv',parse_dates=['DATE']).set_index('DATE')
overlap=d[['TMAX','TMIN']].join(t[['TMAX','TMIN']],lsuffix='_downtown',rsuffix='_airport',how='inner')
overlap.to_csv(DATA/'historical_calibration_overlap.csv')
diagnostics=[];all_counts=[];post=[]
for e,th,eligible,earlyfloor in [('TMAX',100,94,92),('TMIN',77,73,72)]:
    o=overlap[overlap[e+'_downtown']>=eligible].dropna(subset=[e+'_airport'])
    x=o[e+'_downtown'].to_numpy();y=(o[e+'_airport'].to_numpy()>=th).astype(int)
    center=x.mean();z=x-center
    # Group identical temperatures for efficient integration.
    xx,inv=np.unique(z,return_inverse=True);nn=np.bincount(inv);yy=np.bincount(inv,weights=y)
    def lp(p):
        p=np.atleast_2d(p);eta=p[:,0,None]+p[:,1,None]*xx
        return ((eta*yy-np.logaddexp(0,eta)*nn).sum(axis=1)
                +stats.t.logpdf(p[:,0]/10,df=3)-np.log(10)+stats.norm.logpdf(p[:,1],0,5))
    opt=optimize.minimize(lambda p:-lp(p)[0],[-5,1],method='BFGS',options={'gtol':1e-7})
    h=approx_derivative(lambda p:approx_derivative(lambda q:-lp(q)[0],p).ravel(),opt.x)
    cov=np.linalg.inv((h+h.T)/2);loc=opt.x.copy();scale=2*cov
    for stage in range(3):
        q=stats.multivariate_t(loc=loc,shape=scale,df=5)
        prop=q.rvs(size=250000,random_state=RNG)
        lw=lp(prop)-q.logpdf(prop);w=np.exp(lw-special.logsumexp(lw))
        ess=1/np.sum(w*w)
        if stage<2:
            loc=np.sum(w[:,None]*prop,axis=0)
            v=prop-loc;scale=(v*w[:,None]).T@v*1.5
    assert ess>10000,ess
    ix=RNG.choice(len(prop),size=20000,p=w)
    pp=prop[ix]
    pd.DataFrame(pp,columns=['centered_intercept','slope_per_F']).assign(element=e,center_F=center).to_csv(OUT/f'historical_posterior_{e}.csv',index=False)
    split=[]
    for sl in [slice(None,len(prop)//2),slice(len(prop)//2,None)]:
        ws=w[sl]/w[sl].sum();split.append(np.sum(ws[:,None]*prop[sl],axis=0).tolist())
    diagnostics.append(dict(element=e,overlap_n=len(o),airport_events=int(y.sum()),center_F=center,importance_ESS=float(ess),
                            max_weight=float(w.max()),weighted_mean=np.sum(w[:,None]*prop,axis=0).tolist(),split_means=split))
    # Match the original eligibility and invalid-value exclusions.
    old=d[(d.index<pd.Timestamp('1940-03-01'))&(d[e]>=earlyfloor)&(d[e]!=2768)].copy()
    old=old[old.index.year<=1939]
    ux,uind=np.unique(old[e],return_inverse=True)
    for rep in range(500):
        b=pp[rep]
        probs=special.expit(b[0]+b[1]*(ux-center))[uind]
        counts=pd.Series(RNG.binomial(1,probs),index=old.index.year).groupby(level=0).sum().reindex(range(1892,1940),fill_value=0)
        for yr,v in counts.items():all_counts.append(dict(element=e,replicate=rep,year=yr,count=int(v)))
    for yr,g in d[d.index.year<=1939].groupby(d[d.index.year<=1939].index.year):
        valid=g[e].notna() & g[e].ne(2768)
        post.append(dict(element=e,year=yr,valid_days=int(valid.sum()),raw_count=int(((g[e]>=th)&valid).sum())))
pd.DataFrame(all_counts).to_csv(DATA/'historical_count_draws.csv',index=False)
pd.DataFrame(post).to_csv(OUT/'downtown_coverage_raw_counts.csv',index=False)
(OUT/'historical_calibration_diagnostics.json').write_text(json.dumps(diagnostics,indent=2))
print(json.dumps(diagnostics,indent=2))
