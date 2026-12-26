"""Collect saved project evidence for the December 26, 2026 synthesis.
No original analysis is rerun and no source observations are refreshed.
"""
from pathlib import Path
import csv,hashlib,json
REPO=Path(__file__).resolve().parent.parent
OUT=REPO/'local-data/climate-summary/2026-12-26'
HOURLY='local-data/hourly-weather/ghcnh-2026-12-15/'
RAIN='local-data/daily-weather/ghcnd-2026-12-15/'
SUMMER='local-data/summer-temperature/summer-1962-2026-high-quantiles-v1/'
SOURCES=[
 ('1','Extreme heat and historical extension','extension-2026/REPORT.md','extension-2026/run_analysis.py'),
 ('2','Annual cold extremes','cold-extremes/results/REPORT.md','cold-extremes/run_analysis.R'),
 ('3','Daily winter warming','winter-warming/results/REPORT.md','winter-warming/run_analysis.R'),
 ('4','Hourly winter means',HOURLY+'winter-means-v1/REPORT.md','hourly-coverage/winter_means.R'),
 ('5','Winter warming by clock hour',HOURLY+'winter-hour-trends-v1/REPORT.md','hourly-coverage/winter_hour_trends.R'),
 ('6','Summer warming and high-temperature quantiles',SUMMER+'REPORT.md','summer-temperature/run_analysis.R'),
 ('7','Coldest calendar dates','local-data/temperature-calendar-minima/winter-periods-v1/REPORT.md','winter-warming/calendar_minima.R'),
 ('8','Spring and fall calendar curves','local-data/temperature-calendar-seasons/spring-fall-epochs-v1/REPORT.md','seasonal-calendar/plot_spring_fall.R'),
 ('9','Annual precipitation',RAIN+'annual-rainfall-v1/REPORT.md','annual-rainfall/run_analysis.R'),
 ('10','Annual precipitation quantiles',RAIN+'annual-quantiles-v1/REPORT.md','annual-rainfall/run_quantile_analysis.R'),
 ('11','Climate indicators per degree of global warming','warming-normalization/results/REPORT.md','warming-normalization/run_analysis.R'),
 ('12','Soil-moisture memory','soil-moisture-memory/results/REPORT.md','soil-moisture-memory/run_analysis.R'),
 ('13','Dew point climatology',HOURLY+'dewpoint-climatology-v1/REPORT.md','hourly-coverage/dewpoint_climatology.R'),
 ('14','Thunder calendar climatology',HOURLY+'calendar-thunder-v1/REPORT.md','hourly-coverage/calendar_thunder.R'),
 ('15','Snow-coded reports',HOURLY+'snow-reports-v1/REPORT.md','hourly-coverage/snow_reports.R'),
 ('16','Calendar wind and gust summaries',HOURLY+'wind-calendar-v1/REPORT.md','hourly-coverage/wind_calendar.R'),
 ('17','Wind epochs and sampling sensitivity',HOURLY+'wind-calendar-epochs-v1/REPORT.md','hourly-coverage/wind_calendar_epochs.R'),
 ('18','Corrected seasonal wind roses',HOURLY+'wind-roses-v1/applequist-proportionate-full-record-v1/REPORT.md','hourly-coverage/wind_rose_correction.R'),
 ('19','Wind-direction rounding audit',HOURLY+'wind-roses-v1/direction-resolution-v1/REPORT.md','hourly-coverage/wind_direction_resolution.R'),
 ('20','Hourly summer and winter rankings',HOURLY+'season-rankings-v1/REPORT.md','hourly-coverage/seasonal_temperature_rankings.R'),
 ('21','Driest and wettest year rankings',RAIN+'annual-rankings-v1/REPORT.md','annual-rainfall/rank_years.R'),
 ('22','Airport/global monthly correlations','local-data/global-temperature/berkeley-2026-12-23/monthly-correlation-v1/REPORT.md','global-temperature/run_analysis.R'),
 ('23','Temperature anomaly counterparts','local-data/global-temperature/antipode-2026-12-23/analysis-v1/REPORT.md','global-temperature/temperature_antipode.R'),
 ('24','Precipitation anomaly counterparts','local-data/global-precipitation/gpcc-2026-12-23/antipode-v1/REPORT.md','global-precipitation/run_analysis.R'),
 ('25','Hourly coverage audit',HOURLY+'audit/REPORT.md','hourly-coverage/run_audit.R'),
 ('26','Fixed-hour selection',HOURLY+'selection-v1/REPORT.md','hourly-coverage/select_hourly.R')]

