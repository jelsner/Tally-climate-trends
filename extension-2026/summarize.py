"""Produce research report, historical figure, event audit and verification."""
from pathlib import Path
import hashlib,json,os,platform
os.environ.setdefault('MPLCONFIGDIR','/tmp/tlh-matplotlib')
import numpy as np
import pandas as pd
import scipy
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
ROOT=Path(__file__).resolve().parent;OUT=ROOT/'results';DATA=ROOT/'data'
rng=np.random.default_rng(20261022)
T=pd.read_csv(OUT/'trend_estimates.csv');A=pd.read_csv(DATA/'annual_counts.csv')
S=pd.read_csv(OUT/'validation_scores.csv');C=pd.read_csv(OUT/'cumulative_validation.csv')
H=pd.read_csv(OUT/'historical_trend_draws.csv');HC=pd.read_csv(DATA/'historical_count_draws.csv')
V=pd.read_csv(OUT/'independent_MASS_verification.csv')
P=pd.read_csv(OUT/'frozen_predictions.csv')
D=pd.read_csv(DATA/'airport_daily_analysis.csv',parse_dates=['DATE'])
B=pd.read_csv(OUT/'paired_block4_trend_bootstrap.csv')
audit=json.loads((OUT/'coverage_audit.json').read_text())

# Independent likelihood, trend, and count checks, plus a closed-form RPS control.
checks={}
for _,r in V.iterrows():
 q=T[(T.endpoint==r.endpoint)&(T.end==r.end)&T.fit.isin(['original','exclude_2026','updated'])].iloc[0]
 checks[f'{r.endpoint}_{r.end}_MASS_beta_difference']=float(abs(q.beta_year-r.beta))
 checks[f'{r.endpoint}_{r.end}_MASS_loglik_difference']=float(abs(q.loglik-r.loglik))
assert max(v for k,v in checks.items() if 'beta_difference' in k)<1e-7
assert max(v for k,v in checks.items() if 'loglik_difference' in k)<1e-6
for e,th in [('TMAX',100),('TMIN',77)]:
 assert int((D[e]>=th).sum())==int(A[f'{e}_{th}'].sum())
 assert A[A.year>=2019][f'{e}_{th}'].sum()==(21 if e=='TMAX' else 74)
assert audit['archived_endpoint_revisions']==0 and audit['primary_missing']==0
assert len(A)==87 and len(A[A.year>=2019])==8
assert (P.lo95<=P.hi95).all() and np.isfinite(P.select_dtypes('number')).all().all()
# Check RPS energy identity against direct CDF summation for known finite PMF.
v=np.array([0,0,1,2,3]);y=2;n=len(v)
energy=np.mean(abs(v-y))-np.sum((2*np.arange(1,n+1)-n-1)*np.sort(v))/n**2
ks=np.arange(4);cdf=(v[:,None]<=ks).mean(axis=0)
direct=np.sum((cdf-(ks>=y))**2)
assert abs(energy-direct)<1e-12
checks.update(annual_daily_count_agreement=True,original_128_hot_days_162_hot_nights=audit['original_hot_day_total']==128 and audit['original_hot_night_total']==162,
              frozen_test_years=8,primary_daily_missing=0,RPS_identity_error=float(abs(energy-direct)))
(OUT/'verification.json').write_text(json.dumps(checks,indent=2))

hs=[]
for (e,en),g in H.groupby(['element','end']):
 mixed=100*np.expm1(rng.normal(g.beta.to_numpy()[:,None],g.se.to_numpy()[:,None],size=(len(g),500))).ravel()
 hs.append(dict(element=e,end=en,median_calibration_trend=g.trend_pct.median(),calibration_q25=g.trend_pct.quantile(.25),calibration_q75=g.trend_pct.quantile(.75),
                pooled_lo95=np.quantile(mixed,.025),pooled_hi95=np.quantile(mixed,.975)))
HS=pd.DataFrame(hs);HS.to_csv(OUT/'historical_summary.csv',index=False)
BS=B.groupby('end').night_minus_day.quantile([.025,.5,.975]).unstack()
BS.columns=['lo95','median','hi95'];BS.to_csv(OUT/'night_day_trend_contrast.csv')

