#!/usr/bin/env Rscript
# Fixed completeness rules and clock-balanced winter means from selected hours.
for(p in c('data.table','jsonlite','ggplot2'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
filearg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',filearg)));repo <- dirname(code)
if(length(commandArgs(TRUE)))stop('This frozen release accepts no arguments.')
root <- file.path(repo,'local-data','hourly-weather','ghcnh-2026-12-15')
selected <- file.path(root,'selection-v1');out <- file.path(root,'winter-means-v1')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
if(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))!=0)stop('Output must be Git-ignored.')
stopifnot(length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0L)
variants <- c('primary','all_reports','tight_10')
inputs <- c(setNames(file.path(selected,paste0('hourly_temperature_',variants,'.csv.gz')),variants),
  daily_reference=file.path(repo,'winter-warming','results','winter_summary_coverage.csv'),
  reference_methods=file.path(repo,'winter-warming','statistics.R'),
  selection_manifest=file.path(selected,'selection_manifest.json'),
  selection_verification=file.path(selected,'verification.json'),
  design=file.path(code,'WINTER_MEANS_DESIGN.md'))
stopifnot(all(file.exists(inputs)))
hashes <- data.frame(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
frozen <- file.path(out,'input_manifest.csv')
if(file.exists(frozen)) {
  old <- read.csv(frozen)
  if(!identical(old$Key,hashes$Key)||any(old$MD5!=hashes$MD5))stop('Input hash mismatch. Preserve this release and prepare a separate version.')
} else write.csv(hashes,frozen,row.names=FALSE)
verify <- system2('python3',c(shQuote(file.path(code,'download.py'))),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verify,'status')))stop(paste(verify,collapse='\n'))
cat(paste(verify,collapse='\n'),'\n')
selection_check <- jsonlite::fromJSON(inputs[['selection_verification']])
stopifnot(all(unlist(selection_check)))
source(inputs[['reference_methods']]);test_statistics()
source(file.path(code,'winter_mean_rules.R'));test_winter_means()
fwrite(WINTER_RULES,file.path(out,'completeness_rules.csv'))
all <- list();cell_output <- list();input_coverage <- list()
cols <- c('TargetEpoch','ActualEpoch','RawRow','NominalEST','Year','Month','Hour','Date',
  'Selected','TemperatureC','TemperatureF','TempStatus')
for(variant in variants) {
  a <- fread(inputs[[variant]],select=cols,colClasses=list(character=c('NominalEST','Date','TempStatus')))
  setorder(a,TargetEpoch)
  stopifnot(!anyDuplicated(a$TargetEpoch),all(diff(a$TargetEpoch)==3600),
    all(a$Selected==is.finite(a$TemperatureC)),
    all(a[Selected==TRUE]$TempStatus=='not_rejected'),
    max(abs(a[Selected==TRUE]$TemperatureF-(a[Selected==TRUE]$TemperatureC*1.8+32)))<1e-10,
    all(as.integer(substr(a$NominalEST,12,13))==a$Hour),
    all(as.integer(substr(a$NominalEST,6,7))==a$Month))
  input_coverage[[variant]] <- data.table(Variant=variant,ExpectedHours=nrow(a),SelectedHours=sum(a$Selected))
  for(season in c('DJF','NovMar'))for(year in 1962:2026) {
    first <- as.Date(sprintf('%d-%s',year-1,if(season=='DJF')'12-01' else '11-01'))
    end <- as.Date(sprintf('%d-%s',year,if(season=='DJF')'03-01' else '04-01'))
    lo <- as.numeric(as.POSIXct(paste(first,'05:00:00'),tz='UTC'))
    hi <- as.numeric(as.POSIXct(paste(end,'05:00:00'),tz='UTC'))
    z <- summarize_winter(a[TargetEpoch>=lo&TargetEpoch<hi],year,season,variant,
      if(variant=='primary')WINTER_RULES else WINTER_RULES[Rule=='primary99'])
    all[[length(all)+1L]] <- z$winters;cell_output[[length(cell_output)+1L]] <- z$cells
  }
  rm(a);invisible(gc(FALSE))
}
winters <- rbindlist(all);cells <- rbindlist(cell_output)
setorder(winters,Variant,Rule,Season,EndingYear)
fwrite(winters,file.path(out,'winter_means_coverage.csv'),na='')
for(season in c('DJF','NovMar'))fwrite(
  winters[Variant=='primary'&Rule=='primary99'&Season==season],
  file.path(out,paste0('primary_',tolower(season),'_winter_means.csv')),na='')
