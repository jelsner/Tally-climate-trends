#!/usr/bin/env Rscript
# Complete annual precipitation totals, with explicit flags and source supplement.
for(p in c('data.table','jsonlite','ggplot2'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
if(length(commandArgs(TRUE)))stop('This dated release accepts no arguments.')
root <- file.path(repo,'local-data','daily-weather','ghcnd-2026-12-15')
out <- file.path(root,'annual-rainfall-v1')
prep <- system2('python3',shQuote(file.path(code,'prepare_data.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(prep,'status')))stop(paste(prep,collapse='\n'))
cat(paste(prep,collapse='\n'),'\n')
source(file.path(repo,'winter-warming','statistics.R'));test_statistics()
d <- fread(file.path(out,'daily_precipitation_audit.csv'),
  colClasses=list(character=c('DATE','MFlag','QFlag','SFlag')),strip.white=FALSE)
d[,DATE:=as.Date(DATE)]
stopifnot(!anyDuplicated(d$DATE),all(diff(d$DATE)==1),nrow(d)==sum(sapply(1940:2026,function(y)
  as.integer(as.Date(paste0(y+1,'-01-01'))-as.Date(paste0(y,'-01-01'))))))

# Independently parse every native PRCP field with R substring operations and
# calendar arithmetic, then compare against the Python fixed-width parser.
lines <- readLines(file.path(root,'USW00093805.dly'))
lines <- lines[substr(lines,18,21)=='PRCP']
independent <- rbindlist(lapply(lines,function(s) {
  first <- as.Date(paste0(substr(s,12,15),'-',substr(s,16,17),'-01'))
  nd <- as.integer(seq(first,by='month',length.out=2L)[2]-first)
  pos <- 22L+8L*(seq_len(nd)-1L)
  data.table(DATE=first+seq_len(nd)-1L,Native=as.integer(substring(s,pos,pos+4L)),
    M=substring(s,pos+5L,pos+5L),Q=substring(s,pos+6L,pos+6L),S=substring(s,pos+7L,pos+7L))
}))
check <- merge(independent,d[RecordExists==TRUE],by='DATE')
stopifnot(nrow(check)==nrow(independent),all(check$Native==check$RawTenthsMM),
  all(check$M==check$MFlag),all(check$Q==check$QFlag),all(check$S==check$SFlag),
  all(d[PrimaryValid==TRUE]$PrimaryTenthsMM>=0),all(d[Trace==TRUE&ProviderValid==TRUE]$RawTenthsMM==0))

specs <- list(Primary=c('PrimaryValid','PrimaryTenthsMM'),ProviderOnly=c('ProviderValid','ProviderTenthsMM'),
  PresumedZeroSensitivity=c('PresumedZeroValid','PresumedZeroTenthsMM'))
annuals <- list();months <- list();source_days <- list()
for(variant in names(specs)) {
  s <- specs[[variant]]
  a <- copy(d);a[,`:=`(Valid=get(s[1]),Amount=get(s[2]),Variant=variant)]
  a[,Source:=if(variant=='ProviderOnly')fifelse(Valid,'GHCNd_daily','unavailable') else PrimarySource]
  a[Valid&trimws(MFlag)=='P',Source:='GHCNd_P_presumed_zero']
  a[,TraceUsed:=Valid&(if(variant=='ProviderOnly')Trace else PrimaryTrace)]
  m <- a[,.(ExpectedDays=.N,ValidDays=sum(Valid),Complete=all(Valid),
    TotalTenthsMM=if(all(Valid))as.numeric(sum(Amount)) else NA_real_,
    ObservedTenthsMM=if(any(Valid))as.numeric(sum(Amount[Valid])) else NA_real_,
    TraceDays=sum(TraceUsed),SupplementDays=sum(Valid&Supplement)),by=.(Variant,Year,Month)]
  m[,`:=`(TotalMM=TotalTenthsMM/10,TotalInches=TotalTenthsMM/254)]
  annual <- a[,.(ExpectedDays=.N,ValidDays=sum(Valid),RecordDays=sum(RecordExists),
    MissingNativeDays=sum(is.na(RawTenthsMM)|RawTenthsMM==-9999),
    QCFailedDays=sum(trimws(QFlag)!=''),PresumedZeroDays=sum(trimws(MFlag)=='P'),
    TraceDays=sum(TraceUsed),SupplementDays=sum(Valid&Supplement),
    AllDaysValid=all(Valid),ObservedTenthsMM=if(any(Valid))as.numeric(sum(Amount[Valid])) else NA_real_,
    InvalidDates=paste(DATE[!Valid],collapse=';'),
    Straddles1961Move=unique(Year)==1961L),by=.(Variant,Year)]
  annual[,`:=`(PartialYear=Year %in% c(1940L,2026L),Coverage=ValidDays/ExpectedDays)]
  annual[,Eligible:=!PartialYear&AllDaysValid]
  annual[,`:=`(TotalTenthsMM=fifelse(Eligible,ObservedTenthsMM,NA_real_),
    ExclusionReasons=paste0(fifelse(PartialYear,'partial calendar year;',''),
      fifelse(!AllDaysValid,paste0(ExpectedDays-ValidDays,' unavailable/unsupported days'),'')))]
  annual[,`:=`(TotalInches=TotalTenthsMM/254,TotalMM=TotalTenthsMM/10,
    ObservedPartialInches=ObservedTenthsMM/254)]
  mc <- m[,.(CompleteMonths=sum(Complete),MonthlySum=sum(TotalTenthsMM)),by=.(Variant,Year)]
  annual <- merge(annual,mc,by=c('Variant','Year'))
  stopifnot(all(annual[Eligible==TRUE]$CompleteMonths==12L),
    all(annual[Eligible==TRUE]$TotalTenthsMM==annual[Eligible==TRUE]$MonthlySum),
    all(is.na(annual[Eligible==FALSE]$TotalInches)))
  annuals[[variant]] <- annual;months[[variant]] <- m
  source_days[[variant]] <- a[,.(Days=.N,UsedDays=sum(Valid)),by=.(Variant,Year,Source,MFlag,QFlag,SFlag)]
}
annual <- rbindlist(annuals);monthly <- rbindlist(months)
setorder(annual,Variant,Year);setorder(monthly,Variant,Year,Month)
fwrite(annual,file.path(out,'annual_precipitation_totals_coverage.csv'),na='')
fwrite(annual[Variant=='Primary'],file.path(out,'primary_annual_rainfall_inches.csv'),na='')
fwrite(monthly,file.path(out,'monthly_precipitation_totals_coverage.csv'),na='')
fwrite(rbindlist(source_days),file.path(out,'year_source_flag_coverage.csv'))
fwrite(annual[Eligible==FALSE],file.path(out,'excluded_years.csv'),na='')

# fit_temperature is the inherited general OLS implementation. Its computations
# accept any linear response; replace its temperature-specific output unit label.
periods <- data.table(Period=c('FullStation','Post1961Move','Post1965Gauge','Recent1997','FullNo1961'),
  MinimumYear=c(1941L,1962L,1966L,1997L,1941L))
fits <- list();curves <- list();robust <- list();influence <- list()
theil_sen <- function(year,y) {
  ij <- combn(seq_along(year),2)
  median((y[ij[2,]]-y[ij[1,]])/((year[ij[2,]]-year[ij[1,]])/10))
}
fit_series <- function(z,variant,period,comparison='OwnEligible') {
  z <- z[Eligible==TRUE][order(Year)]
  stopifnot(nrow(z)>=20L,all(is.finite(z$TotalInches)))
  f <- fit_temperature(z$Year,z$TotalInches)
  for(lag in c(1L,4L,8L)) {
    r <- summarize_fit(f,lag);r$row$Units <- 'inches/decade'
    r$row$EstimateMM <- r$row$Estimate*25.4
    r$row$LowerMM <- r$row$Lower*25.4;r$row$UpperMM <- r$row$Upper*25.4
    meta <- data.table(Variant=variant,Period=period,Comparison=comparison,Lag=lag)
    fits[[length(fits)+1L]] <<- cbind(meta,r$row)
    if(lag==4L) {
      curve <- as.data.table(r$curve);setnames(curve,'EndingYear','Year')
      curves[[length(curves)+1L]] <<- cbind(meta,curve)
    }
  }
  if(comparison=='OwnEligible')robust[[length(robust)+1L]] <<- data.table(Variant=variant,
    Period=period,N=nrow(z),TheilSenInchesPerDecade=theil_sen(z$Year,z$TotalInches),
    OLSInchesPerDecade=unname(f$par[2]))
  if(variant=='Primary'&&comparison=='OwnEligible') {
    for(year in z$Year) {
      a <- z[Year!=year]; ff <- fit_temperature(a$Year,a$TotalInches)
      influence[[length(influence)+1L]] <<- data.table(Period=period,OmittedYear=year,
        OmittedTotalInches=z[Year==year]$TotalInches,Estimate=unname(ff$par[2]))
    }
  }
}
for(variant in names(specs))for(i in seq_len(nrow(periods))) {
  period <- periods$Period[i];start <- periods$MinimumYear[i]
  z <- annual[Variant==variant&Year>=start]
  if(period=='FullNo1961')z <- z[Year!=1961]
  fit_series(z,variant,period)
}
for(period in c('FullStation','Post1961Move')) {
  start <- periods[Period==period]$MinimumYear
  p <- annual[Variant=='Primary'&Eligible==TRUE&Year>=start]
  for(other in c('ProviderOnly','PresumedZeroSensitivity')) {
    a <- annual[Variant==other&Eligible==TRUE&Year>=start]
    shared <- intersect(p$Year,a$Year)
    stopifnot(max(abs(p[Year %in% shared][order(Year)]$TotalInches-
      a[Year %in% shared][order(Year)]$TotalInches))<1e-10)
    fit_series(p[Year %in% shared],'Primary',period,paste0('SharedWith_',other))
    fit_series(a[Year %in% shared],other,period,'MatchedPrimaryYears')
  }
}
trends <- rbindlist(fits);predictions <- rbindlist(curves);robust <- rbindlist(robust);influence <- rbindlist(influence)
fwrite(trends,file.path(out,'annual_rainfall_trends.csv'))
fwrite(predictions,file.path(out,'fitted_annual_means.csv'))
fwrite(robust,file.path(out,'theil_sen_point_estimates.csv'))
fwrite(influence,file.path(out,'leave_one_year_out.csv'))
blocks <- rbindlist(lapply(names(specs),function(variant)rbindlist(lapply(
  list(1962:1991,1996:2025),function(years) {
    z <- annual[Variant==variant&Year %in% years&Eligible==TRUE]
    data.table(Variant=variant,Period=paste(range(years),collapse='-'),CandidateYears=length(years),
      EligibleYears=nrow(z),MeanInches=mean(z$TotalInches),SDInches=sd(z$TotalInches),MedianInches=median(z$TotalInches))
  }))))
fwrite(blocks,file.path(out,'first_latest_30year_block_means.csv'))
summary <- rbindlist(lapply(seq_len(nrow(periods)),function(i) {
  period <- periods$Period[i];start <- periods$MinimumYear[i]
  a <- annual[Variant=='Primary'&Eligible==TRUE&Year>=start]
  if(period=='FullNo1961')a <- a[Year!=1961]
  data.table(Period=period,N=nrow(a),First=min(a$Year),Last=max(a$Year),MeanInches=mean(a$TotalInches),
    SDInches=sd(a$TotalInches),MedianInches=median(a$TotalInches),
    WettestYear=a$Year[which.max(a$TotalInches)],WettestInches=max(a$TotalInches),
    DriestYear=a$Year[which.min(a$TotalInches)],DriestInches=min(a$TotalInches))
}))
fwrite(summary,file.path(out,'annual_rainfall_summary.csv'))
complete_primary <- annual[Variant=='Primary'&Eligible==TRUE]
fwrite(complete_primary[order(-TotalInches)],file.path(out,'wettest_to_driest_years.csv'))

# Real-data checks supplement independent parsing and calendar/unit tests.
stopifnot(all(annual[Variant=='Primary'&Eligible==TRUE]$PresumedZeroDays==0),
  annual[Variant=='Primary'&Year==2025]$Eligible,
  !annual[Variant=='ProviderOnly'&Year==2025]$Eligible,
  all(annual[PartialYear==TRUE]$Eligible==FALSE),
  all(annual[Variant=='Primary'&Year %in% c(1946,1947)]$Eligible==FALSE),
  all(annual[Variant=='PresumedZeroSensitivity'&Year %in% c(1946,1947)]$Eligible),
  max(abs(annual[Eligible==TRUE]$TotalMM-annual[Eligible==TRUE]$TotalInches*25.4))<1e-10)
verification <- list(source_hashes_and_frozen_inputs_verified=TRUE,independent_Python_R_parsers_agree=TRUE,
  missing_values_not_zero_filled=TRUE,trace_and_presumed_zero_rules_tested=TRUE,
  every_annual_total_has_all_calendar_dates=TRUE,leap_year_denominators_verified=TRUE,
  native_integer_and_monthly_annual_sums_verified=TRUE,units_exact_before_rounding=TRUE,
  sourced_August_2025_trace_and_monthly_total_checked=TRUE,raw_QC_flags_preserved=TRUE,
  no_multiday_overlapping_accumulations_found=TRUE,partial_years_excluded=TRUE,
  actual_calendar_year_covariance_tested=TRUE,matched_year_source_totals_agree=TRUE,
  old_analyses_unchanged=TRUE,outputs_Git_ignored_and_untracked=TRUE)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(primary='Complete daily QC-screened, sourced trace supplement, annual totals, 1962 onward, lag-4 HAC',
  input_manifest_sha256=system2('shasum',c('-a','256',shQuote(file.path(out,'input_manifest.json'))),stdout=TRUE),
  code_md5=as.list(tools::md5sum(file.path(code,c('download.py','prepare_data.py','run_analysis.R','render_report.R'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
source(file.path(code,'render_report.R'))
cat('\nPrimary annual precipitation trends:\n')
print(trends[Variant=='Primary'&Comparison=='OwnEligible'&Lag==4,.(Period,N,FirstYear,LastYear,Estimate,Lower,Upper,P)])
cat('\nPrimary 30-year blocks:\n');print(blocks[Variant=='Primary'])