plt.rcParams.update({'font.size':11,'axes.spines.top':False,'axes.spines.right':False,'savefig.dpi':180})
fig,axs=plt.subplots(2,1,figsize=(12,7.5),sharex=True)
for ax,(e,ep,title) in zip(axs,[('TMAX','TMAX_100','Hot days (maximum >=100°F)'),('TMIN','TMIN_77','Hot nights (minimum >=77°F)')]):
 old=HC[HC.element==e].groupby('year')['count'].quantile([.025,.5,.975]).unstack()
 ax.fill_between(old.index,old[.025],old[.975],color='#9a772d',alpha=.25,label='Historical reconstruction: 95% range')
 ax.plot(old.index,old[.5],color='#9a772d',lw=1,label='Historical median count')
 ax.bar(A.year,A[ep],color='#91a6ae',width=.8,label='Airport count')
 # Historical trend envelopes include calibration and conditional slope uncertainty.
 g=H[(H.element==e)&(H.end==2026)]
 # Annual count reconstruction is shown directly; avoid implying an exact pooled intercept fit.
 ax.axvline(1939.5,color='#666',ls=':');ax.axvline(2018.5,color='#666',ls=':')
 ax.set(title=title,ylabel='Annual count',xlim=(1891,2027),ylim=(0,None))
 if e=='TMAX':ax.legend(loc='upper left',fontsize=8)
fig.suptitle('Tallahassee extreme counts, 1892–2026',fontsize=16)
fig.text(.5,.025,'Pre-1940 counts are airport-equivalent reconstructions from downtown observations.\n2026: observed through October 18; no subsequent primary-threshold events assumed.',ha='center',fontsize=9)
fig.tight_layout(rect=[0,.075,1,.95]);fig.savefig(OUT/'historical_counts.png');plt.close(fig)

events=[]
for e,th in [('TMAX',100),('TMIN',77)]:
 hot=D[e]>=th
 breaks=(hot.ne(hot.shift())|D.DATE.diff().dt.days.ne(1)).cumsum()
 for _,g in D[hot].groupby(breaks[hot]):
  events.append(dict(element=e,start=g.DATE.min().date(),end=g.DATE.max().date(),length=len(g),start_year=int(g.DATE.min().year)))
pd.DataFrame(events).to_csv(OUT/'extreme_heat_events.csv',index=False)

rows=[]
for endpoint in ['TMAX_100','TMIN_77']:
 for en in [2018,2026]:
  q=T[(T.endpoint==endpoint)&(T.end==en)&T.fit.isin(['original','updated'])].iloc[0]
  rows.append(f"| {'Hot days' if endpoint=='TMAX_100' else 'Hot nights'} | 1940–{en} | {q.trend_pct:.2f}% | {q.lo95:.2f}% to {q.hi95:.2f}% | {q.hac_lo95:.2f}% to {q.hac_hi95:.2f}% |")
score_rows=[]
for _,q in S[S.end==2026].iterrows():
 score_rows.append(f"| {'Hot days' if q.endpoint=='TMAX_100' else 'Hot nights'} | {q.model} | {q.total_expected:.1f} | {q.neglogscore:.3f} | {q.rps:.3f} | {q.rmse:.3f} |")
annual_rows=[f'| {int(r.year)} | {int(r.TMAX_100)} | {int(r.TMIN_77)} |' for _,r in A[A.year>=2019].iterrows()]
hist_rows=[]
for _,q in HS.iterrows():
 hist_rows.append(f"| {'Hot days' if q.element=='TMAX' else 'Hot nights'} | 1892–{int(q.end)} | {q.median_calibration_trend:.2f}% | {q.calibration_q25:.2f}%–{q.calibration_q75:.2f}% | {q.pooled_lo95:.2f}%–{q.pooled_hi95:.2f}% |")
