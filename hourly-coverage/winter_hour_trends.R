#!/usr/bin/env Rscript
# Compare winter warming at 24 fixed clock hours on identical winter sets.
for(p in c('data.table','jsonlite','ggplot2'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
if(length(commandArgs(TRUE)))stop('This fixed release accepts no arguments.')
root <- file.path(repo,'local-data','hourly-weather','ghcnh-2026-12-15')
prior <- file.path(root,'winter-means-v1');out <- file.path(root,'winter-hour-trends-v1')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
old_inputs <- fread(file.path(prior,'input_manifest.csv'))
stopifnot(all(file.exists(old_inputs$Path)),all(unname(tools::md5sum(old_inputs$Path))==old_inputs$MD5),
  all(unlist(jsonlite::fromJSON(file.path(prior,'verification.json')))))
inputs <- c(cells=file.path(prior,'observed_month_hour_cell_means.csv'),
  winters=file.path(prior,'winter_means_coverage.csv'),
  prior_trends=file.path(prior,'trend_estimates.csv'),
  prior_inputs=file.path(prior,'input_manifest.csv'),
  prior_verification=file.path(prior,'verification.json'),
  statistics=file.path(repo,'winter-warming','statistics.R'),
  design=file.path(code,'WINTER_HOUR_TRENDS_DESIGN.md'))
stopifnot(all(file.exists(inputs)))
hashes <- data.frame(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
manifest <- file.path(out,'input_manifest.csv')
if(file.exists(manifest)) {
  old <- read.csv(manifest)
  stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else write.csv(hashes,manifest,row.names=FALSE)
source(inputs[['statistics']]);test_statistics()
cells <- fread(inputs[['cells']]);winters <- fread(inputs[['winters']])
stopifnot(!anyDuplicated(cells[,.(Variant,Season,EndingYear,Month,Hour)]),
  !anyDuplicated(winters[,.(Variant,Rule,Season,EndingYear)]))
hm <- cells[,.(ObservedHourMeanF=weighted.mean(MeanC,ExpectedDays)*1.8+32,
  ExpectedDays=sum(ExpectedDays),Months=.N),by=.(Variant,Season,EndingYear,Hour)]
stopifnot(all(hm$Months==ifelse(hm$Season=='DJF',3L,5L)))
hour_winters <- merge(winters[,.(Variant,Rule,Season,EndingYear,Winter,Eligible,
  ExclusionReasons,ExpectedDays,MeanHourlyF,NightBlockF,DayBlockF)],hm,
  by=c('Variant','Season','EndingYear'),allow.cartesian=TRUE)
stopifnot(nrow(hour_winters)==nrow(winters)*24L,
  all(hour_winters$ExpectedDays.x==hour_winters$ExpectedDays.y))
hour_winters[,MeanF:=fifelse(Eligible,ObservedHourMeanF,NA_real_)]
hour_winters[,c('ObservedHourMeanF','ExpectedDays.y','Months'):=NULL]
setnames(hour_winters,'ExpectedDays.x','ExpectedDays')
setorder(hour_winters,Variant,Rule,Season,EndingYear,Hour)
identities <- hour_winters[Eligible==TRUE,.(Hours=.N,All=mean(MeanF)-unique(MeanHourlyF),
  Night=mean(MeanF[Hour %in% c(0:5,18:23)])-unique(NightBlockF),
  Day=mean(MeanF[Hour %in% 6:17])-unique(DayBlockF)),by=.(Variant,Rule,Season,EndingYear)]
stopifnot(all(identities$Hours==24L),max(abs(as.matrix(identities[,.(All,Night,Day)])))<1e-9,
  all(is.na(hour_winters[Eligible==FALSE]$MeanF)))
fwrite(hour_winters,file.path(out,'winter_hour_means.csv'),na='')

trends <- hour_winters[Eligible==TRUE,{
  z <- .SD[order(EndingYear)];stopifnot(nrow(z)>=20L,all(is.finite(z$MeanF)))
  f <- fit_temperature(z$EndingYear,z$MeanF)
  rbindlist(lapply(c(1L,4L,8L),function(lag) {
    r <- as.data.table(summarize_fit(f,lag)$row)
    r[,`:=`(Lag=lag,BonferroniLower=Estimate-qt(1-.05/(2*24),N-2)*SlopeSE,
      BonferroniUpper=Estimate+qt(1-.05/(2*24),N-2)*SlopeSE)]
    r
  }))
},by=.(Variant,Rule,Season,Hour)]
trends[,`:=`(Rank=rank(-Estimate,ties.method='min'),HolmP=p.adjust(P,'holm')),
  by=.(Variant,Rule,Season,Lag)]
setorder(trends,Variant,Rule,Season,Lag,Hour)
fwrite(trends,file.path(out,'hourly_trend_estimates.csv'))
# Mean of hour-specific OLS slopes must reproduce the all-hour OLS slope.
old_trends <- fread(inputs[['prior_trends']])[
  Measure=='MeanHourlyF'&Comparison=='OwnEligible',.(Variant,Rule,Season,Lag,AllHourSlope=Estimate)]
slopes <- trends[,.(MeanSlope=mean(Estimate)),by=.(Variant,Rule,Season,Lag)]
slopes <- merge(slopes,old_trends,by=c('Variant','Rule','Season','Lag'))
stopifnot(nrow(slopes)==nrow(old_trends),max(abs(slopes$MeanSlope-slopes$AllHourSlope))<1e-10)

main <- trends[Variant=='primary'&Rule=='primary99'&Season=='DJF'&Lag==4]
wide <- dcast(hour_winters[Variant=='primary'&Rule=='primary99'&Season=='DJF'&Eligible==TRUE],
  EndingYear~Hour,value.var='MeanF')
setorder(wide,EndingYear)
stopifnot(nrow(wide)==unique(main$N),ncol(wide)==25L,!anyNA(wide))
pairs <- combn(0:23,2,simplify=FALSE)
contrasts <- rbindlist(lapply(pairs,function(pair) {
  f <- fit_temperature(wide$EndingYear,wide[[as.character(pair[1])]]-wide[[as.character(pair[2])]])
  r <- as.data.table(summarize_fit(f,4L)$row)
  r[,`:=`(Hour1=pair[1],Hour2=pair[2],
    BonferroniLower=Estimate-qt(1-.05/(2*276),N-2)*SlopeSE,
    BonferroniUpper=Estimate+qt(1-.05/(2*276),N-2)*SlopeSE)]
  expected <- main[Hour==pair[1]]$Estimate-main[Hour==pair[2]]$Estimate
  stopifnot(abs(r$Estimate-expected)<1e-10)
  r
}))
contrasts[,HolmP:=p.adjust(P,'holm')]
stopifnot(nrow(contrasts)==276L,all(contrasts$HolmP>=contrasts$P-1e-12))
fwrite(contrasts,file.path(out,'all_276_hour_pair_contrasts.csv'))
ranked <- copy(main);setorder(ranked,-Estimate,Hour)
fwrite(ranked,file.path(out,'primary_djf_ranked_hours.csv'))
leaders <- trends[Lag==4][order(Variant,Rule,Season,-Estimate),
  .(Winters=unique(N),FirstYear=unique(FirstYear),LastYear=unique(LastYear),
    FastestHour=Hour[1],FastestSlope=Estimate[1],SlowestHour=tail(Hour,1),
    SlowestSlope=tail(Estimate,1)),by=.(Variant,Rule,Season)]
fwrite(leaders,file.path(out,'sensitivity_leaders.csv'))
verification <- list(prior_inputs_and_verification_checked=TRUE,input_hashes_frozen=TRUE,
  identical_winter_sets_for_all_hours=TRUE,calendar_month_weights_verified=TRUE,
  all_hour_night_day_mean_identities_verified=TRUE,excluded_winter_means_missing=TRUE,
  average_slope_matches_previous_analysis=TRUE,paired_slopes_equal_hour_slope_differences=TRUE,
  all_276_pairs_in_adjustment_family=TRUE,actual_calendar_year_covariance_verified=TRUE,
  outputs_Git_ignored_and_untracked=TRUE)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(input_md5=as.list(setNames(hashes$MD5,hashes$Key)),
  main='Winter DJF; primary99; fixed EST; same winters for every hour; lag-four HAC',
  pairwise_family='All 276 primary DJF hour pairs; two-sided Holm p-values and Bonferroni intervals',
  code_md5=as.list(tools::md5sum(file.path(code,c('winter_hour_trends.R','render_winter_hour_trends.R'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
source(file.path(code,'render_winter_hour_trends.R'))
cat('\nPrimary ranked hours:\n');print(ranked[,.(Hour,Rank,N,Estimate,Lower,Upper)])
cat('\nSensitivity leaders:\n');print(leaders)
cat('\nHour pairs with Holm p < .05:',sum(contrasts$HolmP<.05),'of 276\n')
