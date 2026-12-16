# Preserve the earlier temperature continuity series and audit the newer raw file.
prepare_summer <- function(repo,out) {
  prior <- data.table::fread(file.path(repo,'winter-warming/data/source_manifest.csv'))
  stopifnot(all(unname(tools::md5sum(file.path(repo,prior$Path)))==prior$MD5))
  fresh_root <- file.path(repo,'local-data/daily-weather/ghcnd-2026-12-15')
  py <- paste('import pathlib,hashlib,json,sys;',
    'p=pathlib.Path(sys.argv[1]);m=json.loads((p/"download_manifest.json").read_text());',
    'assert all(hashlib.sha256((p/v["file"]).read_bytes()).hexdigest()==v["sha256"] for v in m["files"])')
  checked <- system2('python3',c('-c',shQuote(py),shQuote(fresh_root)),stdout=TRUE,stderr=TRUE)
  if(!is.null(attr(checked,'status')))stop(paste(checked,collapse='\n'))
  parse_raw <- function(path) {
    lines <- readLines(path);lines <- lines[substr(lines,18,21) %in% c('TMIN','TMAX')]
    lines <- lines[as.integer(substr(lines,12,15))>=1962&as.integer(substr(lines,16,17)) %in% 5:9]
    data.table::rbindlist(lapply(lines,function(s) {
      first <- as.Date(paste0(substr(s,12,15),'-',substr(s,16,17),'-01'))
      n <- as.integer(seq(first,by='month',length.out=2)[2]-first);i <- 22L+8L*(seq_len(n)-1L)
      data.table::data.table(DATE=first+seq_len(n)-1L,Element=substr(s,18,21),
        TenthsC=as.integer(substring(s,i,i+4L)),MFlag=substring(s,i+5L,i+5L),
        QFlag=substring(s,i+6L,i+6L),SFlag=substring(s,i+7L,i+7L))
    }))
  }
  old <- parse_raw(file.path(repo,'extension-2026/data/USW00093805.dly'))
  raw <- parse_raw(file.path(fresh_root,'USW00093805.dly'))
  stopifnot(!anyDuplicated(old[,.(DATE,Element)]),!anyDuplicated(raw[,.(DATE,Element)]))
  revision <- merge(old,raw,by=c('DATE','Element'),suffixes=c('Old','New'))
  revision <- revision[TenthsCOld!=TenthsCNew|MFlagOld!=MFlagNew|QFlagOld!=QFlagNew|SFlagOld!=SFlagNew]
  data.table::fwrite(revision,file.path(out,'native_temperature_revisions.csv'))
  stopifnot(nrow(revision)==0L)
  raw[,Valid:=TenthsC!=-9999L&QFlag==' ']
  raw[,ExactF:=data.table::fifelse(Valid,TenthsC*.18+32,NA_real_)]
  raw[,RoundedF:=floor(ExactF+.5)]
  a <- data.table::fread(file.path(repo,'extension-2026/data/airport_daily_analysis.csv'),colClasses=list(character='DATE'))
  a[,DATE:=as.Date(DATE)]
  a[,`:=`(Year=as.integer(format(DATE,'%Y')),Month=as.integer(format(DATE,'%m')),MonthDay=format(DATE,'%m-%d'))]
  a <- a[Year>=1962&Year<=2026&Month %in% 5:9]
  stopifnot(!anyDuplicated(a$DATE),all(is.finite(a$TMIN)&is.finite(a$TMAX)),all(a$TMIN<=a$TMAX))
  for(element in c('TMIN','TMAX')) {
    r <- data.table::copy(raw[Element==element]);r[,Element:=NULL]
    data.table::setnames(r,setdiff(names(r),'DATE'),paste0(element,'_',setdiff(names(r),'DATE')))
    a <- merge(a,r,by='DATE',all.x=TRUE,sort=TRUE)
  }
  coverage <- a[,.(PaddedDays=.N,PaddedPrimaryComplete=all(is.finite(TMIN)&is.finite(TMAX)),
    PaddedProviderComplete=all(TMIN_Valid&TMAX_Valid),
    SummerDays=sum(Month %in% 6:8),SummerPrimaryComplete=all(is.finite(TMIN[Month %in% 6:8])&is.finite(TMAX[Month %in% 6:8])),
    SummerProviderComplete=all(TMIN_Valid[Month %in% 6:8]&TMAX_Valid[Month %in% 6:8])),by=Year]
  stopifnot(nrow(coverage)==65L,all(coverage$PaddedDays==153L),all(coverage$SummerDays==92L),
    all(coverage$PaddedPrimaryComplete),all(coverage$SummerPrimaryComplete),
    coverage[Year==2026]$SummerProviderComplete,
    identical(coverage[SummerProviderComplete==FALSE]$Year,c(2005L,2025L)))
  repairs <- data.table::data.table(DATE=as.Date(c('2005-07-08','2005-07-08','2025-08-18','2025-08-18','2025-08-28')),
    Element=c('TMAX','TMIN','TMAX','TMIN','TMIN'),ValueF=c(96,71,94,75,66),
    Evidence=c(rep('Inherited documented historical repair',2),rep('Preserved NOAA LCD August 2025 daily summary',3)))
  for(i in seq_len(nrow(repairs)))stopifnot(a[DATE==repairs$DATE[i]][[repairs$Element[i]]]==repairs$ValueF[i])
  data.table::fwrite(repairs,file.path(out,'inherited_summer_repairs.csv'))
  data.table::fwrite(coverage,file.path(out,'summer_and_padded_coverage.csv'))
  data.table::fwrite(a,file.path(out,'daily_temperature_source_audit.csv'))
  variants <- list(Primary=list(a=a,columns=c('TMIN','TMAX')),
    PrimaryMatchedQC=list(a=a[Year %in% coverage[SummerProviderComplete==TRUE]$Year],columns=c('TMIN','TMAX')),
    ProviderExact=list(a=a[Year %in% coverage[SummerProviderComplete==TRUE]$Year],columns=c('TMIN_ExactF','TMAX_ExactF')),
    ProviderRounded=list(a=a[Year %in% coverage[SummerProviderComplete==TRUE]$Year],columns=c('TMIN_RoundedF','TMAX_RoundedF')))
  all <- data.table::rbindlist(lapply(names(variants),function(name) {
    v <- variants[[name]];z <- data.table::copy(v$a)
    z[,`:=`(LowF=get(v$columns[1]),HighF=get(v$columns[2]),Variant=name)]
    z[,.(Variant,DATE,Year,Month,MonthDay,LowF,HighF)]
  }))
  stopifnot(all(is.finite(all$LowF)&is.finite(all$HighF)),all(all$LowF<=all$HighF))
  data.table::fwrite(all,file.path(out,'padded_daily_analysis_variants.csv.gz'))
  jsonlite::write_json(list(primary_summers=65L,days_per_summer=92L,last_summer='2026-06-01 through 2026-08-31',
    primary_source='Preserved 2026-10-22 continuity release; data through 2026-10-18',
    newer_audit='2026-12-15 GHCN-Daily snapshot, native May-September TMIN/TMAX values and flags',
    native_overlapping_revisions=nrow(revision),summer_2026_native_valid_fields=184L,
    inherited_summer_repairs=nrow(repairs),provider_excluded_years=c(2005L,2025L)),
    file.path(out,'data_audit_summary.json'),pretty=TRUE,auto_unbox=TRUE)
  list(daily=all,coverage=coverage,repairs=repairs)
}
