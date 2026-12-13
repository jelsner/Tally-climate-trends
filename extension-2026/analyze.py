"""Negative-binomial trend fits and frozen temporal validation.

NB2: variance=mu+mu**2/theta; log(mu)=X beta. Predictions integrate the
joint asymptotic normal sampling approximation for (beta, log(theta)).
This is an approximate predictive mixture, not an exact Bayesian posterior.
"""
from pathlib import Path
import json, os
os.environ.setdefault('MPLCONFIGDIR','/tmp/tlh-matplotlib')
import numpy as np
import pandas as pd
from scipy import optimize, special, stats
from scipy.optimize._numdiff import approx_derivative
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

ROOT=Path(__file__).resolve().parent
OUT=ROOT/'results'
A=pd.read_csv(ROOT/'data/annual_counts.csv')
RNG=np.random.default_rng(20192026)
NDRAW=200000

def design(year,model='trend'):
    x=(np.asarray(year)-2000)/20
    if model=='constant': return np.ones((len(x),1))
    if model=='quadratic': return np.column_stack([np.ones(len(x)),x,x*x])
    return np.column_stack([np.ones(len(x)),x])

def ll_score(par,X,y):
    eta=X@par[:-1]; mu=np.exp(eta); t=np.exp(par[-1])
    ll=special.gammaln(y+t)-special.gammaln(t)-special.gammaln(y+1)+t*(np.log(t)-np.log(t+mu))+y*(eta-np.log(t+mu))
    d_eta=t*(y-mu)/(t+mu)
    d_t=special.digamma(y+t)-special.digamma(t)+np.log(t/(t+mu))+1-(t+y)/(t+mu)
    return ll,np.column_stack([d_eta[:,None]*X,t*d_t])

def fit(year,y,model='trend'):
    X=design(year,model);y=np.asarray(y,float)
    def f(p):
        l,s=ll_score(p,X,y)
        return -l.sum(),-s.sum(axis=0)
    init=np.zeros(X.shape[1]+1);init[0]=np.log(y.mean());init[-1]=0
    opt=optimize.minimize(f,init,jac=True,method='BFGS',options={'gtol':1e-7,'maxiter':1000})
    if np.max(np.abs(f(opt.x)[1]))>1e-4: raise RuntimeError(str(opt))
    H=approx_derivative(lambda p:f(p)[1],opt.x,method='3-point')
    H=(H+H.T)/2
    assert np.linalg.eigvalsh(H).min()>0
    cov=np.linalg.inv(H)
    ll,score=ll_score(opt.x,X,y)
    meat=score.T@score
    for lag in range(1,5):
        c=score[lag:].T@score[:-lag];meat+=(1-lag/5)*(c+c.T)
    hac=cov@meat@cov*len(y)/(len(y)-len(opt.x))
    return dict(par=opt.x,cov=cov,hac=hac,loglik=ll.sum(),aic=-2*ll.sum()+2*len(opt.x),
                grad_max=float(np.max(np.abs(f(opt.x)[1]))),year=np.asarray(year),y=y,model=model)

def coefficient_row(f,endpoint,end,label):
    b=f['par'][1]/20; se=np.sqrt(f['cov'][1,1])/20;hs=np.sqrt(f['hac'][1,1])/20
    mu=np.exp(design([1940,end])@f['par'][:-1])
    return dict(endpoint=endpoint,fit=label,start=int(min(f['year'])),end=end,n=len(f['y']),events=int(sum(f['y'])),
                beta_year=b,se_year=se,trend_pct=100*np.expm1(b),lo95=100*np.expm1(b-1.959964*se),hi95=100*np.expm1(b+1.959964*se),
                hac_lo95=100*np.expm1(b-1.959964*hs),hac_hi95=100*np.expm1(b+1.959964*hs),
                theta=np.exp(f['par'][-1]),expected_1940=mu[0],expected_end=mu[1],aic=f['aic'],loglik=f['loglik'],gradient=f['grad_max'])