fwrite(cells,file.path(out,'observed_month_hour_cell_means.csv'),na='')
fwrite(rbindlist(input_coverage),file.path(out,'input_hour_coverage.csv'))
fwrite(winters[Eligible==FALSE],file.path(out,'excluded_winters.csv'),na='')
coverage_summary <- winters[,.(CandidateWinters=.N,EligibleWinters=sum(Eligible),
  FirstEligible=if(any(Eligible))min(EndingYear[Eligible]) else NA_integer_,
  LastEligible=if(any(Eligible))max(EndingYear[Eligible]) else NA_integer_,
  LargestBalancedAvailableDifferenceF=if(any(Eligible))max(abs(BalancedMinusAvailableF[Eligible])) else NA_real_),
  by=.(Variant,Rule,Season)]
fwrite(coverage_summary,file.path(out,'eligibility_summary.csv'))

METRICS <- c('MeanHourlyF','NightBlockF','DayBlockF','NightMinusDayF','AvailableHourMeanF')
fits <- list();curves <- list()
fit_series <- function(z,metric,variant,rule,season,comparison='OwnEligible') {
  z <- z[Eligible==TRUE&is.finite(get(metric))][order(EndingYear)]
  if(nrow(z)<20L)stop('Fewer than 20 winters for ',paste(variant,rule,season,metric,comparison))
  f <- fit_temperature(z$EndingYear,z[[metric]])
  for(lag in c(1L,4L,8L)) {
    r <- summarize_fit(f,lag)
    meta <- data.table(Variant=variant,Rule=rule,Season=season,Measure=metric,Comparison=comparison,Lag=lag)
    fits[[length(fits)+1L]] <<- cbind(meta,r$row)
    if(lag==4L)curves[[length(curves)+1L]] <<- cbind(meta,r$curve)
  }
}
for(variant in variants)for(season in c('DJF','NovMar')) {
  rules <- if(variant=='primary')WINTER_RULES$Rule else 'primary99'
  for(rule in rules)for(metric in METRICS)
    fit_series(winters[Variant==variant&Rule==rule&Season==season],metric,variant,rule,season)
}

# Same-winter comparisons distinguish changed sample composition from measures.
reference <- fread(inputs[['daily_reference']])
reference <- reference[Source=='Primary'&Eligible==TRUE&EndingYear>=1962&EndingYear<=2026]
matched <- list()
for(season in c('DJF','NovMar')) {
  p <- winters[Variant=='primary'&Rule=='primary99'&Season==season&Eligible==TRUE]
  ref <- reference[Season==season]
  daily <- merge(p[,.(EndingYear,Winter,HourlyMeanF=MeanHourlyF)],ref[,.(EndingYear,DailyMidpointF=MeanTemp)],by='EndingYear')
  daily[,`:=`(HourlyMinusDailyF=HourlyMeanF-DailyMidpointF,Season=season)]
  matched[[paste0(season,'_daily')]] <- daily
  dr <- ref[,.(EndingYear,Eligible=TRUE,MeanHourlyF=MeanTemp)]
  fit_series(dr,'MeanHourlyF','daily_midpoint','all_complete',season,'All65Daily')
  fit_series(dr[EndingYear %in% p$EndingYear],'MeanHourlyF','daily_midpoint','primary99',season,'MatchedPrimaryWinters')
  for(other in c('strict100','relaxed95')) {
    a <- winters[Variant=='primary'&Rule==other&Season==season&Eligible==TRUE]
    shared <- intersect(p$EndingYear,a$EndingYear)
    fit_series(p[EndingYear %in% shared],'MeanHourlyF','primary','primary99',season,paste0('SharedWith_',other))
    fit_series(a[EndingYear %in% shared],'MeanHourlyF','primary',other,season,'MatchedPrimaryWinters')
  }
  for(variant in c('all_reports','tight_10')) {
    a <- winters[Variant==variant&Rule=='primary99'&Season==season&Eligible==TRUE]
    shared <- intersect(p$EndingYear,a$EndingYear)
    b <- merge(p[,.(EndingYear,PrimaryMeanF=MeanHourlyF)],a[,.(EndingYear,AlternativeMeanF=MeanHourlyF)],by='EndingYear')
    b[,`:=`(DifferenceF=AlternativeMeanF-PrimaryMeanF,Season=season,Alternative=variant)]
    matched[[paste(season,variant,sep='_')]] <- b
    fit_series(p[EndingYear %in% shared],'MeanHourlyF','primary','primary99',season,paste0('SharedWith_',variant))
    fit_series(a[EndingYear %in% shared],'MeanHourlyF',variant,'primary99',season,'MatchedPrimaryWinters')
  }
}
fwrite(rbindlist(matched[grepl('_daily$',names(matched))]),file.path(out,'matched_daily_midpoint_comparison.csv'))
fwrite(rbindlist(matched[!grepl('_daily$',names(matched))]),file.path(out,'matched_selection_variant_comparison.csv'))
trends <- rbindlist(fits);predictions <- rbindlist(curves)
fwrite(trends,file.path(out,'trend_estimates.csv'))
fwrite(predictions,file.path(out,'fitted_means.csv'))
period_means <- list()
for(season in c('DJF','NovMar'))for(rule in WINTER_RULES$Rule)for(range in list(c(1962L,1991L),c(1997L,2026L))) {
  z <- winters[Variant=='primary'&Rule==rule&Season==season&Eligible==TRUE&EndingYear>=range[1]&EndingYear<=range[2]]
  period_means[[length(period_means)+1L]] <- data.table(Variant='primary',Rule=rule,Season=season,
    Period=paste(range,collapse='-'),CandidateWinters=30L,EligibleWinters=nrow(z),
    MeanHourlyF=mean(z$MeanHourlyF),NightBlockF=mean(z$NightBlockF),DayBlockF=mean(z$DayBlockF))
}
period_means <- rbindlist(period_means)
fwrite(period_means,file.path(out,'period_means.csv'))

