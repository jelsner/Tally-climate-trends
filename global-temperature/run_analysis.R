#!/usr/bin/env Rscript
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/global-temperature/berkeley-2026-12-23')
out <- file.path(root,'monthly-correlation-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
verified <- system2('python3',shQuote(file.path(code,'download.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verified,'status')))stop(paste(verified,collapse='\n'))
inputs <- c(berkeley=file.path(root,'source/Global_TAVG_monthly.txt'),legacy_berkeley=file.path(root,'source/Land_and_Ocean_complete.txt'),
  global_source_manifest=file.path(root,'source/download_manifest.json'),
  daily=file.path(repo,'extension-2026/data/airport_daily_analysis.csv'),
  frozen_daily_manifest=file.path(repo,'winter-warming/data/source_manifest.csv'),
  native_daily=file.path(repo,'local-data/temperature-calendar-seasons/spring-fall-epochs-v1/source/USW00093805.dly'),
  native_manifest=file.path(repo,'local-data/temperature-calendar-seasons/spring-fall-epochs-v1/source/download_manifest.json'),
  hourly=file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15/selection-v1/hourly_temperature_primary.csv.gz'),
  selection_manifest=file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15/selection-v1/selection_manifest.json'),
  hourly_previous_inputs=file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15/winter-means-v1/input_manifest.csv'),
  nasa=file.path(repo,'warming-normalization/data/gistemp_global_snapshot.csv'),
  nasa_manifest=file.path(repo,'warming-normalization/data/source_manifest.csv'),
  hac_methods=file.path(repo,'winter-warming/statistics.R'),
  methods=file.path(code,'methods.R'))
stopifnot(all(file.exists(inputs)))
prior <- fread(inputs[['frozen_daily_manifest']]);stopifnot(all(unname(tools::md5sum(file.path(repo,prior$Path)))==prior$MD5))
hp <- fread(inputs[['hourly_previous_inputs']]);stopifnot(all(unname(tools::md5sum(hp$Path))==hp$MD5))
sm <- jsonlite::fromJSON(inputs[['selection_manifest']]);sh <- unlist(sm$code_md5)
stopifnot(all(unname(tools::md5sum(names(sh)))==unname(sh)))
nasa_hash <- fread(inputs[['nasa_manifest']])[Key=='global',MD5];stopifnot(unname(tools::md5sum(inputs[['nasa']]))==nasa_hash)
py <- paste('import pathlib,hashlib,json,sys;',
  'p=pathlib.Path(sys.argv[1]);m=json.loads(p.read_text());',
  'assert hashlib.sha256((p.parent/m["file"]).read_bytes()).hexdigest()==m["sha256"]')
v <- system2('python3',c('-c',shQuote(py),shQuote(inputs[['native_manifest']])),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(v,'status')))stop(paste(v,collapse='\n'))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)){old <- fread(mf);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))}else fwrite(hashes,mf)
source(inputs[['hac_methods']]);source(inputs[['methods']])
read_global <- function(path,legacy=FALSE){
  txt <- readLines(path,warn=FALSE)
  if(legacy){cut <- grep('Inferred from Water Temperatures',txt,fixed=TRUE);stopifnot(length(cut)==1L);txt <- txt[seq_len(cut-1L)]}
  z <- fread(text=paste(txt[nzchar(trimws(txt))&!startsWith(txt,'%')],collapse='\n'),header=FALSE)
  stopifnot(ncol(z)==12L)
  z <- z[,.(Year=as.integer(V1),Month=as.integer(V2),GlobalC=V3,GlobalUncertainty95C=V4)]
  stopifnot(!anyDuplicated(z[,.(Year,Month)]),all(z$Month %in% 1:12))
  z
}
global <- read_global(inputs[['berkeley']]);legacy <- read_global(inputs[['legacy_berkeley']],TRUE)
fwrite(global,file.path(out,'berkeley_monthly_anomalies.csv'))
# Keep the preserved continuity series and its previously documented repairs.
d <- fread(inputs[['daily']]);d[,Date:=as.Date(DATE)]
d[,`:=`(Year=as.integer(format(Date,'%Y')),Month=as.integer(format(Date,'%m')),LocalC=((TMIN+TMAX)/2-32)/1.8)]
stopifnot(!anyDuplicated(d$Date))
# Native-QC-only sensitivity and late-2026 extension; no new repairs or fills.
txt <- readLines(inputs[['native_daily']]);txt <- txt[substr(txt,18,21) %in% c('TMIN','TMAX')&as.integer(substr(txt,12,15))>=1962L]
raw <- rbindlist(lapply(txt,function(s){
  first <- as.Date(paste0(substr(s,12,15),'-',substr(s,16,17),'-01'))
  days <- as.integer(seq(first,length.out=2,by='month')[2]-first);pos <- 22L+8L*(seq_len(days)-1L)
  data.table(Date=first+seq_len(days)-1L,Element=substr(s,18,21),TenthsC=as.integer(substring(s,pos,pos+4L)),
    QFlag=substring(s,pos+6L,pos+6L),MFlag=substring(s,pos+5L,pos+5L),SFlag=substring(s,pos+7L,pos+7L))
}))
stopifnot(!anyDuplicated(raw[,.(Date,Element)]));raw[,ValueC:=fifelse(TenthsC!=-9999L&QFlag==' ',TenthsC/10,NA_real_)]
fwrite(raw,file.path(out,'native_temperature_flags.csv.gz'))
nd <- dcast(raw,Date~Element,value.var='ValueC');nd[,LocalC:=(TMIN+TMAX)/2]
nd[,`:=`(Year=as.integer(format(Date,'%Y')),Month=as.integer(format(Date,'%m')))]
daily_audit <- merge(d[Year>=1962,.(Date,Year,Month,TMIN,TMAX,LocalC,source)],nd[,.(Date,ProviderTMINC=TMIN,ProviderTMAXC=TMAX,ProviderC=LocalC)],by='Date',all=TRUE)
daily_audit[,`:=`(Year=as.integer(format(Date,'%Y')),Month=as.integer(format(Date,'%m')))]
fwrite(daily_audit,file.path(out,'daily_temperature_source_audit.csv.gz'))
extend <- nd[Date>max(d$Date),.(Date,Year,Month,LocalC,source='Native QC-passing late-2026 extension')]
daily <- rbindlist(list(d[Year>=1962,.(Date,Year,Month,LocalC,source)],extend),use.names=TRUE)
expected_days <- function(year,month){f <- as.Date(sprintf('%04d-%02d-01',year,month));as.integer(seq(f,length.out=2,by='month')[2]-f)}
monthly_daily <- function(a,label){
  z <- a[,.(CalendarRows=.N,ValidDays=sum(is.finite(LocalC)),LocalC=mean(LocalC,na.rm=TRUE)),by=.(Year,Month)]
  z[,ExpectedDays:=expected_days(Year[1],Month[1]),by=.(Year,Month)]
  z[,`:=`(Eligible=CalendarRows==ExpectedDays&ValidDays==ExpectedDays,Source=label)]
  z
}
local <- monthly_daily(daily,'DailyContinuity');provider <- monthly_daily(nd,'DailyProviderQC')
h <- fread(inputs[['hourly']],select=c('TargetEpoch','Year','Month','Hour','Selected','TemperatureC'))
stopifnot(!anyDuplicated(h$TargetEpoch),all(diff(h$TargetEpoch)==3600),identical(h$Selected,is.finite(h$TemperatureC)))
hc <- h[,.(Expected=.N,Available=sum(Selected),MeanC=mean(TemperatureC[Selected])),by=.(Year,Month,Hour)]
hm <- hc[,.(GridHours=sum(Expected),Available=sum(Available),MinHourCoverage=min(Available/Expected),LocalC=mean(MeanC)),by=.(Year,Month)]
hm[,ExpectedDays:=expected_days(Year[1],Month[1]),by=.(Year,Month)]
hm[,`:=`(Eligible=GridHours==24L*ExpectedDays&Available/GridHours>=.98&MinHourCoverage>=.90,
  RelaxedEligible=GridHours==24L*ExpectedDays&Available/GridHours>=.90&MinHourCoverage>=.80,Source='HourlyClockBalanced')]
