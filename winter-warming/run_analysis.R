#!/usr/bin/env Rscript
# Frozen offline execution of docs/WINTER_WARMING_PLAN.md.
for(p in c('MASS','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
if(length(commandArgs(TRUE)))stop('This frozen release accepts no arguments.')
farg <- grep('^--file=',commandArgs(),value=TRUE)
root <- dirname(normalizePath(sub('^--file=','',farg)));repo <- dirname(root)
out <- file.path(root,'results');dir.create(out,showWarnings=FALSE)
manifest <- read.csv(file.path(root,'data/source_manifest.csv'))
paths <- file.path(repo,manifest$Path)
if(any(!file.exists(paths))||any(unname(tools::md5sum(paths))!=manifest$MD5))
  stop('Frozen source hash mismatch or missing input. Preserve this release and refresh separately.')
source(file.path(root,'statistics.R'))
source(file.path(root,'prepare_data.R'))
test_statistics()
winter <- prepare_data(repo,out)
cat('Coverage checks passed. Eligible seasons by source:\n')
print(aggregate(as.integer(Eligible)~Season+Source,winter,sum))
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
METRICS <- c('MeanTemp','MeanTMIN','MeanTMAX','FreezingDays','ColdHighs','NightMinusDay')
results <- list(); predictions <- list(); model_info <- list()
fit_all <- function(a,season,source,period,minimum) {
  a <- a[a$Eligible&a$EndingYear>=minimum,]
  if(period=='FullNoStraddle')a <- a[!a$Straddles1961Move,]
  a <- a[order(a$EndingYear),]
  if(nrow(a)<20)stop('Too few eligible winters: ',paste(season,source,period))
  for(metric in METRICS) {
    y <- if(metric=='NightMinusDay')a$MeanTMIN-a$MeanTMAX else a[[metric]]
    temp <- metric %in% c('MeanTemp','MeanTMIN','MeanTMAX','NightMinusDay')
    f <- if(temp)fit_temperature(a$EndingYear,y) else
      fit_count(a$EndingYear,y,a$ExpectedDays,if(season=='DJF')90 else 151)
    meta <- data.frame(Season=season,Source=source,Period=period,Measure=metric)
    model_info[[length(model_info)+1L]] <<- data.frame(meta,Model=f$model,Theta=f$theta,
      Warnings=if(is.null(f$warnings))'' else f$warnings)
    for(lag in c(1L,4L,8L)) {
      s <- summarize_fit(f,lag)
      results[[length(results)+1L]] <<- cbind(meta,Lag=lag,s$row)
      if(lag==4)predictions[[length(predictions)+1L]] <<- cbind(meta,s$curve)
    }
  }
}
for(season in c('DJF','NovMar')) {
  qw <- subset(winter,Season==season&Source=='ProviderRounded'&Eligible)$EndingYear
  for(src in c('Primary','ProviderRounded','ProviderExact','PrimaryMatchedQC')) {
    a <- subset(winter,Season==season&Source==if(src=='PrimaryMatchedQC')'Primary' else src)
    if(src=='PrimaryMatchedQC')a <- a[a$EndingYear %in% qw,]
    for(period in c('Full','PostMove','Recent')) {
      start <- switch(period,Full=1941L,PostMove=1962L,Recent=1997L)
      fit_all(a,season,src,period,start)
    }
    if(season=='NovMar')fit_all(a,season,src,'FullNoStraddle',1941L)
  }
}
trends <- do.call(rbind,results);curves <- do.call(rbind,predictions)
# The primary test is MeanTemp; five supporting tests share one Holm family.
for(lag in c(1,4,8)) {
  i <- with(trends,Season=='DJF'&Source=='Primary'&Period=='PostMove'&Lag==lag&Measure!='MeanTemp')
  stopifnot(sum(i)==5);trends$HolmP[i] <- p.adjust(trends$P[i],method='holm')
}
# Same X and winters imply the midpoint slope equals the mean of extrema slopes.
for(season in c('DJF','NovMar'))for(src in unique(trends$Source))for(period in c('Full','PostMove','Recent')) {
  a <- subset(trends,Season==season&Source==src&Period==period&Lag==4)
  est <- setNames(a$Estimate,a$Measure)
  stopifnot(abs(est['MeanTemp']-(est['MeanTMIN']+est['MeanTMAX'])/2)<1e-10,
    abs(est['NightMinusDay']-(est['MeanTMIN']-est['MeanTMAX']))<1e-10)
}
write.csv(trends,file.path(out,'trend_estimates.csv'),row.names=FALSE)
write.csv(curves,file.path(out,'fitted_means.csv'),row.names=FALSE)
write.csv(do.call(rbind,model_info),file.path(out,'model_diagnostics.csv'),row.names=FALSE)
period_means <- list()
for(season in c('DJF','NovMar'))for(src in c('Primary','ProviderRounded','ProviderExact','PrimaryMatchedQC')) {
  qyears <- subset(winter,Season==season&Source=='ProviderRounded'&Eligible)$EndingYear
  a <- subset(winter,Season==season&Source==if(src=='PrimaryMatchedQC')'Primary' else src)
  if(src=='PrimaryMatchedQC')a <- a[a$EndingYear %in% qyears,]
  for(range in list(c(1962L,1991L),c(1997L,2026L))) {
    z <- subset(a,Eligible&EndingYear>=range[1]&EndingYear<=range[2])
    period_means[[length(period_means)+1L]] <- data.frame(Season=season,Source=src,
      Period=paste(range,collapse='-'),CandidateWinters=30L,EligibleWinters=nrow(z),
      MeanTemp=mean(z$MeanTemp),MeanTMIN=mean(z$MeanTMIN),MeanTMAX=mean(z$MeanTMAX),
      FreezingDays=mean(z$FreezingDays),ColdHighs=mean(z$ColdHighs))
  }
}
means <- do.call(rbind,period_means)
write.csv(means,file.path(out,'period_means.csv'),row.names=FALSE)
# Export the relevant station history without implying undocumented continuity.
meta <- jsonlite::fromJSON(file.path(repo,'extension-2026/data/HOMR_USW00093805_elements.json'),simplifyVector=FALSE)$stationCollection$stations[[1]]
relocations <- do.call(rbind,lapply(meta$relocations,function(v)data.frame(Date=substr(v$date,1,10),Event=v$relocation)))
write.csv(relocations,file.path(out,'station_relocations.csv'),row.names=FALSE)
history <- Filter(function(v)v$element=='TEMP',meta$elements)
history <- do.call(rbind,lapply(history,function(v)data.frame(Begin=v$date$beginDate,End=v$date$endDate,
  ObservationTime=v$observationTime,Equipment=v$equipment$equipment,Reporting=v$reportingMethod)))
write.csv(history,file.path(out,'temperature_history.csv'),row.names=FALSE)
jsonlite::write_json(meta,file.path(out,'station_metadata_extract.json'),pretty=TRUE,auto_unbox=TRUE)
source(file.path(root,'render_report.R'))
jsonlite::write_json(list(source_release='2026-10-22',last_observed='2026-10-18',
  last_winter='2025-26',primary_season='DJF',primary_ending_years=1962:2026,
  primary_test='Mean midpoint temperature slope, continuity source, post-move era, lag-4 HAC',
  sources=as.list(setNames(manifest$MD5,manifest$Path)),
  plan_deviations='None in primary analysis; neighboring stations not screened because conclusions are explicitly airport-based.',
  intervals='Temperature: t(n-2), HAC n/(n-2); NB2: normal, joint-score HAC n/(n-3).',
  primary_sources_preserved=TRUE),file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
cat('\nPrimary DJF post-move estimates:\n')
print(subset(trends,Season=='DJF'&Source=='Primary'&Period=='PostMove'&Lag==4)[,
  c('Measure','N','Estimate','Lower','Upper','P','HolmP')],row.names=FALSE)
cat('\nPrimary DJF period means:\n');print(subset(means,Season=='DJF'&Source=='Primary'),row.names=FALSE)
