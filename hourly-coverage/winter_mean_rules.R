# Fixed completeness rules and estimators for selected-hour winter temperatures.
WINTER_RULES <- data.table::data.table(Rule=c('primary99','strict100','relaxed95'),
  WinterPct=c(99L,100L,95L),MonthPct=c(98L,100L,90L),
  MonthHourPct=c(90L,100L,80L),MaxGap=c(6L,0L,24L))
NIGHT_HOURS <- c(0:5,18:23)
max_missing_run <- function(selected) {
  r <- rle(!selected)
  max(c(0L,r$lengths[r$values]))
}
balanced_means <- function(cells) {
  month <- cells[,.(Days=unique(ExpectedDays),
    AllC=mean(MeanC),NightC=mean(MeanC[Hour %in% NIGHT_HOURS]),
    DayC=mean(MeanC[!Hour %in% NIGHT_HOURS])),by=Month]
  stopifnot(nrow(month)==data.table::uniqueN(cells$Month))
  ans <- c(AllC=weighted.mean(month$AllC,month$Days),
    NightC=weighted.mean(month$NightC,month$Days),DayC=weighted.mean(month$DayC,month$Days))
  if(all(is.finite(ans)))stopifnot(abs(ans['AllC']-(ans['NightC']+ans['DayC'])/2)<1e-10)
  ans
}
summarize_winter <- function(a,ending_year,season,variant,rules=WINTER_RULES) {
  # Input is the complete target-hour grid for one winter, including missing rows.
  data.table::setorder(a,TargetEpoch)
  first <- as.Date(sprintf('%d-%s',ending_year-1,if(season=='DJF')'12-01' else '11-01'))
  last <- as.Date(sprintf('%d-%s',ending_year,if(season=='DJF')'03-01' else '04-01'))-1L
  n_days <- as.integer(last-first)+1L
  stopifnot(nrow(a)==n_days*24L,!anyDuplicated(a$TargetEpoch),
    all(diff(a$TargetEpoch)==3600),!anyNA(a$Selected),
    identical(is.finite(a$TemperatureC),a$Selected))
  cells <- a[,.(ExpectedDays=.N,SelectedHours=sum(Selected),
    MeanC=if(any(Selected))mean(TemperatureC[Selected]) else NA_real_),by=.(Month,Hour)]
  stopifnot(nrow(cells)==if(season=='DJF')72L else 120L,
    all(cells[,data.table::uniqueN(ExpectedDays),by=Month]$V1==1L),
    all(cells[,data.table::uniqueN(Hour),by=Month]$V1==24L))
  cells[,`:=`(Coverage=SelectedHours/ExpectedDays,MeanF=MeanC*1.8+32,
    EndingYear=ending_year,Season=season,Variant=variant)]
  months <- a[,.(ExpectedHours=.N,SelectedHours=sum(Selected)),by=Month]
  selected <- sum(a$Selected);expected <- nrow(a);gap <- max_missing_run(a$Selected)
  raw_c <- if(any(a$Selected))mean(a$TemperatureC[a$Selected]) else NA_real_
  balanced <- balanced_means(cells)
  if(selected==expected)stopifnot(abs(balanced['AllC']-raw_c)<1e-10)
  rows <- lapply(seq_len(nrow(rules)),function(i) {
    r <- rules[i]
    pass <- c(winter=100L*selected>=r$WinterPct*expected,
      month=all(100L*months$SelectedHours>=r$MonthPct*months$ExpectedHours),
      month_hour=all(100L*cells$SelectedHours>=r$MonthHourPct*cells$ExpectedDays),
      missing_run=gap<=r$MaxGap)
    ok <- all(pass)
    data.table::data.table(Variant=variant,Rule=r$Rule,Season=season,
      EndingYear=ending_year,Winter=paste0(ending_year-1,'-',substr(ending_year,3,4)),
      StartDate=as.character(first),EndDate=as.character(last),ExpectedDays=n_days,
      ExpectedHours=expected,SelectedHours=selected,Coverage=selected/expected,
      MinimumMonthCoverage=min(months$SelectedHours/months$ExpectedHours),
      MinimumMonthHourCoverage=min(cells$Coverage),MaximumMissingRun=gap,
      Eligible=ok,ExclusionReasons=paste(names(pass)[!pass],collapse=';'),
      MeanHourlyC=if(ok)unname(balanced['AllC']) else NA_real_,
      MeanHourlyF=if(ok)unname(balanced['AllC']*1.8+32) else NA_real_,
      NightBlockF=if(ok)unname(balanced['NightC']*1.8+32) else NA_real_,
      DayBlockF=if(ok)unname(balanced['DayC']*1.8+32) else NA_real_,
      NightMinusDayF=if(ok)unname((balanced['NightC']-balanced['DayC'])*1.8) else NA_real_,
      AvailableHourMeanF=if(ok)raw_c*1.8+32 else NA_real_,
      BalancedMinusAvailableF=if(ok)unname((balanced['AllC']-raw_c)*1.8) else NA_real_)
  })
  list(winters=data.table::rbindlist(rows),cells=cells)
}
test_winter_means <- function() {
  # Synthetic winter with known monthly/diurnal values and unequal month lengths.
  times <- seq(as.POSIXct('2000-12-01 05:00:00',tz='UTC'),
    as.POSIXct('2001-03-01 04:00:00',tz='UTC'),by='hour')
  x <- data.table::data.table(TargetEpoch=as.numeric(times),
    Month=as.integer(format(times-18000,'%m',tz='UTC')),
    Hour=as.integer(format(times-18000,'%H',tz='UTC')),Selected=TRUE)
  x[,TemperatureC:=Month/3+Hour/2]
  full <- summarize_winter(data.table::copy(x),2001,'DJF','synthetic')
  stopifnot(all(full$winters$Eligible),all(full$winters$ExpectedHours==2160L),
    abs(full$winters$MeanHourlyC[1]-mean(x$TemperatureC))<1e-10)
  # Four missing observations concentrated in one clock cell: season and month
  # pass, but 27/31 days in that cell fail the 90% safeguard.
  y <- data.table::copy(x);ids <- which(y$Month==12&y$Hour==0)[1:4]
  y[ids,`:=`(Selected=FALSE,TemperatureC=NA_real_)]
  a <- summarize_winter(y,2001,'DJF','synthetic')
  p <- a$winters[Rule=='primary99']
  stopifnot(!p$Eligible,p$ExclusionReasons=='month_hour')
  # Conditional cell values are constant in this example; balancing recovers
  # the known complete target while the available-hour mean can shift.
  b <- balanced_means(a$cells)
  stopifnot(abs(b['AllC']-mean(x$TemperatureC))<1e-10,
    abs(mean(y$TemperatureC,na.rm=TRUE)-mean(x$TemperatureC))>1e-5)
  y <- data.table::copy(x);y[ids[1:3],`:=`(Selected=FALSE,TemperatureC=NA_real_)]
  stopifnot(summarize_winter(y,2001,'DJF','synthetic')$winters[Rule=='primary99']$Eligible)
  # A seven-hour gap passes coverage/cell checks but fails the maximum-run rule.
  y <- data.table::copy(x);y[101:107,`:=`(Selected=FALSE,TemperatureC=NA_real_)]
  a <- summarize_winter(y,2001,'DJF','synthetic')$winters[Rule=='primary99']
  stopifnot(!a$Eligible,a$ExclusionReasons=='missing_run',a$MaximumMissingRun==7L)
  y <- data.table::copy(x);y[101:106,`:=`(Selected=FALSE,TemperatureC=NA_real_)]
  stopifnot(summarize_winter(y,2001,'DJF','synthetic')$winters[Rule=='primary99']$Eligible)
  # Exact primary minimum: no floating-point/rounded-percent threshold decisions.
  stopifnot(100L*99L>=99L*100L,!(100L*98L>=99L*100L),
    max_missing_run(c(TRUE,FALSE,FALSE,TRUE))==2L)
  invisible(TRUE)
}