def predict(f,years,y):
    p=RNG.multivariate_normal(f['par'],f['cov'],size=NDRAW)
    X=design(years,f['model']);mu=np.exp(p[:,:-1]@X.T);theta=np.exp(p[:,-1])
    sims=RNG.negative_binomial(theta[:,None],theta[:,None]/(theta[:,None]+mu))
    rows=[]
    for j,yr in enumerate(years):
        s=sims[:,j];ordered=np.sort(s);n=len(s)
        # Empirical expectation of pairwise absolute difference (with replacement).
        half_pair=np.sum((2*np.arange(1,n+1)-n-1)*ordered,dtype=float)/n**2
        logscore=-special.logsumexp(stats.nbinom.logpmf(y[j],theta,theta/(theta+mu[:,j])))+np.log(NDRAW)
        lo,med,hi=np.quantile(s,[.025,.5,.975])
        rows.append(dict(year=yr,observed=int(y[j]),mean=float(mu[:,j].mean()),median=med,lo95=lo,hi95=hi,
                         neglogscore=logscore,rps=float(np.mean(np.abs(s-y[j]))-half_pair),
                         squared_error=(mu[:,j].mean()-y[j])**2,inside95=lo<=y[j]<=hi,
                         cdf_below=float(np.mean(s<y[j])),cdf_at=float(np.mean(s<=y[j]))))
    return pd.DataFrame(rows),sims,mu