fwrite(hm,file.path(out,'hourly_monthly_means_coverage.csv'));fwrite(hc,file.path(out,'hourly_month_hour_coverage.csv'))
fwrite(rbindlist(list(local,provider)),file.path(out,'daily_monthly_means_coverage.csv'))
paired <- merge(local,global,by=c('Year','Month'))
main <- paired[Year>=1962&Year<=2025&Eligible==TRUE][order(Month,Year)]
stopifnot(nrow(main)==64L*12L,all(main[, .N,by=Month]$N==64L),all(main$ValidDays==main$ExpectedDays))
fwrite(main,file.path(out,'primary_monthly_pairs.csv'))
residuals <- main[,{
  f <- residual_pair(Year,LocalC,GlobalC)
  .(Year=Year,LocalC=LocalC,GlobalC=GlobalC,LocalResidualC=f$local,GlobalResidualC=f$global,
    LocalFittedC=LocalC-f$local,GlobalFittedC=GlobalC-f$global)
},by=Month]
fwrite(residuals,file.path(out,'primary_monthly_detrended_pairs.csv'))
# Fits are separate for every calendar month; no seasonal-cycle correlation.
primary <- main[,as.list(association(Year,LocalC,GlobalC)),by=Month]
primary[,PHolm:=p.adjust(PHAC,method='holm')]
main_annual <- main[,.(LocalC=weighted.mean(LocalC,ExpectedDays),GlobalC=weighted.mean(GlobalC,ExpectedDays),Months=.N),by=Year]
stopifnot(all(main_annual$Months==12L));fwrite(main_annual,file.path(out,'primary_annual_pairs.csv'))
annual <- as.data.table(as.list(association(main_annual$Year,main_annual$LocalC,main_annual$GlobalC)))
annual[,Month:=0L]
# Dependence-aware uncertainty: paired circular blocks of entire years, same
# sampled years in every month; refit both trends in every bootstrap replicate.
spec <- data.table(BlockYears=c(4L,1L,8L),Replicates=c(4999L,1999L,1999L),Seed=19622025L+c(4L,1L,8L))
years <- 1962:2025
Lmat <- dcast(main,Year~Month,value.var='LocalC')[,-1] |> as.matrix()
Gmat <- dcast(main,Year~Month,value.var='GlobalC')[,-1] |> as.matrix()
Lmat <- cbind(main_annual$LocalC,Lmat);Gmat <- cbind(main_annual$GlobalC,Gmat)
metrics <- c('R','PAboveGivenGlobalAbove','BaselineAbove','ProbabilityDifference')
all_draws <- list();boot_summary <- list()
for(s in seq_len(nrow(spec))){
  len <- spec$BlockYears[s];B <- spec$Replicates[s];set.seed(spec$Seed[s])
  cat('Paired year-block bootstrap:',len,'years;',B,'replicates\n');flush.console()
  draws <- array(NA_real_,c(B,13L,length(metrics)))
  for(b in seq_len(B)){
    ids <- block_indices(64L,len,sample.int(64L,ceiling(64L/len),replace=TRUE))
    for(j in 1:13)draws[b,j,] <- association(years[ids],Lmat[ids,j],Gmat[ids,j],hac=FALSE)[metrics]
  }
  stopifnot(all(is.finite(draws)))
  for(j in 1:13)for(k in seq_along(metrics)){
    q <- quantile(draws[,j,k],c(.025,.975),names=FALSE)
    boot_summary[[length(boot_summary)+1L]] <- data.table(Month=j-1L,BlockYears=len,Metric=metrics[k],Lower=q[1],Upper=q[2],Replicates=B)
  }
  all_draws[[s]] <- rbindlist(lapply(1:13,function(j)data.table(Month=j-1L,BlockYears=len,Replicate=seq_len(B),
    R=draws[,j,1],PAboveGivenGlobalAbove=draws[,j,2],BaselineAbove=draws[,j,3],ProbabilityDifference=draws[,j,4])))
}
intervals <- rbindlist(boot_summary);fwrite(intervals,file.path(out,'bootstrap_intervals.csv'))
fwrite(rbindlist(all_draws),file.path(out,'paired_year_block_bootstrap_draws.csv.gz'))
allpoint <- rbindlist(list(annual,primary),fill=TRUE)
for(metric in metrics){
  ci <- intervals[BlockYears==4&Metric==metric];i <- match(allpoint$Month,ci$Month)
  allpoint[,(paste0(metric,'Lower')):=ci$Lower[i]];allpoint[,(paste0(metric,'Upper')):=ci$Upper[i]]
}
fwrite(allpoint[Month!=0],file.path(out,'monthly_correlations_and_probabilities.csv'))
fwrite(allpoint[Month==0],file.path(out,'annual_correlation_and_probability.csv'))
# Matched-sample source and trend-control sensitivities.
sensitivity <- list()
fit_variant <- function(a,label,mode='linear'){
  a <- a[is.finite(LocalC)&is.finite(GlobalC)][order(Month,Year)]
  res <- a[,as.list(association(Year,LocalC,GlobalC,mode)),by=Month]
  res[,`:=`(Variant=label,Control=mode)];sensitivity[[length(sensitivity)+1L]] <<- res
}
fit_variant(main,'Primary')
for(mode in c('quadratic','spline4','linear_asos_step'))fit_variant(main,paste0('Primary_',mode),mode)
fit_variant(main[Year>=1997],'Primary_1997_2025')
fit_variant(paired[Year>=1962&Year<=2026&Eligible==TRUE],'Daily_ThroughAvailable2026')
for(label in c('ProviderQC','Hourly98_90','Hourly90_80')){
  z <- if(label=='ProviderQC')provider[Eligible==TRUE] else if(label=='Hourly98_90')hm[Eligible==TRUE] else hm[RelaxedEligible==TRUE]
  z <- merge(z,global,by=c('Year','Month'))[Year>=1962&Year<=2025]
  fit_variant(z,label)
  matched <- merge(main[,.(Year,Month,PrimaryC=LocalC)],z[,.(Year,Month,OtherC=LocalC,GlobalC)],by=c('Year','Month'))
  fit_variant(matched[,.(Year,Month,LocalC=PrimaryC,GlobalC)],paste0('Primary_Matched_',label))
}
ng <- fread(inputs[['nasa']],skip=1,colClasses='character');ng <- melt(ng,id.vars='Year',measure.vars=month.abb,variable.name='MonthName',value.name='Value')
ng[,`:=`(Year=as.integer(Year),Month=match(MonthName,month.abb),GlobalC=suppressWarnings(as.numeric(Value)))]
for(label in c('NASA_GISTEMP','Legacy_Berkeley')){
  g <- if(label=='NASA_GISTEMP')ng[,.(Year,Month,GlobalC)] else legacy[,.(Year,Month,GlobalC)]
  z <- merge(main[,.(Year,Month,LocalC)],g,by=c('Year','Month'))[is.finite(GlobalC)]
  fit_variant(z,label)
  matched <- merge(main,z[,.(Year,Month)],by=c('Year','Month'))
  fit_variant(matched,paste0('Primary_Matched_',label))
}
sensitivity <- rbindlist(sensitivity);fwrite(sensitivity,file.path(out,'source_and_detrending_sensitivities.csv'))
fwrite(merge(main[,.(Year,Month,PrimaryC=LocalC)],provider[,.(Year,Month,ProviderC=LocalC,ProviderEligible=Eligible)],by=c('Year','Month')),
  file.path(out,'primary_provider_monthly_comparison.csv'))