# Numerical and eligibility identities on real data, without assuming a warming sign.
e <- winters[Eligible==TRUE]
stopifnot(max(abs(e$MeanHourlyF-(e$NightBlockF+e$DayBlockF)/2))<1e-10,
  max(abs(e$NightMinusDayF-(e$NightBlockF-e$DayBlockF)))<1e-10,
  all(is.na(winters[Eligible==FALSE]$MeanHourlyF)),
  max(abs(winters[Variant=='primary'&Rule=='strict100'&Eligible==TRUE]$BalancedMinusAvailableF))<1e-10)
for(season in c('DJF','NovMar')) {
  p <- winters[Variant=='primary'&Rule=='primary99'&Season==season&Eligible==TRUE]
  s <- winters[Variant=='primary'&Rule=='strict100'&Season==season&Eligible==TRUE]
  r <- winters[Variant=='primary'&Rule=='relaxed95'&Season==season&Eligible==TRUE]
  stopifnot(all(s$EndingYear %in% p$EndingYear),all(p$EndingYear %in% r$EndingYear))
}
verification <- list(input_hashes_verified=TRUE,prior_selection_verification_passed=TRUE,
  synthetic_weighting_and_completeness_tests_passed=TRUE,full_expected_hour_grids_verified=TRUE,
  leap_year_denominators_verified=TRUE,day_night_mean_identity_verified=TRUE,
  complete_mean_equals_available_hour_mean_verified=TRUE,nested_eligibility_verified=TRUE,
  failed_primary_means_not_reported=TRUE,actual_year_covariance_verified=TRUE,
  no_hourly_values_filled=TRUE,data_Git_ignored_and_untracked=TRUE)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
jsonlite::write_json(list(input_md5=as.list(setNames(hashes$MD5,hashes$Key)),
  rules=WINTER_RULES,clock='fixed EST UTC-5',night_hours=NIGHT_HOURS,
  estimator='equal clock-hour cell means within each month; calendar-day month weights',
  assumption='Observed days represent missing days within month/hour cells; not proven by coverage',
  primary='primary selection, primary99 completeness, DJF, MeanHourlyF, lag-four covariance',
  code_md5=as.list(tools::md5sum(file.path(code,c('winter_means.R','winter_mean_rules.R','render_winter_means.R'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
source(file.path(code,'render_winter_means.R'))
cat('\nEligibility:\n');print(coverage_summary)
cat('\nPrimary means/trends:\n');print(trends[Variant=='primary'&Rule=='primary99'&Season=='DJF'&Lag==4&Comparison=='OwnEligible',
  .(Measure,N,Estimate,Lower,Upper,P)])