def paired_ci(delta):
    n=len(delta);idx=RNG.integers(0,n,(50000,n));iid=delta[idx].mean(axis=1)
    starts=RNG.integers(0,n,(50000,(n+1)//2));ix=np.stack([starts,(starts+1)%n],axis=2).reshape(50000,-1)[:,:n]
    block=delta[ix].mean(axis=1)
    return dict(iid_lo=np.quantile(iid,.025),iid_hi=np.quantile(iid,.975),block2_lo=np.quantile(block,.025),block2_hi=np.quantile(block,.975))

trends=[];preds=[];summ=[];cumulative=[];comparisons=[];diagnostics=[];sens=[];stored={};fitarchive={}
for endpoint in ['TMAX_100','TMIN_77']:
    for end,label in [(2018,'original'),(2025,'exclude_2026'),(2026,'updated')]:
        d=A[A.year<=end];f=fit(d.year,d[endpoint]);stored[(endpoint,end)]=f
        trends.append(coefficient_row(f,endpoint,end,label))
        mu=np.exp(design(d.year)@f['par'][:-1]);t=np.exp(f['par'][-1]);res=(d[endpoint].to_numpy()-mu)/np.sqrt(mu+mu*mu/t)
        acf=[float(np.corrcoef(res[l:],res[:-l])[0,1]) for l in range(1,5)]
        diagnostics.append(dict(endpoint=endpoint,end=end,residual_acf_1=acf[0],residual_acf_2=acf[1],residual_acf_3=acf[2],residual_acf_4=acf[3]))
        fitarchive[f'{endpoint}_{end}']=dict(par=f['par'].tolist(),cov=f['cov'].tolist(),hac=f['hac'].tolist())
    target=A[A.year>=2019]
    model_predictions={}
    for model in ['trend','constant','recent20']:
        train=A[A.year<=2018]
        if model=='recent20':train=train[train.year>=1999]
        f=stored[(endpoint,2018)] if model=='trend' else fit(train.year,train[endpoint],'constant')
        pr,sims,mu=predict(f,target.year.to_numpy(),target[endpoint].to_numpy())
        pr['endpoint']=endpoint;pr['model']=model;preds.append(pr);model_predictions[model]=pr
        for end in [2025,2026]:
            use=pr.year<=end;ss=pr[use];n=len(ss);cs=sims[:,:n].sum(axis=1)
            summ.append(dict(endpoint=endpoint,model=model,end=end,n=n,total_observed=int(ss.observed.sum()),total_expected=ss['mean'].sum(),
                             rmse=np.sqrt(ss.squared_error.mean()),neglogscore=ss.neglogscore.mean(),rps=ss.rps.mean(),inside95=int(ss.inside95.sum())))
            cumulative.append(dict(endpoint=endpoint,model=model,end=end,observed=int(ss.observed.sum()),mean=cs.mean(),lo95=np.quantile(cs,.025),hi95=np.quantile(cs,.975),
                                   p_at_least_observed=float(np.mean(cs>=ss.observed.sum()))))
    for model in ['constant','recent20']:
        for end in [2025,2026]:
            for metric in ['neglogscore','rps']:
                base=model_predictions[model].query('year<=@end')[metric].to_numpy()
                tr=model_predictions['trend'].query('year<=@end')[metric].to_numpy()
                delta=base-tr
                comparisons.append(dict(endpoint=endpoint,baseline=model,end=end,metric=metric,gain=delta.mean(),skill_pct=100*delta.mean()/base.mean(),**paired_ci(delta)))
    # Prespecified alternative curvature, assessed using the same frozen extension.
    train=A[A.year<=2018];quad=fit(train.year,train[endpoint],'quadratic')
    qp,_,_=predict(quad,target.year.to_numpy(),target[endpoint].to_numpy())
    sens.append(dict(endpoint=endpoint,check='quadratic_frozen_2019_2026',neglogscore=qp.neglogscore.mean(),rps=qp.rps.mean(),
                     expected_total=qp['mean'].sum(),aic_train=quad['aic']))
    # Exclude metadata-era boundary years as a sensitivity, not a homogenization.
    d=A[A.year>=1997];f=fit(d.year,d[endpoint]);row=coefficient_row(f,endpoint,2026,'1997_forward_sensitivity');trends.append(row)
for endpoint in ['TMAX_99','TMAX_101','TMIN_76','TMIN_78']:
    d=A[A.year<=2025] # User's completion assumption applies only to primary endpoints.
    trends.append(coefficient_row(fit(d.year,d[endpoint]),endpoint,2025,'neighbor_threshold'))

T=pd.DataFrame(trends);P=pd.concat(preds,ignore_index=True)
T.to_csv(OUT/'trend_estimates.csv',index=False);P.to_csv(OUT/'frozen_predictions.csv',index=False)
pd.DataFrame(summ).to_csv(OUT/'validation_scores.csv',index=False)
pd.DataFrame(cumulative).to_csv(OUT/'cumulative_validation.csv',index=False)
pd.DataFrame(comparisons).to_csv(OUT/'paired_skill_intervals.csv',index=False)
pd.DataFrame(diagnostics).to_csv(OUT/'dependence_diagnostics.csv',index=False)
pd.DataFrame(sens).to_csv(OUT/'curvature_sensitivity.csv',index=False)
(OUT/'fit_parameters.json').write_text(json.dumps(fitarchive,indent=2))

plt.rcParams.update({'font.size':11,'axes.spines.top':False,'axes.spines.right':False,'savefig.dpi':180})
fig,axes=plt.subplots(2,2,figsize=(13,8.5),gridspec_kw={'width_ratios':[1.6,1]})
for i,(endpoint,title) in enumerate([('TMAX_100','Hot days (maximum >=100°F)'),('TMIN_77','Hot nights (minimum >=77°F)')]):
    ax=axes[i,0];ax.bar(A.year,A[endpoint],color='#9aa4ad',width=.8,label='Observed count')
    years=np.arange(1940,2027)
    for end,label,col in [(2018,'Original fit through 2018','#b65319'),(2026,'Updated fit through 2026','#176178')]:
        f=stored[(endpoint,end)];X=design(years);eta=X@f['par'][:-1];se=np.sqrt(np.einsum('ij,jk,ik->i',X,f['cov'][:-1,:-1],X))
        ax.plot(years,np.exp(eta),color=col,label=label,lw=2)
        if end==2026:ax.fill_between(years,np.exp(eta-1.96*se),np.exp(eta+1.96*se),color=col,alpha=.13)
    ax.axvline(2018.5,color='#555',ls=':',lw=1);ax.set(title=title,ylabel='Annual count',xlim=(1939,2027))
    if i==0:ax.legend(fontsize=8,loc='upper left')
    ax=axes[i,1];q=P[(P.endpoint==endpoint)&(P.model=='trend')]
    ax.fill_between(q.year,q.lo95,q.hi95,color='#b65319',alpha=.15,label='95% predictive interval')
    ax.plot(q.year,q['mean'],color='#b65319',lw=2,label='Frozen trend prediction')
    ax.plot(q.year,q.observed,'o-',color='#176178',lw=1.5,label='Observed count')
    ax.set(title='Frozen-model test: 2019–2026',ylabel='Annual count',xticks=[2019,2021,2023,2026],ylim=(0,None))
    if i==0:ax.legend(fontsize=8,loc='upper left')
fig.suptitle('Tallahassee extreme heat: extension of Elsner & Elsner (2019)',fontsize=16)
fig.text(.5,.02,'2026 counts observed through October 18; no subsequent primary-threshold events assumed.\nBands at left show mean-trend uncertainty; bands at right include count variability and approximate parameter uncertainty.',ha='center',fontsize=9)
fig.tight_layout(rect=[0,.065,1,.95]);fig.savefig(OUT/'extension_overview.png');plt.close(fig)
print(T.to_string(index=False))
print(pd.DataFrame(summ).to_string(index=False))
print(pd.DataFrame(cumulative).to_string(index=False))