# Plots: pointwise uncertainty, with and without shared trends distinguished.
p <- ggplot(allpoint[Month>0],aes(Month,R))+geom_hline(yintercept=0,color='#888888',linetype=2)+
  geom_linerange(aes(ymin=RLower,ymax=RUpper),color='#14656b',linewidth=.8)+
  geom_line(color='#14656b',linewidth=.6)+geom_point(aes(color='After removing trends'),size=2.6)+
  geom_line(aes(y=RawR),color='#b25d3c',linetype=3,linewidth=.6)+geom_point(aes(y=RawR,color='Before removing trends'),shape=1,size=2.3)+
  scale_x_continuous(breaks=1:12,labels=month.abb)+scale_y_continuous(limits=c(-1,1),breaks=seq(-1,1,.25))+
  scale_color_manual(values=c('After removing trends'='#14656b','Before removing trends'='#b25d3c'),name=NULL)+
  labs(title='Tallahassee and global temperature: do warm months coincide?',
    subtitle='1962–2025 | 64 comparisons per calendar month | Berkeley Earth global land + ocean',
    x=NULL,y='Pearson correlation across years',
    caption='Separate linear year trends removed from each calendar month in both records. Bars: pointwise 95% paired year-block bootstrap intervals.\nTallahassee: monthly mean of daily (high + low)/2, preserved airport series. Global: Berkeley Earth high-resolution beta, December 2026 snapshot.\nIntervals use four-year blocks and refit both trends in 4,999 replicates; station and nonlinear-trend sensitivities are saved separately.')+
  theme_minimal(base_size=12)+theme(panel.grid.minor=element_blank(),legend.position='bottom',plot.caption=element_text(hjust=0,size=9))
