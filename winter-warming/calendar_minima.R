#!/usr/bin/env Rscript
# Calendar dates of the coldest average low/high in two user-selected winter cohorts.
for(p in c('data.table','jsonlite','ggplot2'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
if(length(commandArgs(TRUE)))stop('This frozen analysis accepts no arguments.')
out <- file.path(repo,'local-data','temperature-calendar-minima','winter-periods-v1')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
prior_manifest <- fread(file.path(code,'data','source_manifest.csv'))
paths <- file.path(repo,prior_manifest$Path)
stopifnot(all(file.exists(paths)),all(unname(tools::md5sum(paths))==prior_manifest$MD5))
inputs <- c(primary=file.path(repo,'extension-2026/data/airport_daily_analysis.csv'),
  raw=file.path(repo,'extension-2026/data/USW00093805.dly'),
  previous_winters=file.path(code,'results/winter_summary_coverage.csv'),
  previous_source_manifest=file.path(code,'data/source_manifest.csv'),
  design=file.path(code,'CALENDAR_MINIMA_DESIGN.md'))
hashes <- data.frame(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
manifest <- file.path(out,'input_manifest.csv')
if(file.exists(manifest)) {
  old <- read.csv(manifest);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else write.csv(hashes,manifest,row.names=FALSE)
source(file.path(code,'calendar_minimum_methods.R'));test_calendar_methods()
PERIODS <- c('1962-1991','1997-2026')
COHORTS <- list(`1962-1991`=1962:1991,`1997-2026`=1997:2026)
d <- fread(inputs[['primary']],colClasses=list(character='DATE'));d[,DATE:=as.Date(DATE)]
stopifnot(!anyDuplicated(d$DATE),all(is.finite(d$TMIN)&is.finite(d$TMAX)),all(d$TMIN<=d$TMAX))
d[,`:=`(Year=as.integer(format(DATE,'%Y')),Month=as.integer(format(DATE,'%m')),MonthDay=format(DATE,'%m-%d'))]
d[,WinterYear:=Year+as.integer(Month>=11)]
d <- d[Month %in% c(11:12,1:3)&WinterYear %in% unlist(COHORTS)]
d[,Period:=fifelse(WinterYear<=1991,PERIODS[1],PERIODS[2])]
lines <- readLines(inputs[['raw']]);lines <- lines[substr(lines,18,21) %in% c('TMIN','TMAX')]
raw <- rbindlist(lapply(lines,function(s) {
  first <- as.Date(paste0(substr(s,12,15),'-',substr(s,16,17),'-01'))
  nd <- as.integer(seq(first,by='month',length.out=2)[2]-first);pos <- 22L+8L*(seq_len(nd)-1L)
  value <- as.integer(substring(s,pos,pos+4L));q <- substring(s,pos+6L,pos+6L)
  data.table(DATE=first+seq_len(nd)-1L,Element=substr(s,18,21),TenthsC=value,
    QFlag=q,MFlag=substring(s,pos+5L,pos+5L),SFlag=substring(s,pos+7L,pos+7L),Valid=value!=-9999L&q==' ')
}))
stopifnot(!anyDuplicated(raw[,.(DATE,Element)]))
raw[,ExactF:=fifelse(Valid,TenthsC*.18+32,NA_real_)];raw[,RoundedF:=floor(ExactF+.5)]
for(element in c('TMIN','TMAX')) {
  r <- raw[Element==element];setnames(r,setdiff(names(r),c('DATE','Element')),paste0(element,'_',setdiff(names(r),c('DATE','Element'))))
  r[,Element:=NULL];d <- merge(d,r,by='DATE',all.x=TRUE,sort=TRUE)
}
coverage <- d[,.(Days=.N,ExpectedDays=as.integer(as.Date(paste0(unique(WinterYear),'-04-01'))-
  as.Date(paste0(unique(WinterYear)-1,'-11-01'))),FirstDate=min(DATE),LastDate=max(DATE),
  PrimaryComplete=all(is.finite(TMIN)&is.finite(TMAX)),
  ProviderComplete=all(TMIN_Valid&TMAX_Valid)),by=.(Period,WinterYear)]
stopifnot(all(coverage$Days==coverage$ExpectedDays),all(coverage$PrimaryComplete),
  all(coverage[,uniqueN(WinterYear),by=Period]$V1==30L))
fwrite(coverage,file.path(out,'padded_winter_coverage.csv'))
fwrite(d,file.path(out,'daily_source_calendar_audit.csv'))
# Reproduce original DJF means with leap days still present.
check <- d[Month %in% c(12,1,2),.(MeanTMIN=mean(TMIN),MeanTMAX=mean(TMAX)),by=.(EndingYear=WinterYear)]
prior <- fread(inputs[['previous_winters']])[Source=='Primary'&Season=='DJF'&EndingYear %in% unlist(COHORTS)]
check <- merge(check,prior,by='EndingYear')
stopifnot(nrow(check)==60L,max(abs(check$MeanTMIN.x-check$MeanTMIN.y))<1e-10,
  max(abs(check$MeanTMAX.x-check$MeanTMAX.y))<1e-10)

ref <- data.table(RefDate=seq(as.Date('2000-11-01'),as.Date('2001-03-31'),by='day'))
ref[,`:=`(CalendarIndex=.I,MonthDay=format(RefDate,'%m-%d'))]
positions <- which(format(ref$RefDate,'%m') %in% c('12','01','02'))
target_dates <- ref$RefDate[positions]
stopifnot(length(positions)==90L,identical(positions,31:120))
variants <- c('Primary','PrimaryMatchedQC','ProviderRounded','ProviderExact')
curves <- list();points <- list();leap <- list();matrices <- list();outside <- list()
for(variant in variants)for(period in PERIODS) {
  years <- coverage[Period==period&(if(variant=='Primary')PrimaryComplete else ProviderComplete)]$WinterYear
  a <- copy(d[Period==period&WinterYear %in% years])
  if(variant %in% c('ProviderRounded','ProviderExact'))for(element in c('TMIN','TMAX'))
    a[,(element):=get(paste0(element,if(variant=='ProviderRounded')'_RoundedF' else '_ExactF'))]
  stopifnot(all(is.finite(a$TMIN)&is.finite(a$TMAX)),all(a$TMIN<=a$TMAX))
  leap[[paste(variant,period)]] <- a[MonthDay=='02-29',.(Variant=variant,Period,WinterYear,DATE,TMIN,TMAX)]
  a <- merge(a[MonthDay!='02-29'],ref,by='MonthDay',all.x=TRUE,sort=FALSE)
  setorder(a,CalendarIndex,WinterYear)
  stopifnot(nrow(a)==151L*length(years),all(a[,uniqueN(WinterYear),by=CalendarIndex]$V1==length(years)))
  for(element in c('TMIN','TMAX')) {
    wide <- dcast(a,CalendarIndex~WinterYear,value.var=element)
    mat <- as.matrix(wide[,setdiff(names(wide),'CalendarIndex'),with=FALSE])
    stopifnot(nrow(mat)==151L,ncol(mat)==length(years),!anyNA(mat))
    avg <- rowMeans(mat)
    if(variant=='Primary')matrices[[paste(period,element,sep='_')]] <- mat
    outside[[length(outside)+1L]] <- data.table(Variant=variant,Period=period,Element=element,
      ExtendedWindowRawMinimumOutsideDJF=min(avg)<min(avg[positions])-1e-10)
    for(width in WINDOWS) {
      cv <- calendar_curve(avg,positions,width)[,1]
      m <- minima(cv);ties <- which(cv<=min(cv)+1e-10)
      points[[length(points)+1L]] <- data.table(Variant=variant,Period=period,Element=element,
        WindowDays=width,Method=WINDOW_LABEL[as.character(width)],Winters=length(years),
        FirstMinimumPosition=m$index,MinimumDate=calendar_label(target_dates[m$index]),
        AllTiedDates=paste(calendar_label(target_dates[ties]),collapse='; '),TiedDates=length(ties),MinimumF=m$value)
      curves[[length(curves)+1L]] <- data.table(Variant=variant,Period=period,Element=element,
        WindowDays=width,RefDate=target_dates,CalendarPosition=seq_along(target_dates),
        MeanF=cv,Winters=length(years))
      # Independent reference smoother agrees with the cumulative-sum implementation.
      if(width>1L)stopifnot(max(abs(cv-as.numeric(stats::filter(avg,rep(1/width,width),sides=2))[positions]))<1e-10)
    }
  }
}
points <- rbindlist(points);curves <- rbindlist(curves);outside <- rbindlist(outside)
fwrite(points,file.path(out,'minimum_dates_all_definitions_sources.csv'))
fwrite(curves,file.path(out,'calendar_day_mean_curves.csv'))
fwrite(rbindlist(leap),file.path(out,'leap_day_observations.csv'))
fwrite(outside,file.path(out,'extended_window_minimum_check.csv'))
shifts <- merge(points[Period==PERIODS[1]],points[Period==PERIODS[2]],
  by=c('Variant','Element','WindowDays','Method'),suffixes=c('Early','Later'))
shifts[,`:=`(ShiftDays=FirstMinimumPositionLater-FirstMinimumPositionEarly,
  TemperatureChangeF=MinimumFLater-MinimumFEarly)]
fwrite(shifts,file.path(out,'date_changes_all_definitions_sources.csv'))

settings <- data.table(BlockLength=c(1L,3L),Replicates=c(9999L,4999L))
draws <- list();seed_table <- list()
for(s in seq_len(nrow(settings)))for(p in seq_along(PERIODS)) {
  period <- PERIODS[p];L <- settings$BlockLength[s];B <- settings$Replicates[s]
  seed <- 19621991L+100L*p+L;set.seed(seed)
  cat('Resampling',period,':',B,'draws, winter block length',L,'\n');flush.console()
  ids <- vapply(seq_len(B),function(b)winter_indices(30L,L,sample.int(30L,ceiling(30L/L),replace=TRUE)),integer(30L))
  counts <- vapply(seq_len(B),function(b)tabulate(ids[,b],nbins=30L),integer(30L))
  stopifnot(all(colSums(counts)==30L))
  set.seed(seed)
  stopifnot(identical(ids[,1],winter_indices(30L,L,sample.int(30L,ceiling(30L/L),replace=TRUE))))
  seed_table[[length(seed_table)+1L]] <- data.table(Period=period,BlockLength=L,Replicates=B,Seed=seed)
  fwrite(data.table(Replicate=seq_len(B),as.data.table(t(ids))),
    file.path(out,paste0('winter_draw_indices_',period,'_L',L,'.csv.gz')))
  for(element in c('TMIN','TMAX')) {
    mat <- matrices[[paste(period,element,sep='_')]]
    stopifnot(ncol(mat)==30L)
    means <- mat%*%counts/30
    stopifnot(max(abs(means[,1]-rowMeans(mat[,ids[,1],drop=FALSE])))<1e-10)
    for(width in WINDOWS) {
      m <- minima(calendar_curve(means,positions,width))
      draws[[length(draws)+1L]] <- data.table(BlockLength=L,Period=period,Element=element,
        WindowDays=width,Replicate=seq_len(B),MinimumPosition=m$index,MinimumF=m$value)
    }
  }
}
draws <- rbindlist(draws);fwrite(draws,file.path(out,'bootstrap_minimum_dates.csv.gz'))
fwrite(rbindlist(seed_table),file.path(out,'bootstrap_settings.csv'))
date_uncertainty <- draws[,.(Replicates=.N,LowerPosition=unname(quantile(MinimumPosition,.025,type=1)),
  UpperPosition=unname(quantile(MinimumPosition,.975,type=1))),by=.(BlockLength,Period,Element,WindowDays)]
date_uncertainty[,`:=`(LowerDate=calendar_label(target_dates[LowerPosition]),UpperDate=calendar_label(target_dates[UpperPosition]))]
fwrite(date_uncertainty,file.path(out,'minimum_date_uncertainty.csv'))
changes <- merge(draws[Period==PERIODS[1],.(BlockLength,Element,WindowDays,Replicate,EarlyPosition=MinimumPosition)],
  draws[Period==PERIODS[2],.(BlockLength,Element,WindowDays,Replicate,LaterPosition=MinimumPosition)],
  by=c('BlockLength','Element','WindowDays','Replicate'))
changes[,ShiftDays:=LaterPosition-EarlyPosition]
fwrite(changes,file.path(out,'bootstrap_date_changes.csv.gz'))
change_uncertainty <- changes[,.(Replicates=.N,LowerShift=unname(quantile(ShiftDays,.025,type=1)),
  UpperShift=unname(quantile(ShiftDays,.975,type=1))),by=.(BlockLength,Element,WindowDays)]
primary_changes <- merge(shifts[Variant=='Primary'],change_uncertainty,by=c('Element','WindowDays'))
fwrite(primary_changes,file.path(out,'primary_date_changes_with_uncertainty.csv'))
fwrite(primary_changes[WindowDays %in% c(1L,31L)&BlockLength==1L],file.path(out,'main_calendar_minimum_comparison.csv'))
fwrite(change_uncertainty,file.path(out,'date_change_uncertainty_all_windows.csv'))

stopifnot(all(points[Variant=='Primary']$Winters==30L),
  all(primary_changes$ShiftDays==primary_changes$FirstMinimumPositionLater-primary_changes$FirstMinimumPositionEarly),
  nrow(draws)==sum(settings$Replicates)*2L*2L*length(WINDOWS),
  all(is.finite(draws$MinimumPosition)),!any(outside[Variant=='Primary']$ExtendedWindowRawMinimumOutsideDJF))
verification <- list(frozen_source_hashes_verified=TRUE,user_selected_winter_cohorts_verified=TRUE,
  paired_complete_padded_winters_verified=TRUE,previous_60_DJF_means_reproduced=TRUE,
  common_calendar_counts_verified=TRUE,leap_days_saved_separately=TRUE,
  cumulative_and_independent_smoothers_agree=TRUE,year_boundary_sign_and_ties_tested=TRUE,
  shared_extrema_and_calendar_day_resampling_verified=TRUE,seeded_first_draw_reproduced=TRUE,
  bootstrap_matrix_means_independently_checked=TRUE,all_requested_draws_returned=TRUE,
  provider_QC_and_rounding_sensitivities_saved=TRUE,all_outputs_Git_ignored_and_untracked=TRUE)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(source_release='2026-10-22',periods=COHORTS,primary_smoother_days=31L,
  minima_search='December 1-February 28; calendar means exclude February 29',
  uncertainty='whole-winter bootstrap; independent winters and 3-winter circular sensitivity; empirical type-1 date bounds',
  input_md5=as.list(setNames(hashes$MD5,hashes$Key)),
  code_md5=as.list(tools::md5sum(file.path(code,c('calendar_minima.R','calendar_minimum_methods.R','render_calendar_minima.R'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
source(file.path(code,'render_calendar_minima.R'))
cat('\nPrimary raw and smoothed date changes:\n')
print(primary_changes[WindowDays %in% c(1L,31L)&BlockLength==1L,
  .(Element,WindowDays,AllTiedDatesEarly,AllTiedDatesLater,ShiftDays,LowerShift,UpperShift,MinimumFEarly,MinimumFLater)])
