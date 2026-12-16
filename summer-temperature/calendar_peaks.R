# Calendar maxima of average daily highs and lows in the two 30-summer cohorts.
cal_ref <- data.table(RefDate=seq(as.Date('2001-05-01'),as.Date('2001-09-30'),by='day'))
cal_ref[,`:=`(MonthDay=format(RefDate,'%m-%d'),CalendarIndex=.I)]
summer_positions <- which(format(cal_ref$RefDate,'%m') %in% c('06','07','08'))
summer_dates <- cal_ref$RefDate[summer_positions]
stopifnot(identical(summer_positions,32:123))
cal_points <- list();cal_curves <- list();cal_matrices <- list();cal_counts <- list()
for(variant in unique(daily$Variant))for(period in PERIODS) {
  a <- merge(daily[Variant==variant&Year %in% COHORTS[[period]]],cal_ref,by='MonthDay',all.x=TRUE,sort=FALSE)
  setorder(a,CalendarIndex,Year);ny <- uniqueN(a$Year)
  stopifnot(nrow(a)==153L*ny,all(a[,uniqueN(Year),by=CalendarIndex]$V1==ny))
  cal_counts[[length(cal_counts)+1L]] <- data.table(Variant=variant,Period=period,Summers=ny,ValuesPerCalendarDate=ny)
  for(element in ELEMENTS) {
    response <- if(element=='TMIN')'LowF' else 'HighF'
    wide <- dcast(a,CalendarIndex~Year,value.var=response)
    mat <- as.matrix(wide[,setdiff(names(wide),'CalendarIndex'),with=FALSE]);avg <- rowMeans(mat)
    stopifnot(!anyNA(mat),nrow(mat)==153L)
    if(variant=='Primary')cal_matrices[[paste(period,element,sep='_')]] <- mat
    for(width in WINDOWS) {
      cv <- calendar_curve(avg,summer_positions,width)[,1]
      m <- minima(-cv);ties <- which(cv>=max(cv)-1e-10)
      cal_points[[length(cal_points)+1L]] <- data.table(Variant=variant,Period=period,Element=element,
        WindowDays=width,Summers=ny,FirstPeakPosition=m$index,Dates=paste(calendar_label(summer_dates[ties]),collapse='; '),
        TiedDates=length(ties),PeakF=-m$value)
      cal_curves[[length(cal_curves)+1L]] <- data.table(Variant=variant,Period=period,Element=element,
        WindowDays=width,RefDate=summer_dates,CalendarPosition=seq_along(summer_dates),MeanF=cv,Summers=ny)
      if(width>1L)stopifnot(max(abs(cv-as.numeric(stats::filter(avg,rep(1/width,width),sides=2))[summer_positions]))<1e-10)
    }
  }
}
cal_points <- rbindlist(cal_points);cal_curves <- rbindlist(cal_curves)
fwrite(cal_points,file.path(out,'hottest_calendar_dates_all_definitions_sources.csv'))
fwrite(cal_curves,file.path(out,'summer_calendar_mean_curves.csv'))
fwrite(rbindlist(cal_counts),file.path(out,'calendar_cohort_sample_counts.csv'))
cal_shifts <- merge(cal_points[Period==PERIODS[1]],cal_points[Period==PERIODS[2]],
  by=c('Variant','Element','WindowDays'),suffixes=c('Early','Later'))
cal_shifts[,`:=`(ShiftDays=FirstPeakPositionLater-FirstPeakPositionEarly,TemperatureChangeF=PeakFLater-PeakFEarly)]
fwrite(cal_shifts,file.path(out,'hottest_date_changes_source_sensitivities.csv'))
cal_draws <- list();cal_settings <- list()
for(L in c(1L,3L))for(p in seq_along(PERIODS)) {
  B <- if(L==1L)9999L else 4999L;period <- PERIODS[p];seed <- 19621991L+100L*p+L;set.seed(seed)
  cat('Summer peak-date bootstrap:',period,'; block',L,';',B,'draws\n');flush.console()
  ids <- vapply(seq_len(B),function(b)winter_indices(30L,L,sample.int(30L,ceiling(30L/L),replace=TRUE)),integer(30L))
  counts <- vapply(seq_len(B),function(b)tabulate(ids[,b],nbins=30L),integer(30L))
  stopifnot(all(colSums(counts)==30L))
  cal_settings[[length(cal_settings)+1L]] <- data.table(Period=period,BlockLength=L,Replicates=B,Seed=seed)
  fwrite(data.table(Replicate=seq_len(B),as.data.table(t(ids))),file.path(out,paste0('calendar_year_indices_',period,'_L',L,'.csv.gz')))
  for(element in ELEMENTS) {
    mat <- cal_matrices[[paste(period,element,sep='_')]]
    stopifnot(ncol(mat)==30L);means <- mat%*%counts/30
    stopifnot(max(abs(means[,1]-rowMeans(mat[,ids[,1],drop=FALSE])))<1e-10)
    for(width in WINDOWS) {
      m <- minima(-calendar_curve(means,summer_positions,width))
      cal_draws[[length(cal_draws)+1L]] <- data.table(BlockLength=L,Period=period,Element=element,
        WindowDays=width,Replicate=seq_len(B),PeakPosition=m$index,PeakF=-m$value)
    }
  }
  set.seed(seed);stopifnot(identical(ids[,1],winter_indices(30L,L,sample.int(30L,ceiling(30L/L),replace=TRUE))))
}
cal_draws <- rbindlist(cal_draws);fwrite(cal_draws,file.path(out,'bootstrap_calendar_peaks.csv.gz'))
fwrite(rbindlist(cal_settings),file.path(out,'calendar_bootstrap_settings.csv'))
cal_uncertainty <- cal_draws[,.(LowerPosition=unname(quantile(PeakPosition,.025,type=1)),
  UpperPosition=unname(quantile(PeakPosition,.975,type=1))),by=.(BlockLength,Period,Element,WindowDays)]
cal_uncertainty[,`:=`(LowerDate=calendar_label(summer_dates[LowerPosition]),UpperDate=calendar_label(summer_dates[UpperPosition]))]
fwrite(cal_uncertainty,file.path(out,'hottest_calendar_date_uncertainty.csv'))
cal_diff <- merge(cal_draws[Period==PERIODS[1],.(BlockLength,Element,WindowDays,Replicate,EarlyPosition=PeakPosition)],
  cal_draws[Period==PERIODS[2],.(BlockLength,Element,WindowDays,Replicate,LaterPosition=PeakPosition)],
  by=c('BlockLength','Element','WindowDays','Replicate'))
cal_diff[,ShiftDays:=LaterPosition-EarlyPosition]
fwrite(cal_diff,file.path(out,'bootstrap_hottest_date_changes.csv.gz'))
cal_diff_summary <- cal_diff[,.(Replicates=.N,LowerShift=unname(quantile(ShiftDays,.025,type=1)),
  UpperShift=unname(quantile(ShiftDays,.975,type=1))),by=.(BlockLength,Element,WindowDays)]
primary_peaks <- merge(cal_shifts[Variant=='Primary'],cal_diff_summary,by=c('Element','WindowDays'))
fwrite(primary_peaks,file.path(out,'hottest_calendar_date_comparison.csv'))
stopifnot(all(cal_points[Variant=='Primary']$Summers==30L),
  nrow(cal_draws)==(9999L+4999L)*2L*2L*length(WINDOWS),all(is.finite(cal_draws$PeakPosition)))