ptype <- if(capabilities('aqua'))'quartz' else getOption('bitmapType')
ggsave(file.path(out,'monthly_temperature_correlations.png'),p,width=11,height=7,dpi=180,bg='white',device=grDevices::png,type=ptype)
p2 <- ggplot(allpoint[Month>0],aes(Month,100*PAboveGivenGlobalAbove))+
  geom_hline(yintercept=50,color='#bbbbbb',linetype=2)+
  geom_linerange(aes(ymin=100*PAboveGivenGlobalAboveLower,ymax=100*PAboveGivenGlobalAboveUpper),color='#14656b')+
  geom_line(color='#14656b')+geom_point(aes(color='When globe is above expectation'),size=2.6)+
  geom_point(aes(y=100*BaselineAbove,color='All years for that calendar month'),shape=1,size=2.6)+
  scale_x_continuous(breaks=1:12,labels=month.abb)+scale_y_continuous(limits=c(0,100),breaks=seq(0,100,10))+
  scale_color_manual(values=c('When globe is above expectation'='#14656b','All years for that calendar month'='#777777'),name=NULL)+
  labs(title='How often is Tallahassee also warmer than expected?',subtitle='Expectation means the fitted calendar-month linear trend, not a fixed historical normal',
    x=NULL,y='Tallahassee above expectation (%)',caption='Observed conditional proportions, 1962–2025; above expectation means a positive detrended residual.\nBars: pointwise 95% paired four-year-block bootstrap intervals, with trends refitted. These are descriptive concurrent associations, not forecasts.')+
  theme_minimal(base_size=12)+theme(panel.grid.minor=element_blank(),legend.position='bottom',plot.caption=element_text(hjust=0,size=9))