report=f'''# Elsner & Elsner (2019): update through 2026

Analysis completed October 22, 2026. The primary 2026 counts use observations through October 18 and the user's assumption of no subsequent days reaching 100°F or daily minima reaching 77°F. No missing future daily temperatures were created.

## Main findings

The long-term airport trends remain positive and close to the original estimates. Hot-day frequency increases by approximately 1.97% per year, versus 2.12% through 2018. Hot-night frequency increases by approximately 4.63% per year, versus 4.49% originally. These are multiplicative changes in expected annual counts, not increases in temperature and not percentage-point increases in daily probability.

During 2019–2026 there were 21 hot days and 74 hot nights. The frozen original trend model's uncertainty-adjusted expected totals are approximately 31 and 69. Both totals fall inside broad approximate 95% predictive ranges: 3–99 for hot days and 23–144 for hot nights. Their breadth limits the evidential value of simple interval coverage.

The nighttime trend gives a substantial predictive improvement over a constant 1940–2018 rate. Against a constant 1999–2018 rate, the nighttime improvement is smaller and uncertain. The daytime trend does not improve on that recent-climate benchmark. Thus the extension supports persistence of the long-term nighttime signal more strongly than a claim of generally superior forecasting or acceleration.

## Observations and reproduction

| Year | Hot days ≥100°F | Hot nights ≥77°F |
|---|---:|---:|
{chr(10).join(annual_rows)}

The archived source contains 128 hot days and 162 hot nights during 1940–2018. The original slope, expected-count and dispersion estimates reproduce, and independent R/MASS fits agree with the Python maximum-likelihood estimates. On every shared date with quality-passing modern observations, rounding NOAA temperatures back to integer Fahrenheit gives exactly the archived values, with zero changes in threshold classification.

The primary series preserves the archived daily observations through 2018 and appends NOAA's USW00093805 series from 2019. Original repairs are retained explicitly: July 8, 2005, maximum 96°F and minimum 71°F; October 8, 2002, minimum 69°F from the previous day. Current GHCN contains additional old quality flags; their excluded historical values are recorded in the audit rather than silently recoded as zero events. They do not alter the verified overlap endpoint agreement where current observations pass quality checks.

NOAA's August 2025 LCD report supplies the extension's three missing measurements: August 18 maximum 94°F/minimum 75°F and August 28 minimum 66°F. The latter is starred in the published LCD and is retained as a documented supplemental value, not represented as a GHCN quality-passing measurement. All three are below the primary thresholds. There are no unresolved missing values in the observed primary analysis period.

The archive represents temperature in integer tenths Celsius. The conversion rule is Fahrenheit = Celsius × 1.8 + 32, rounded to the nearest integer Fahrenheit before comparison with the original thresholds. This matches the original observation precision and was verified against the archived record. Daily minimum ≥77°F is the paper's nighttime endpoint; it is not a separately measured sunset-to-sunrise minimum.

## Airport trend estimates

Model: negative-binomial NB2 annual counts, log mean = intercept + year effect, variance = mean + mean²/theta. Years with zero events remain in the analysis. Year is centered at 2000 and divided by 20 for numerical stability; slopes are reported per year.

| Endpoint | Period | Annual increase | Model-based 95% interval | Dependence-robust 95% interval |
|---|---|---:|---:|---:|
{chr(10).join(rows)}

Model-based intervals use the inverse observed joint information for regression coefficients and log dispersion. Dependence-robust intervals use a Newey–West score sandwich with four lags, Bartlett weights and a finite-sample correction. MASS's default coefficient covariance uses Fisher information and gives slightly different intervals; both sets are preserved. These are approximate confidence intervals, not posterior credible intervals.

Excluding 2026 gives 1.98% per year for hot days and 4.64% for hot nights, so the endpoint-completion assumption has little influence on the overall trend conclusion. Expected counts under the updated fitted model in 2026 are 3.50 hot days and 10.17 hot nights; these fitted mean estimates differ from the frozen-model, uncertainty-integrated predictions used for validation.

The night slope is larger in point estimate. A paired four-year circular block bootstrap (2,000 resamples, keeping daytime and nighttime counts paired) gives a 95% interval for the difference in log slopes of {BS.loc[2026,'lo95']:.5f} to {BS.loc[2026,'hi95']:.5f} per year, which includes zero. This prevents a strong significance claim about the difference between the two trends under that dependence sensitivity.

## Frozen temporal validation

Training ends in 2018 for every comparison. `trend` is the original log-linear negative-binomial model; `constant` is an intercept-only negative-binomial model fitted on 1940–2018; `recent20` is an intercept-only model fitted on 1999–2018. None is refitted using the test years.

| Endpoint | Model | Expected 2019–2026 total | Mean negative log score | Mean ranked probability score | RMSE |
|---|---|---:|---:|---:|---:|
{chr(10).join(score_rows)}

Smaller scores and RMSE are better. Predictive distributions average over 200,000 draws from the fitted joint asymptotic normal approximation to (regression coefficients, log theta), then include negative-binomial count variability. They are approximate predictive mixtures, not exact Bayesian posterior predictions. The same parameter draw is used across years when constructing cumulative predictions. The integrated mean can exceed the plug-in fitted mean because exponentiation is nonlinear. RPS uses the count-distribution energy identity; log scores average the conditional probability of the observed count. No Gaussian approximation is made to the count outcome.

For nights, the trend reduces RPS by 43.1% versus the full-history constant rate and by 12.4% versus the recent-climate rate. Paired year and two-year circular-block bootstrap intervals exclude zero for improvement over the full-history constant, but include zero versus recent climate. For days, RPS improves 7.7% over full-history constant and worsens 5.0% versus recent climate; intervals include zero. One two-year-block log-score interval slightly favors recent climate over the daytime trend; the iid interval includes zero. With eight test years and approximate predictions, this marginal result should not be presented as a definitive ranking.

All eight observed annual counts fall within the frozen trend model's 95% predictive intervals for both endpoints. This alone is weak validation because the daytime intervals are particularly broad. The seven-year test excluding 2026 has the same substantive benchmark conclusions. Full paired score intervals and year-by-year predictions are supplied in the results files.

## Corrected historical context

The 1892–1939 downtown record is converted to airport-equivalent counts using the original logistic-model eligibility rules and priors: slopes normal(0,5) per °F; centered intercept Student-t(3,0,10). The calibration includes 88 eligible high-temperature observations with only one airport hot-day event, and 128 eligible low-temperature observations with only two airport hot-night events. The overlap remains March 1940–July 1942; later airport data do not enlarge it.

Adaptive multivariate-t importance integration replaces the original brms/Stan computation. Effective sample sizes exceed 150,000 for both models. Weighted posterior draws drive 500 historical count reconstructions, using the original warm-day eligibility cutoffs and exclusion of the invalid downtown maximum of 2768°F. This independently reproduces the published historical trend medians and interquartile ranges closely, without claiming identical original MCMC draws.

| Endpoint | Period | Median annual trend | Calibration/reconstruction IQR | Pooled approximate 95% interval |
|---|---|---:|---:|---:|
{chr(10).join(hist_rows)}

The IQR summarizes variation among fitted slopes across reconstructed histories, matching the type of uncertainty summarized in the original paper. The pooled interval also includes conditional regression uncertainty by mixing normal slope approximations across reconstructions. It is conditional on the calibration model and its assumption that the short overlap relation transfers back in time. Missing historical observations are not filled; some early years have as few as 269 valid daily observations. These inherited gaps and the limited calibration warrant keeping the 1940-forward analysis primary.

## Sensitivity and station history

- Neighboring thresholds (99/101°F maxima and 76/78°F minima) all retain positive long-term trends through 2025 with model-based 95% intervals above zero. These use 2025 as the endpoint because the user's 2026 completion assumption was made only for 100°F and 77°F.
- A quadratic time effect fitted through 2018 produces worse later-period log scores and RPS for both endpoints. Its extrapolated means are unstable. This check does not support adding curvature to the original forecast model or claiming acceleration.
- Restricting the record to 1997–2026 gives an uncertain daytime trend (−2.41%/year; 95% interval −7.91% to 3.42%) and a positive nighttime trend (4.52%; 0.88% to 8.30%). This is a descriptive start-date sensitivity, not evidence of an established daytime reversal or a formally selected breakpoint.
- Residual lag-one correlations are approximately 0.15 for each updated model. Dependence-robust slope intervals and paired block-bootstrap comparisons are reported above; an independent-year predictive model is still an approximation.
- NOAA HOMR retains the known historical relocations (1940, 1946 and 1961). A November 2021 coordinate change is described explicitly as a bulk update to the documented ASOS sensor location, so it must not be interpreted automatically as a physical relocation. Element history lists daily temperature reporting at 2400 under the current record and contains no newly dated temperature-equipment change after 2018 in the returned metadata. This does not prove perfect homogeneity.
- Four nearby stations were screened using a minimum of 30 fully observed calendar years, matched to airport years and restricted to 1940–2025. Only Monticello 5 SE qualifies for maxima, with 31 complete years during 1946–2014. Its trend is −1.73%/year (95% −6.66% to 3.46%), versus +3.41% (−0.09% to 7.03%) at the airport in those same years. Neither interval excludes zero, and this check supplies no strong regional corroboration. No screened neighbor meets the nighttime criterion. The nearby-station exercise is limited by coverage and does not validate regional trends or exclude site effects.

## Original-code corrections to retain in an update

The original code reports 100 × (exp(SE_beta)−1) as a margin of error. This is a transformed standard error rather than a 95% confidence margin; the update instead transforms both endpoints of a coefficient-scale confidence interval.

Some original exceedance-probability examples hard-code negative-binomial size=1. The reproduced hot-day model has theta≈0.341: its fitted 2018 chance of at least one hot day is 55.1%, whereas size=1 yields 76.4%, the published value. For nights, fitted theta≈1.180 gives 89.5%, versus 87.1% at size=1. These affect reported occurrence probabilities, not the reproduced mean-count trend estimates. The updated fitted-theta probabilities for 2026 are 58.5% and 95.0%; these plug-in probabilities do not include parameter uncertainty.

## Interpretation

A defensible update concludes that the upward long-term hot-day and hot-night count trends persist through 2026 under the specified completion assumption. Later observations particularly support including a nighttime trend rather than reverting to the full-period historical rate. The short extension does not establish acceleration, precise annual forecasting skill, a statistically decisive night-versus-day slope difference under every uncertainty treatment, or regional/causal attribution.

## Sources and reproducibility

- [Original paper](https://doi.org/10.1002/joc.6308) and [original repository](https://github.com/jelsner/hot-days).
- [NOAA GHCN-Daily station file](https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly) and [format/quality documentation](https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt).
- [NOAA August 2025 LCD, hosted by Florida Climate Center](https://climatecenter.fsu.edu/images/fcc/data/lcdtables/2025_TLH%2008.pdf).
- [NOAA HOMR](https://www.ncei.noaa.gov/access/homr/).

Raw snapshots are preserved with SHA-256 hashes and source URLs in `data/source_manifest.json`. Scripts and fixed seeds reproduce the prepared tables, fits, validation, reconstruction and figures from those snapshots. See README.md for execution order. The numerical verification checks original count totals, independent MASS likelihood/coefficient agreement, annual aggregation, finite ordered predictive intervals, and the RPS identity. No repository was published or changed remotely.
'''
(ROOT/'REPORT.md').write_text(report)
manifest=json.loads((DATA/'source_manifest.json').read_text())
fn='HOMR_USW00093805_elements.json'
manifest[fn]=dict(url='https://www.ncei.noaa.gov/access/homr/services/station/10002302?date=all&definitions=false',sha256=hashlib.sha256((DATA/fn).read_bytes()).hexdigest(),retrieved='2026-10-22')
(DATA/'source_manifest.json').write_text(json.dumps(manifest,indent=2))
(OUT/'environment.json').write_text(json.dumps(dict(python=platform.python_version(),numpy=np.__version__,pandas=pd.__version__,scipy=scipy.__version__,matplotlib=matplotlib.__version__),indent=2))
print(HS.to_string(index=False));print('Verification passed; REPORT.md and historical_counts.png written.')