def load(path):
 with (REPO/path).open() as f:return list(csv.DictReader(f))

def save(name,rows):
 rows=list(rows)
 with (OUT/name).open('w',newline='') as f:
  w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)

def main():
 OUT.mkdir(parents=True,exist_ok=True)
 catalog=[]
 for id,title,report,script in SOURCES:
  assert (REPO/report).is_file() and (REPO/script).is_file()
  catalog.append(dict(ID=id,Title=title,Report=report,Runner=script,ReportSHA256=hashlib.sha256((REPO/report).read_bytes()).hexdigest(),RunnerSHA256=hashlib.sha256((REPO/script).read_bytes()).hexdigest()))
 save('source_catalog.csv',catalog)
 facts=[]
 def fact(label,path,where,value='Estimate',lower='Lower',upper='Upper',unit='',period='',ref=''):
  selected=[r for r in load(path) if all(r.get(k)==str(v) for k,v in where.items())]
  assert len(selected)==1,(label,len(selected))
  r=selected[0]
  facts.append(dict(Finding=label,Estimate=float(r[value]),Lower=float(r[lower]) if lower else '',Upper=float(r[upper]) if upper else '',Unit=unit,Period=period,SourceID=ref,Table=path,Selection=json.dumps(where,sort_keys=True),N=r.get('N',r.get('n',''))))
 for measure,label in [('MeanTemp','Winter mean'),('MeanTMIN','Winter mean daily minimum'),('MeanTMAX','Winter mean daily maximum'),('FreezingDays','Winter freezing-day frequency'),('ColdHighs','Winter cold-high frequency')]:
  fact(label,'winter-warming/results/trend_estimates.csv',dict(Season='DJF',Source='Primary',Period='PostMove',Measure=measure,Lag=4),unit='F/decade' if measure.startswith('Mean') else '%/decade',period='winters ending 1962-2026',ref='3')
 fact('Hourly winter mean',HOURLY+'winter-means-v1/trend_estimates.csv',dict(Variant='primary',Rule='primary99',Season='DJF',Measure='MeanHourlyF',Comparison='OwnEligible',Lag=4),unit='F/decade',period='eligible winters ending 1962-2025',ref='4')
 for measure,label in [('MeanLowF','Summer mean daily minimum'),('MeanHighF','Summer mean daily maximum'),('LowMinusHighF','Summer minimum-minus-maximum slope difference')]:
  fact(label,SUMMER+'summer_mean_trends.csv',dict(Variant='Primary',Period='PostMove1962',Measure=measure,Lag=4),unit='F/decade',period='summers 1962-2026',ref='6')
 for endpoint,label in [('TMAX_100','Hot-day expected count'),('TMIN_77','Hot-night expected count')]:
  fact(label,'extension-2026/results/trend_estimates.csv',dict(endpoint=endpoint,fit='updated'),value='trend_pct',lower='hac_lo95',upper='hac_hi95',unit='%/year',period='1940-2026; 2026 completion assumption',ref='1')
 for endpoint,label in [('FreezingLows','Annual freezing-low frequency'),('CoolHighs','Annual cold-high frequency')]:
  fact(label,'cold-extremes/results/trend_estimates.csv',dict(Endpoint=endpoint,Start=1962),value='ChangePctPerDecade',lower='HACLowerPct',upper='HACUpperPct',unit='%/decade',period='1962-2025',ref='2')
 for period,label in [('Post1961Move','Annual precipitation'),('FullStation','Long-record annual precipitation'),('Recent1997','Recent annual precipitation')]:
  fact(label,RAIN+'annual-rainfall-v1/annual_rainfall_trends.csv',dict(Variant='Primary',Period=period,Comparison='OwnEligible',Lag=4),unit='inches/decade',period=period,ref='9')
 for percentile in [50,75,90,95]:
  fact('Annual rainfall percentile '+str(percentile),RAIN+'annual-quantiles-v1/quantile_trend_estimates.csv',dict(Percentile=percentile),unit='inches/decade',period='1962-2025, 63 complete years',ref='10')
 fact('Annual mean modeled deficit','warming-normalization/results/annual_per_degree.csv',dict(Indicator='Annual mean KBDI-equivalent moisture deficit'),value='LocalSlopePerDecade',lower='LocalLower95PerDecade',upper='LocalUpper95PerDecade',unit='mm/decade',period='1945-2024, 69 eligible years',ref='11')
 fact('Shallow soil-moisture averaging gain','soil-moisture-memory/results/bootstrap_intervals.csv',dict(Period='Full',Adjustment='MonthAnomaly',BlockYears=1,WindowDays=28,DepthInches=2),value='Gain',lower='GainLower',upper='GainUpper',unit='correlation gain toward negative',period='3978 matched dates, 1997-2024',ref='12')
 gp='local-data/global-temperature/berkeley-2026-12-23/monthly-correlation-v1/monthly_correlations_and_probabilities.csv'
 for m,label in [(7,'July airport/global correlation'),(8,'August airport/global correlation')]:
  fact(label,gp,dict(Month=m),value='R',lower='RLower',upper='RUpper',unit='correlation',period='1962-2025',ref='22')
 for p,domain,ref,label in [('local-data/global-temperature/antipode-2026-12-23/analysis-v1/strongest_negative_candidates.csv','AllSurface','23','Temperature pooled spatial minimum'),('local-data/global-precipitation/gpcc-2026-12-23/antipode-v1/strongest_negative_candidates.csv','AllLand','24','Precipitation pooled land minimum')]:
  fact(label,p,dict(Metric='YearRound',Domain=domain),value='R',lower=None,upper=None,unit='selected correlation; descriptive',period='1962-2025',ref=ref)
 save('key_findings.csv',facts)
 # Exact rounded statements used in the synthesis must agree with the saved tables.
 expected={'Winter mean':.67,'Hourly winter mean':.66,'Summer mean daily minimum':.59,'Summer mean daily maximum':.37,'Annual precipitation':-2.68,'Annual mean modeled deficit':2.63,'Hot-day expected count':1.97,'Hot-night expected count':4.63,'Annual freezing-low frequency':-10.36,'Annual cold-high frequency':-12.54,'July airport/global correlation':.40,'August airport/global correlation':.33}
 for label,rounded in expected.items():assert round(next(r['Estimate'] for r in facts if r['Finding']==label),2)==rounded,label
 # Inventory all module reports and scripts, retaining supporting pipeline reports.
 inventory=[]
 modules=['extension-2026','warming-normalization','soil-moisture-memory','cold-extremes','winter-warming','summer-temperature','seasonal-calendar','hourly-coverage','annual-rainfall','global-temperature','global-precipitation']
 reports=[p for m in modules for p in (REPO/m).rglob('REPORT.md')]
 reports+=list((REPO/'local-data').rglob('REPORT.md'))
 scripts=[p for m in modules for p in (REPO/m).rglob('*') if p.suffix in ('.R','.py')]
 tables={REPO/r['Table'] for r in facts}
 # Retain hashes for the additional saved tables behind synthesis figures.
 tables.update(REPO/(HOURLY+p) for p in ['dewpoint-climatology-v1/monthly_dewpoint_summary.csv',
  'calendar-thunder-v1/monthly_thunder_frequencies.csv','wind-calendar-epochs-v1/seasonal_descriptive_differences.csv'])
 for p in sorted(set(reports+scripts+list(tables))):
  inventory.append(dict(Kind='report' if p.name=='REPORT.md' else 'table' if p.suffix=='.csv' else 'script',Path=str(p.relative_to(REPO)),SHA256=hashlib.sha256(p.read_bytes()).hexdigest()))
 save('reviewed_project_inventory.csv',inventory)
 (OUT/'evidence_checks.json').write_text(json.dumps(dict(SourceReportsInCatalog=len(catalog),SavedNumericFindings=len(facts),
   ReportAndRunnerFilesPresent=True,HeadlineValuesMatchSourceTables=True,ModelsNotRefit=True,NewObservationsNotDownloaded=True,
   ReportsInventoried=sum(r['Kind']=='report' for r in inventory),ScriptsInventoried=sum(r['Kind']=='script' for r in inventory)),indent=2)+'\n')
 print('Prepared',len(facts),'saved findings from',len(catalog),'source groups.')

if __name__=='__main__':main()
