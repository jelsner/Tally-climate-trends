# Read and audit the frozen airport observations; never modify source files.
prepare_data <- function(repo,out) {
  d <- read.csv(file.path(repo,'extension-2026/data/airport_daily_analysis.csv'))
  d$DATE <- as.Date(d$DATE)
  stopifnot(!anyNA(d$DATE),!anyDuplicated(d$DATE),all(d$TMIN<=d$TMAX),
    all(is.finite(d$TMIN)),all(is.finite(d$TMAX)),all(d$TMIN==round(d$TMIN)),
    all(d$TMAX==round(d$TMAX)),min(d$DATE)==as.Date('1940-03-01'),
    max(d$DATE)==as.Date('2026-10-18'))
  lines <- readLines(file.path(repo,'extension-2026/data/USW00093805.dly'))
  lines <- lines[substr(lines,18,21) %in% c('TMIN','TMAX')]
  raw <- do.call(rbind,lapply(lines,function(s) {
    first <- as.Date(paste0(substr(s,12,15),'-',substr(s,16,17),'-01'))
    nd <- as.integer(seq(first,by='month',length.out=2)[2]-first)
    j <- seq_len(nd); pos <- 22L+8L*(j-1L)
    v <- as.integer(substring(s,pos,pos+4L)); q <- substring(s,pos+6L,pos+6L)
    data.frame(DATE=first+j-1L,Element=substr(s,18,21),TenthsC=v,
      MFlag=substring(s,pos+5L,pos+5L),QFlag=q,SFlag=substring(s,pos+7L,pos+7L),
      Valid=v != -9999L&q==' ')
  }))
  raw <- raw[raw$DATE>=min(d$DATE)&raw$DATE<=max(d$DATE),]
  stopifnot(!anyDuplicated(raw[c('DATE','Element')]))
  raw$ExactF <- ifelse(raw$Valid,raw$TenthsC*.18+32,NA_real_)
  raw$RoundedF <- floor(raw$ExactF+.5)
  pi <- match(raw$DATE,d$DATE)
  raw$PrimaryF <- ifelse(raw$Element=='TMIN',d$TMIN[pi],d$TMAX[pi])
  raw$NumericDifference <- raw$PrimaryF-raw$RoundedF
  write.csv(raw,file.path(out,'daily_source_flag_audit.csv'),row.names=FALSE,na='')
  write.csv(subset(raw,Valid&!is.na(PrimaryF)&NumericDifference!=0),
    file.path(out,'source_discrepancies.csv'),row.names=FALSE,na='')
  grid <- data.frame(DATE=seq(as.Date('1940-11-01'),as.Date('2026-03-31'),by='day'))
  grid$CalendarYear <- as.integer(format(grid$DATE,'%Y'))
  grid$Month <- as.integer(format(grid$DATE,'%m'))
  for(e in c('TMIN','TMAX')) {
    grid[[e]] <- d[[e]][match(grid$DATE,d$DATE)]
    a <- raw[raw$Element==e,]; i <- match(grid$DATE,a$DATE)
    for(col in c('TenthsC','ExactF','RoundedF','MFlag','QFlag','SFlag','Valid'))
      grid[[paste(e,col,sep='_')]] <- a[[col]][i]
  }
  grid$PrimarySource <- d$source[match(grid$DATE,d$DATE)]
  # Check and expose plausibility; no temperature is dropped to improve a fit.
  grid$RangeReview <- with(grid,is.finite(TMIN)&is.finite(TMAX)&
    (TMIN< -50|TMAX>130|TMIN>TMAX))
  write.csv(subset(grid,RangeReview),file.path(out,'plausibility_review.csv'),row.names=FALSE,na='')
  if(any(grid$RangeReview))stop('Temperature plausibility review required before fitting.')
  repairs <- data.frame(DATE=as.Date(c('2005-07-08','2005-07-08','2002-10-08',
    '2025-08-18','2025-08-18','2025-08-28')),Element=c('TMAX','TMIN','TMIN','TMAX','TMIN','TMIN'),
    ValueF=c(96,71,69,94,75,66),Kind=c(rep('Inherited historical repair',3),rep('Official LCD supplement',3)))
  repairs$InDJF <- format(repairs$DATE,'%m') %in% c('12','01','02')
  repairs$InNovMar <- format(repairs$DATE,'%m') %in% c('11','12','01','02','03')
  stopifnot(!any(repairs$InNovMar))
  write.csv(repairs,file.path(out,'inherited_repairs_season_audit.csv'),row.names=FALSE)
  fmt <- function(date)paste(as.character(date),collapse=';')
  summaries <- list(); months <- list()
  for(season in c('DJF','NovMar'))for(source in c('Primary','ProviderRounded','ProviderExact')) {
    valid_months <- if(season=='DJF')c(12L,1L,2L) else c(11L,12L,1L,2L,3L)
    a <- grid[grid$Month %in% valid_months,]
    a$EndingYear <- a$CalendarYear+as.integer(a$Month>=11)
    if(source!='Primary')for(e in c('TMIN','TMAX'))
      a[[e]] <- a[[paste0(e,if(source=='ProviderExact')'_ExactF' else '_RoundedF')]]
    for(year in 1941:2026) {
      z <- a[a$EndingYear==year,]
      first <- as.Date(sprintf('%d-%s',year-1,if(season=='DJF')'12-01' else '11-01'))
      last <- as.Date(sprintf('%d-%s',year,if(season=='DJF')'03-01' else '04-01'))-1L
      stopifnot(identical(z$DATE,seq(first,last,by='day')))
      okmin <- is.finite(z$TMIN);okmax <- is.finite(z$TMAX); complete <- all(okmin&okmax)
      reason <- c(if(!all(okmin))'missing/invalid TMIN',if(!all(okmax))'missing/invalid TMAX')
      q <- c(z$TMIN_QFlag,z$TMAX_QFlag);q <- q[!is.na(q)&q!=' ']
      qt <- table(q);flag_summary <- if(length(qt))paste(names(qt),as.integer(qt),sep=':',collapse=';') else ''
      unsupported <- (!is.na(z$TMIN_Valid)&!z$TMIN_Valid&is.finite(z$TMIN))|
        (!is.na(z$TMAX_Valid)&!z$TMAX_Valid&is.finite(z$TMAX))
      prov <- table(z$PrimarySource,useNA='ifany')
      summaries[[length(summaries)+1L]] <- data.frame(Season=season,Source=source,
        EndingYear=year,Winter=paste0(year-1,'-',substr(year,3,4)),StartDate=first,EndDate=last,
        ExpectedDays=nrow(z),TMINValid=sum(okmin),TMAXValid=sum(okmax),PairedValid=sum(okmin&okmax),Eligible=complete,
        Reason=paste(reason,collapse='; '),MissingTMIN=fmt(z$DATE[!okmin]),MissingTMAX=fmt(z$DATE[!okmax]),
        ProviderQCFlags=flag_summary,RetainedProviderInvalidDays=sum(unsupported),
        PrimarySourceLabels=paste(names(prov),as.integer(prov),sep=':',collapse=';'),
        RepairCount=sum(repairs$DATE>=first&repairs$DATE<=last),
        MeanTemp=if(complete)mean((z$TMIN+z$TMAX)/2) else NA_real_,
        MeanTMIN=if(complete)mean(z$TMIN) else NA_real_,
        MeanTMAX=if(complete)mean(z$TMAX) else NA_real_,
        FreezingDays=if(complete)sum(if(source=='ProviderExact')z$TMIN_TenthsC<=0 else z$TMIN<=32) else NA_real_,
        ColdHighs=if(complete)sum(if(source=='ProviderExact')z$TMAX_TenthsC<100 else z$TMAX<50) else NA_real_,
        Straddles1961Move=first<as.Date('1961-03-29')&last>=as.Date('1961-03-29'))
      for(m in unique(z$Month)) {
        w <- z[z$Month==m,]
        months[[length(months)+1L]] <- data.frame(Season=season,Source=source,
          EndingYear=year,Month=m,ExpectedDays=nrow(w),TMINValid=sum(is.finite(w$TMIN)),
          TMAXValid=sum(is.finite(w$TMAX)))
      }
    }
  }
  summary <- do.call(rbind,summaries)
  stopifnot(all(summary$ExpectedDays[summary$Season=='DJF'] %in% c(90L,91L)),
    all(summary$ExpectedDays[summary$Season=='NovMar'] %in% c(151L,152L)))
  check <- subset(summary,Eligible)
  stopifnot(max(abs(check$MeanTemp-(check$MeanTMIN+check$MeanTMAX)/2))<1e-10,
    all(check$FreezingDays>=0&check$FreezingDays<=check$ExpectedDays),
    all(check$ColdHighs>=0&check$ColdHighs<=check$ExpectedDays))
  # Known eligibility edges and exact threshold conventions.
  stopifnot(all(subset(summary,Source=='Primary'&Season=='DJF'&EndingYear %in% c(1942,2026))$Eligible),
    !subset(summary,Source=='Primary'&Season=='NovMar'&EndingYear==1942)$Eligible,
    identical(c(31,32,33)<=32,c(TRUE,TRUE,FALSE)),
    identical(c(49,50,51)<50,c(TRUE,FALSE,FALSE)))
  # Verify a leap winter and winter-year assignment by independent date selection.
  for(year in c(1942L,1962L,2000L,2026L)) {
    ix <- (format(d$DATE,'%Y')==year-1&format(d$DATE,'%m')=='12')|
      (format(d$DATE,'%Y')==year&format(d$DATE,'%m') %in% c('01','02'))
    s <- subset(summary,Source=='Primary'&Season=='DJF'&EndingYear==year)
    stopifnot(sum(ix)==s$ExpectedDays,abs(mean((d$TMIN[ix]+d$TMAX[ix])/2)-s$MeanTemp)<1e-10,
      sum(d$TMIN[ix]<=32)==s$FreezingDays,sum(d$TMAX[ix]<50)==s$ColdHighs)
  }
  write.csv(summary,file.path(out,'winter_summary_coverage.csv'),row.names=FALSE,na='')
  write.csv(do.call(rbind,months),file.path(out,'monthly_coverage.csv'),row.names=FALSE)
  write.csv(grid,file.path(out,'daily_calendar.csv'),row.names=FALSE,na='')
  # Reconcile the earlier annual counts directly, using DJF ending years for Jan/Feb
  # and the following DJF ending year for December. Remaining dates are outside DJF.
  annual <- list()
  for(year in 1941:2025) {
    z <- d[as.integer(format(d$DATE,'%Y'))==year,]
    nd <- as.integer(as.Date(sprintf('%d-01-01',year+1))-as.Date(sprintf('%d-01-01',year)))
    if(nrow(z)!=nd)next
    mo <- as.integer(format(z$DATE,'%m'))
    for(measure in c('FreezingDays','ColdHighs')) {
      event <- if(measure=='FreezingDays')z$TMIN<=32 else z$TMAX<50
      parts <- c(sum(event[mo %in% 1:2]),sum(event[mo==12]),sum(event[!mo %in% c(1,2,12)]))
      stopifnot(sum(parts)==sum(event))
      annual[[length(annual)+1L]] <- data.frame(CalendarYear=year,Measure=measure,
        Annual=sum(event),JanFeb_CurrentWinter=parts[1],Dec_NextWinter=parts[2],OutsideDJF=parts[3])
    }
  }
  write.csv(do.call(rbind,annual),file.path(out,'calendar_year_reconciliation.csv'),row.names=FALSE)
  summary
}
