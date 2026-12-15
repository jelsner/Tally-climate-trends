# Deterministic selection helpers, independent of temperature magnitude.
temperature_qc <- function(value,q,src) {
  number <- suppressWarnings(as.numeric(value))
  present <- is.finite(number)&number != -9999
  q[is.na(q)] <- '';src[is.na(src)] <- ''
  a <- src %in% c('313','314','315','322','335','343','344','346')
  b <- src %in% c('220','221','222','223','347','348')
  rejected <- grepl('[a-z]',q)|(a&grepl('[2367]',q))|(b&grepl('[235]',q))
  blank <- !nzchar(gsub('[;[:space:]]','',q))
  understood <- blank|(a&!grepl('[^01459AUPIMR;[:space:]]',q))|
    (b&!grepl('[^014;[:space:]]',q))
  status <- rep('unclassified',length(value));status[!present] <- 'missing'
  status[present&rejected] <- 'flagged'
  status[present&!rejected&understood] <- 'not_rejected'
  list(celsius=number,present=present,status=status)
}
report_priority <- function(type) {
  r <- rep(5L,length(type));r[type=='FM15'] <- 1L;r[type=='FM12'] <- 2L
  r[type %in% c('SAO','SYSA','SYMT')] <- 3L
  r[type %in% c('AUTO','FM94_1')] <- 4L
  r[type %in% c('FM16','SAOSP')] <- 9L
  r
}
quality_priority <- function(q,src) {
  a <- src %in% c('313','314','315','322','335','343','344','346')
  b <- src %in% c('220','221','222','223','347','348')
  r <- rep(4L,length(q));r[(a&q %in% c('1','5'))|(b&q=='1')] <- 1L
  r[a&q %in% c('0','4','9')] <- 2L
  r[(a&q %in% c('A','U','P','I','M','R'))|(b&q=='4')] <- 3L
  r
}
select_candidates <- function(candidates,tolerance=15L,exclude_special=TRUE,wmo_only=FALSE) {
  a <- candidates[TempStatus=='not_rejected'&AbsOffsetMinutes<=tolerance]
  if(exclude_special)a <- a[!TempReportType %in% c('FM16','SAOSP')]
  if(wmo_only)a <- a[TempReportType %in% c('FM15','FM12')]
  a <- data.table::copy(a)
  data.table::setorderv(a,c('TargetEpoch','AbsOffsetMinutes','ReportPriority',
    'QualityPriority','ActualEpoch','RawRow'))
  a[,SelectionRank:=seq_len(.N),by=TargetEpoch]
  a
}
test_selection_rules <- function() {
  # Examples use stable identities and contain both warmer and colder distractors.
  a <- data.table::data.table(TargetEpoch=c(rep(0,5),rep(3600,3),7200,10800),
    ActualEpoch=c(-300,300,0,-900,960,3599,3600,3120,7200,10800),
    TempReportType=c('FM15','FM15','FM16','SAO','FM15','FM15','SAO','FM15','SAOSP','FM15'),
    TempQC=c('5','5','5','4','5','2','4','5','5','5'),
    TempSourceCode=rep('335',10),TemperatureC=c(10,30,-40,99,80,50,11,12,15,-9999),RawRow=1:10)
  q <- temperature_qc(a$TemperatureC,a$TempQC,a$TempSourceCode)
  a[,TempStatus:=q$status]
  a[,AbsOffsetMinutes:=abs(ActualEpoch-TargetEpoch)/60]
  a[,ReportPriority:=report_priority(TempReportType)]
  a[,QualityPriority:=quality_priority(TempQC,TempSourceCode)]
  p <- select_candidates(a)[SelectionRank==1]
  all <- select_candidates(a,exclude_special=FALSE)[SelectionRank==1]
  stopifnot(identical(p$RawRow,c(1L,7L)),identical(all$RawRow,c(3L,7L,9L)))
  # Endpoint inclusion, narrower windows, and fixed-EST midnight across New Year.
  edge <- data.table::copy(a[4]);edge[,TempStatus:='not_rejected']
  stopifnot(nrow(select_candidates(edge))==1L,nrow(select_candidates(edge,10))==0L,
    nrow(select_candidates(a[5]))==0L)
  set.seed(19612026);shuffle <- a[sample(.N)]
  stopifnot(identical(select_candidates(shuffle)[SelectionRank==1]$RawRow,p$RawRow))
  changed <- data.table::copy(a);changed[,TemperatureC:=rev(TemperatureC)]
  stopifnot(identical(select_candidates(changed)[SelectionRank==1]$RawRow,p$RawRow))
  stamp <- as.numeric(as.POSIXct('1999-01-01 04:53:00',tz='UTC'))
  target <- floor((stamp+1800)/3600)*3600
  stopifnot(format(as.POSIXct(target-18000,origin='1970-01-01',tz='UTC'),'%Y-%m-%d %H:%M')=='1999-01-01 00:00')
  # Legacy code 5 differs by source, and code 9 is not the missing sentinel.
  q <- temperature_qc(c(1,1,1,1,-9999),c('5','5','9','5v','5'),c('335','223','335','335','335'))
  stopifnot(identical(q$status,c('not_rejected','flagged','not_rejected','flagged','missing')))
  stopifnot(identical(quality_priority(c('4','4','0','5','1'),c('335','223','223','335','223')),
    c(2L,3L,4L,1L,1L)))
  invisible(TRUE)
}