ggsave(file.path(out,'monthly_conditional_warm_probabilities.png'),p2,width=11,height=7,dpi=180,bg='white',device=grDevices::png,type=ptype)
residuals[,MonthName:=factor(Month,levels=1:12,labels=month.abb)]
p3 <- ggplot(residuals,aes(GlobalResidualC,LocalResidualC*1.8))+geom_hline(yintercept=0,color='#bbbbbb')+
  geom_vline(xintercept=0,color='#bbbbbb')+geom_point(alpha=.6,color='#14656b',size=1.3)+geom_smooth(method='lm',formula=y~x,se=FALSE,color='#b25d3c',linewidth=.65)+
  facet_wrap(~MonthName,ncol=4,scales='free_y')+labs(title='Month-by-month temperature departures after removing linear trends',
    subtitle='Tallahassee airport versus Berkeley Earth, 1962–2025',x='Global departure from fitted trend (°C)',y='Airport departure from fitted trend (°F)',
    caption='Each point is one year; every panel contains 64 years. Vertical scales vary across calendar months. Lines describe concurrent association.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),plot.caption=element_text(hjust=0,size=9))
ggsave(file.path(out,'monthly_detrended_scatterplots.png'),p3,width=12,height=9,dpi=180,bg='white',device=grDevices::png,type=ptype)
checks <- list(FrozenDailySourceHashesVerified=TRUE,NativeDailySHA256Verified=TRUE,
  FrozenGlobalSourceSHA256Verified=TRUE,HourlySelectionHashesVerified=TRUE,NasaSourceHashVerified=TRUE,
  PrimaryHas64CompleteYearsPerCalendarMonth=nrow(main)==768L,NoNewTemperatureImputation=TRUE,
  ResidualsOrthogonalToControls=TRUE,PartialSlopeFWLIdentity=TRUE,AllBootstrapDrawsFinite=TRUE,
  LegacyBerkeleyAirOverSeaIceSectionOnly=TRUE,DataGitIgnored=TRUE)
stopifnot(all(unlist(checks)));jsonlite::write_json(checks,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
source(file.path(code,'render_report.R'));render_global_report(out)
jsonlite::write_json(list(primary_years=c(1962,2025),primary_local='preserved daily high/low midpoint, complete calendar months',
  primary_global='Berkeley Earth BEST-HR global land/ocean monthly anomaly, beta',
  source_base_period='1951–1980; additive offsets do not affect detrended correlations',
  primary_control='Separate calendar-month intercepts and linear year trends in both series',
  probability_definition='P(local residual > 0 | global residual > 0)',bootstrap=spec,
  primary_HAC_calendar_lag_years=3,monthly_multiple_testing='Holm adjustment across 12 HAC slope tests',
  bootstrap_intervals='Pointwise paired circular year-block percentile intervals; trends refit every draw',
  seed_and_indices='See specs; starts are sample.int(64,ceiling(64/block),replace=TRUE)',
  code_md5=as.list(tools::md5sum(file.path(code,c('run_analysis.R','methods.R','download.py','render_report.R','validate.py'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
cat('\nPrimary monthly results:\n');print(allpoint[Month>0,.(Month,N,RawR,R,RLower,RUpper,PHAC,PHolm,
  GlobalAboveN,BothAboveN,PAboveGivenGlobalAbove,BaselineAbove)])
cat('\nAnnual result (supporting):\n');print(allpoint[Month==0])
cat('\nSensitivities:\n');print(sensitivity[,.(MeanMonthlyR=mean(R),MinimumR=min(R),MaximumR=max(R)),by=Variant])
