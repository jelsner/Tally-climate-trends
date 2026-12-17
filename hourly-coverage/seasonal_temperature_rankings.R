#!/usr/bin/env Rscript
# Rank full JJA and DJF all-hour means, using the established fixed-hour rules.
for(p in c('data.table','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15')
out <- file.path(root,'season-rankings-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
variants <- c('primary','all_reports','tight_10')
inputs <- c(setNames(file.path(root,'selection-v1',paste0('hourly_temperature_',variants,'.csv.gz')),variants),
  methods=file.path(code,'winter_mean_rules.R'),
  prior_inputs=file.path(root,'winter-means-v1/input_manifest.csv'),
  prior_winter_means=file.path(root,'winter-means-v1/winter_means_coverage.csv'),
  prior_winter_checks=file.path(root,'winter-means-v1/verification.json'),
  selection_checks=file.path(root,'selection-v1/verification.json'))
stopifnot(all(file.exists(inputs)),all(unlist(jsonlite::fromJSON(inputs[['prior_winter_checks']]))),
  all(unlist(jsonlite::fromJSON(inputs[['selection_checks']]))))
prior_hashes <- fread(inputs[['prior_inputs']])
stopifnot(all(unname(tools::md5sum(prior_hashes$Path))==prior_hashes$MD5))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
manifest <- file.path(out,'input_manifest.csv')
if(file.exists(manifest)) {
  old <- fread(manifest);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else fwrite(hashes,manifest)
source(inputs[['methods']]);test_winter_means()
rules <- copy(WINTER_RULES);setnames(rules,'WinterPct','SeasonPct')
fwrite(rules,file.path(out,'completeness_rules.csv'))
season_summary <- function(a,year,season,variant,rules) {
  first <- as.Date(sprintf('%d-%s',if(season=='Winter')year-1L else year,if(season=='Winter')'12-01' else '06-01'))
  end <- as.Date(sprintf('%d-%s',year,if(season=='Winter')'03-01' else '09-01'))
  lo <- as.numeric(as.POSIXct(paste(first,'05:00:00'),tz='UTC'))
  hi <- as.numeric(as.POSIXct(paste(end,'05:00:00'),tz='UTC'))
  a <- a[TargetEpoch>=lo&TargetEpoch<hi]
  stopifnot(nrow(a)==as.integer(end-first)*24L,all(diff(a$TargetEpoch)==3600),
    min(a$TargetEpoch)==lo,max(a$TargetEpoch)==hi-3600L,
    identical(a$Selected,is.finite(a$TemperatureC)))
  cells <- a[,.(ExpectedDays=.N,SelectedHours=sum(Selected),
    MeanC=if(any(Selected))mean(TemperatureC[Selected]) else NA_real_),by=.(Month,Hour)]
  stopifnot(nrow(cells)==72L,all(cells[,uniqueN(Hour),by=Month]$V1==24L))
  months <- a[,.(ExpectedHours=.N,SelectedHours=sum(Selected)),by=Month]
  n <- nrow(a);observed <- sum(a$Selected);gap <- max_missing_run(a$Selected)
  balanced <- unname(balanced_means(cells)['AllC'])
  raw <- mean(a$TemperatureC[a$Selected])
  if(n==observed)stopifnot(abs(balanced-raw)<1e-10)
  label <- if(season=='Winter')paste0(year-1L,'-',substr(year,3L,4L)) else as.character(year)
  rbindlist(lapply(seq_len(nrow(rules)),function(i) {
    r <- rules[i]
    pass <- c(season=100L*observed>=r$SeasonPct*n,
      month=all(100L*months$SelectedHours>=r$MonthPct*months$ExpectedHours),
      month_hour=all(100L*cells$SelectedHours>=r$MonthHourPct*cells$ExpectedDays),missing_run=gap<=r$MaxGap)
    ok <- all(pass)
    data.table(Variant=variant,Rule=r$Rule,Season=season,Year=year,SeasonLabel=label,
      StartDate=first,EndDate=end-1L,ExpectedHours=n,ObservedHours=observed,Coverage=observed/n,
      MinimumMonthCoverage=min(months$SelectedHours/months$ExpectedHours),
      MinimumMonthHourCoverage=min(cells$SelectedHours/cells$ExpectedDays),MaximumMissingRun=gap,
      Eligible=ok,ExclusionReasons=paste(names(pass)[!pass],collapse=';'),
      MeanHourlyC=if(ok)balanced else NA_real_,MeanHourlyF=if(ok)balanced*1.8+32 else NA_real_,
      ObservedBalancedMeanF=balanced*1.8+32,
      AvailableHourMeanF=if(ok)raw*1.8+32 else NA_real_)
  }))
}
all <- list()
for(variant in variants) {
  a <- fread(inputs[[variant]],select=c('TargetEpoch','Year','Month','Hour','Selected','TemperatureC','TempStatus'))
  setorder(a,TargetEpoch)
  stopifnot(!anyDuplicated(a$TargetEpoch),all(diff(a$TargetEpoch)==3600),
    all(a[Selected==TRUE,TempStatus]=='not_rejected'))
  use_rules <- if(variant=='primary')rules else rules[Rule=='primary99']
  for(season in c('Summer','Winter'))for(year in if(season=='Summer')1961:2026 else 1962:2026)
    all[[length(all)+1L]] <- season_summary(a,year,season,variant,use_rules)
}
seasons <- rbindlist(all)
# Independently recomputed DJF eligibility and temperatures must reproduce the frozen study.
old <- fread(inputs[['prior_winter_means']])[Season=='DJF']
check <- merge(seasons[Season=='Winter'],old,
  by.x=c('Variant','Rule','Year'),by.y=c('Variant','Rule','EndingYear'),suffixes=c('New','Old'))
stopifnot(nrow(check)==nrow(old),all(check$EligibleNew==check$EligibleOld),
  max(abs(check$MeanHourlyFNew-check$MeanHourlyFOld),na.rm=TRUE)<1e-10,
  all(check$MaximumMissingRunNew==check$MaximumMissingRunOld),
  max(abs(check$MinimumMonthHourCoverageNew-check$MinimumMonthHourCoverageOld))<1e-10)
fwrite(seasons,file.path(out,'seasonal_hourly_means_and_coverage.csv'))
fwrite(seasons[Eligible==FALSE],file.path(out,'excluded_seasons.csv'))
ranked <- seasons[Eligible==TRUE,{
  warm <- copy(.SD);setorder(warm,-MeanHourlyF,Year)
  cold <- copy(.SD);setorder(cold,MeanHourlyF,Year)
  warm[,`:=`(Direction='Warmest',Rank=seq_len(.N))]
  cold[,`:=`(Direction='Coldest',Rank=seq_len(.N))]
  rbind(warm,cold)
},by=.(Variant,Rule,Season)]
fwrite(ranked,file.path(out,'all_season_rankings.csv'))
eligible_top <- ranked[Variant=='primary'&Rule=='primary99'&Rank<=10L]
setorder(eligible_top,Season,Direction,Rank)
fwrite(eligible_top,file.path(out,'top_ten_primary_eligible_seasons.csv'))
fwrite(ranked[Rank<=10L],file.path(out,'top_ten_sensitivity_rankings.csv'))
# All-candidate rankings answer the full-period descriptive request without
# choosing a relaxed completeness cutoff after inspecting temperatures.
# Keep the prior primary eligibility flag prominently attached to each estimate.
available <- seasons[Variant=='primary'&Rule=='primary99',{
  warm <- copy(.SD);setorder(warm,-ObservedBalancedMeanF,Year)
  cold <- copy(.SD);setorder(cold,ObservedBalancedMeanF,Year)
  warm[,`:=`(Direction='Warmest',Rank=seq_len(.N))]
  cold[,`:=`(Direction='Coldest',Rank=seq_len(.N))]
  rbind(warm,cold)
},by=Season]
stopifnot(all(is.finite(available$ObservedBalancedMeanF)),
  available[Season=='Summer',uniqueN(Year)]==66L,available[Season=='Winter',uniqueN(Year)]==65L)
available[,CoverageFlag:=fifelse(Eligible,'','*')]
fwrite(available,file.path(out,'all_available_season_rankings.csv'))
top <- available[Rank<=10L]
setorder(top,Season,Direction,Rank)
fwrite(top,file.path(out,'top_ten_summers_and_winters.csv'))
eligibility <- seasons[,.(Candidates=.N,EligibleSeasons=sum(Eligible),
  Excluded=paste(SeasonLabel[!Eligible],collapse='; ')),by=.(Variant,Rule,Season)]
fwrite(eligibility,file.path(out,'eligibility_summary.csv'))
for(variant in variants)for(season in c('Summer','Winter')) {
  rules_used <- unique(seasons[Variant==variant&Season==season,Rule])
  for(rule in rules_used) {
    z <- ranked[Variant==variant&Rule==rule&Season==season]
    stopifnot(nrow(z)==2L*seasons[Variant==variant&Rule==rule&Season==season,sum(Eligible)],
      all(z[Direction=='Warmest',diff(MeanHourlyF)]<=0),all(z[Direction=='Coldest',diff(MeanHourlyF)]>=0))
  }
}
table_lines <- function(season) {
  z <- top[Season==season]
  warm <- z[Direction=='Warmest'][order(Rank)];cold <- z[Direction=='Coldest'][order(Rank)]
  c('| Rank | Warmest season | Mean °F | Coldest season | Mean °F |','|---:|---|---:|---|---:|',
    sprintf('| %d | %s%s | %.2f | %s%s | %.2f |',warm$Rank,warm$SeasonLabel,warm$CoverageFlag,
      warm$ObservedBalancedMeanF,cold$SeasonLabel,cold$CoverageFlag,cold$ObservedBalancedMeanF))
}
main_eligibility <- eligibility[Variant=='primary'&Rule=='primary99']
writeLines(c('# Hottest and coldest summers; warmest and coldest winters','',
  'Airport hourly observations, fixed EST (UTC-5), through the frozen December 2026 archive. Seasons rank by their available-observation, clock-balanced all-hour mean temperature, rather than their hottest/coldest individual reading or daily-extrema midpoint. Summer is June-August and winter is December-February. Winter years are ending years: 1962 means December 1961-February 1962.','',
  'The main lists cover every completed candidate season. An asterisk (*) flags seasons that fail the earlier strict primary completeness rule: their available-observation means are provisional descriptive estimates and were not admitted to the earlier winter trend analysis. Separate eligible-only and completeness-sensitivity rankings are saved. No replacement coverage threshold is chosen to admit particular seasons.','',
  'The candidates are summers 1961-2026 and winters 1961-62 through 2025-26. The March 29, 1961 start allows all of summer 1961 but not winter 1960-61. Winter 2026-27 is unfinished; the source already contains the entire summer of 2026.','',
  '## Summer rankings','',table_lines('Summer'),'',
  '## Winter rankings','',table_lines('Winter'),'',
  '## Coverage and mean definition','',
  sprintf('%s: %d of %d candidates pass the primary completeness rules. Excluded: %s.',
    main_eligibility$Season,main_eligibility$EligibleSeasons,main_eligibility$Candidates,
    ifelse(nzchar(main_eligibility$Excluded),main_eligibility$Excluded,'none')),'',
  'The primary fixed-hour selection uses the nearest accepted temperature within 15 minutes of a clock hour and excludes explicit special reports. The earlier primary completeness rule requires at least 99% of season hours, 98% of each month, 90% of each month/hour cell, and no missing run longer than six hours. The same rules are checked for both seasons. Failed seasons have no strict primary mean or eligible-only ranking; their available-observation means, coverage and flags are reported separately.','',
  'For all available-observation estimates, the 24 observed clock-hour cell means are weighted equally within each month, and monthly means are weighted by calendar days. All 72 cells in every season contain observations. This preserves the preceding winter estimator but extends its descriptive calculation to flagged seasons. It reweights available observations without filling missing temperatures, and assumes observed days represent missing days within each cell. Winter leap days remain included in means and coverage.','',
  sprintf('Observed hourly coverage ranges from %.2f%% to 100%% for summers and %.2f%% to 100%% for winters. The weakest observed month/hour cell has %.2f%% coverage. Missing observations can change the estimated means and ranks, particularly for flagged or closely spaced seasons.',
    100*min(seasons[Variant=='primary'&Rule=='primary99'&Season=='Summer',Coverage]),
    100*min(seasons[Variant=='primary'&Rule=='primary99'&Season=='Winter',Coverage]),
    100*min(seasons[Variant=='primary'&Rule=='primary99',MinimumMonthHourCoverage])),'',
  'All eligible DJF means and eligibility decisions reproduce the earlier frozen hourly winter analysis to numerical precision. Strict-complete and relaxed-95% completeness rankings are saved, along with all-report and tighter 10-minute hourly-selection sensitivities. Eligible-only top-ten lists are conditional on the seasons admitted under each rule and can omit seasons appearing in the full-period descriptive lists.','',
  'Ranks use unrounded means. Displayed temperatures are rounded to two decimals; any exact tie is ordered by year. All dates follow the 1961 airport relocation. Later instrument/reporting/exposure changes remain limitations: these are descriptive airport rankings, not homogenized citywide climate records or a significance test of close ranks.','',
  'Reproduce with `Rscript hourly-coverage/seasonal_temperature_rankings.R` after hourly selection and winter means. All new means, rankings, coverage, sensitivity tables and provenance stay in Git-ignored local-data/hourly-weather/ghcnh-2026-12-15/season-rankings-v1/. Earlier analyses and snapshots remain unchanged.','',
  'Main files: top_ten_summers_and_winters.csv, all_available_season_rankings.csv, top_ten_primary_eligible_seasons.csv, all_season_rankings.csv, seasonal_hourly_means_and_coverage.csv, eligibility_summary.csv, excluded_seasons.csv, top_ten_sensitivity_rankings.csv, input_manifest.csv and verification.json.'),file.path(out,'REPORT.md'))
jsonlite::write_json(list(input_and_prior_hashes_verified=TRUE,fixed_hour_quality_and_unique_grid_verified=TRUE,
  full_season_and_leap_year_denominators_verified=TRUE,all_prior_djf_means_and_eligibility_reproduced=TRUE,
  summer_and_winter_use_identical_completeness_thresholds=TRUE,ranking_order_and_membership_verified=TRUE,
  ranks_use_unrounded_temperatures=TRUE,no_missing_temperature_filled=TRUE,all_outputs_git_ignored_and_untracked=TRUE,
  code_md5=unname(tools::md5sum(file.path(code,'seasonal_temperature_rankings.R'))),
  input_md5=as.list(setNames(hashes$MD5,hashes$Key))),file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
print(main_eligibility)
print(top[,.(Season,Direction,Rank,SeasonLabel,ObservedBalancedMeanF,Coverage,Eligible)])
