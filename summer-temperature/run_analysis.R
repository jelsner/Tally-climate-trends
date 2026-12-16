#!/usr/bin/env Rscript
# June-August mean/quantile trends and peak-calendar-date comparisons.
for(p in c('data.table','jsonlite','ggplot2','quantreg'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
if(length(commandArgs(TRUE)))stop('This fixed release accepts no arguments.')
out <- file.path(repo,'local-data','summer-temperature','summer-1962-2026-high-quantiles-v1')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
inputs <- c(primary=file.path(repo,'extension-2026/data/airport_daily_analysis.csv'),
  old_native=file.path(repo,'extension-2026/data/USW00093805.dly'),
  new_native=file.path(repo,'local-data/daily-weather/ghcnd-2026-12-15/USW00093805.dly'),
  new_manifest=file.path(repo,'local-data/daily-weather/ghcnd-2026-12-15/download_manifest.json'),
  previous_source_manifest=file.path(repo,'winter-warming/data/source_manifest.csv'),
  lcd_2025=file.path(repo,'extension-2026/data/NOAA_LCD_2025_08.pdf'),
  ols_methods=file.path(repo,'winter-warming/statistics.R'),
  quantile_methods=file.path(repo,'annual-rainfall/quantile_methods.R'),
  calendar_methods=file.path(repo,'winter-warming/calendar_minimum_methods.R'),design=file.path(code,'DESIGN.md'),
  user_scope=file.path(code,'HIGH_ONLY_SCOPE.md'))
stopifnot(all(file.exists(inputs)))
hashes <- data.frame(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
manifest <- file.path(out,'input_manifest.csv')
if(file.exists(manifest)) {
  old <- read.csv(manifest);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else write.csv(hashes,manifest,row.names=FALSE)
source(inputs[['ols_methods']]);test_statistics()
source(inputs[['quantile_methods']]);test_quantile_methods()
source(inputs[['calendar_methods']]);test_calendar_methods()
source(file.path(code,'prepare_data.R'))
prepared <- prepare_summer(repo,out);daily <- prepared$daily;coverage <- prepared$coverage
summer <- daily[Month %in% 6:8]
years <- 1962:2026;PERIODS <- c('1962-1991','1997-2026');ELEMENTS <- c('TMIN','TMAX')
COHORTS <- list(`1962-1991`=1962:1991,`1997-2026`=1997:2026)
annual <- summer[,.(Days=.N,MeanLowF=mean(LowF),MeanHighF=mean(HighF),
  MeanTemperatureF=mean((LowF+HighF)/2),LowMinusHighF=mean(LowF-HighF)),by=.(Variant,Year)]
stopifnot(all(annual$Days==92L),nrow(annual[Variant=='Primary'])==65L)
fwrite(annual,file.path(out,'summer_mean_temperatures.csv'))
empirical <- summer[,data.table(Element='TMAX',Tau=TAUS,
  TemperatureF=as.numeric(quantile(HighF,TAUS,type=7))),by=.(Variant,Year)]
fwrite(empirical,file.path(out,'within_summer_daily_percentiles_by_year.csv'))
mean_results <- list();mean_curves <- list()
for(variant in unique(annual$Variant))for(period in c('PostMove1962','Recent1997')) {
  z <- annual[Variant==variant&Year>=if(period=='PostMove1962')1962L else 1997L][order(Year)]
  for(measure in c('MeanLowF','MeanHighF','LowMinusHighF')) {
    f <- fit_temperature(z$Year,z[[measure]])
    for(lag in c(1L,4L,8L)) {
      r <- summarize_fit(f,lag)
      r$row$BonferroniLower <- r$row$Estimate-qt(1-.05/4,r$row$N-2)*r$row$SlopeSE
      r$row$BonferroniUpper <- r$row$Estimate+qt(1-.05/4,r$row$N-2)*r$row$SlopeSE
      meta <- data.table(Variant=variant,Period=period,Measure=measure,Lag=lag)
      mean_results[[length(mean_results)+1L]] <- cbind(meta,r$row)
      if(lag==4L) {
        cv <- as.data.table(r$curve);setnames(cv,'EndingYear','Year')
        mean_curves[[length(mean_curves)+1L]] <- cbind(meta,cv)
      }
    }
    if(variant=='Primary'&&measure!='LowMinusHighF') {
      response <- if(measure=='MeanLowF')'LowF' else 'HighF'
      pooled <- summer[Variant=='Primary'&Year %in% z$Year]
      check <- lm(pooled[[response]]~I((pooled$Year-2000)/10))
      stopifnot(abs(unname(coef(check)[2])-f$par[2])<1e-10)
    }
  }
}
mean_trends <- rbindlist(mean_results);mean_predictions <- rbindlist(mean_curves)
fwrite(mean_trends,file.path(out,'summer_mean_trends.csv'))
fwrite(mean_predictions,file.path(out,'fitted_summer_means.csv'))
cohort_means <- rbindlist(lapply(names(COHORTS),function(period)
  annual[Year %in% COHORTS[[period]],.(Summers=.N,MeanLowF=mean(MeanLowF),MeanHighF=mean(MeanHighF),
    MeanTemperatureF=mean(MeanTemperatureF)),by=Variant][,Period:=period]))
fwrite(cohort_means,file.path(out,'cohort_mean_temperatures.csv'))
source(file.path(code,'quantile_analysis.R'))
source(file.path(code,'calendar_peaks.R'))
stopifnot(identical(unique(quantile_trends$Element),'TMAX'),
  identical(unique(empirical$Element),'TMAX'),
  setequal(unique(primary_peaks$Element),c('TMIN','TMAX')))
verification <- list(prior_and_new_native_hashes_verified=TRUE,complete_summer_2026_audited=TRUE,
  quantile_scope_highs_only_and_calendar_scope_both_extrema_verified=TRUE,
  all_65_primary_summers_have_92_paired_days=TRUE,no_overlapping_native_revisions=TRUE,
  inherited_repairs_and_provider_sensitivities_saved=TRUE,daily_and_seasonal_mean_OLS_slopes_agree=TRUE,
  daily_quantile_grouping_matches_expanded_objectives=TRUE,quantile_independent_objectives_verified=TRUE,
  whole_year_bootstrap_shared_between_high_temperature_models_quantiles=TRUE,
  bootstrap_indices_reproduced_and_all_draws_finite=TRUE,paired_quantile_differences_saved=TRUE,
  thirty_summers_per_cohort_and_date_verified=TRUE,padded_calendar_smoothers_independently_verified=TRUE,
  calendar_resampling_pairing_and_dates_verified=TRUE,all_outputs_Git_ignored_and_untracked=TRUE)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(season='June-August',trend_years=years,cohorts=COHORTS,
  quantile_models=c('Daily-high-temperature distribution','Distribution of summer-average high temperatures'),
  quantile_elements='TMAX only',
  input_md5=as.list(setNames(hashes$MD5,hashes$Key)),quantreg_version=as.character(packageVersion('quantreg')),
  code_md5=as.list(tools::md5sum(file.path(code,c('run_analysis.R','prepare_data.R','quantile_analysis.R','calendar_peaks.R','render_report.R'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
source(file.path(code,'render_report.R'))
cat('\nSummer mean trends:\n');print(mean_trends[Variant=='Primary'&Period=='PostMove1962'&Lag==4,
  .(Measure,N,Estimate,Lower,Upper,P)])
cat('\nQuantile trends:\n');print(quantile_trends[BlockLength==4,.(Model,Element,Tau,Estimate,Lower,Upper)])
cat('\nHottest dates:\n');print(primary_peaks[WindowDays %in% c(1,31)&BlockLength==1,
  .(Element,WindowDays,DatesEarly,DatesLater,ShiftDays,LowerShift,UpperShift)])
