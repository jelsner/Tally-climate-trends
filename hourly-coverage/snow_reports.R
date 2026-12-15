#!/usr/bin/env Rscript
# Snow-bearing hourly reports, source provenance, coverage and rare-count trends.
for(p in c('data.table','jsonlite','ggplot2','MASS'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
if(length(commandArgs(TRUE)))stop('This fixed release accepts no arguments.')
root <- file.path(repo,'local-data','hourly-weather','ghcnh-2026-12-15')
out <- file.path(root,'snow-reports-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
verified <- system2('python3',shQuote(file.path(code,'download.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verified,'status')))stop(paste(verified,collapse='\n'))
cat(paste(verified,collapse='\n'),'\n')
variants <- c('primary','all_reports','tight_10')
inputs <- c(setNames(file.path(root,'selection-v1',paste0('hourly_temperature_',variants,'.csv.gz')),variants),
  selection_manifest=file.path(root,'selection-v1','selection_manifest.json'),
  selection_verification=file.path(root,'selection-v1','verification.json'),
  codebook=file.path(root,'ghcnh-present-weather-elements.pdf'),
  documentation=file.path(root,'ghcnh_DOCUMENTATION.pdf'),
  methods=file.path(repo,'winter-warming','statistics.R'),design=file.path(code,'SNOW_REPORTS_DESIGN.md'))
stopifnot(all(file.exists(inputs)),all(unlist(jsonlite::fromJSON(inputs[['selection_verification']]))))
hashes <- data.frame(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
manifest <- file.path(out,'input_manifest.csv')
if(file.exists(manifest)) {
  old <- read.csv(manifest);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else write.csv(hashes,manifest,row.names=FALSE)
source(file.path(code,'selection_rules.R'));source(file.path(code,'snow_rules.R'));test_snow_rules()
source(inputs[['methods']]);test_statistics()
wx <- paste0('pres_wx_',rep(c('MW','AU','AW'),each=3),rep(1:3,3))
wxcols <- as.vector(outer(wx,c('','_Measurement_Code','_Quality_Code','_Report_Type','_Source_Code','_Source_Station_ID'),paste0))
cols <- c('STATION','DATE','temperature','temperature_Quality_Code','temperature_Source_Code',
  'temperature_Report_Type','dew_point_temperature','wet_bulb_temperature',wxcols)
d <- fread(file.path(root,'GHCNh_USW00093805_por.psv'),sep='|',select=cols,
  colClasses='character',na.strings=NULL,quote='',showProgress=FALSE)
stopifnot(all(d$STATION=='USW00093805'),!anyDuplicated(d$DATE))
d[,RawRow:=.I]
d[,ActualEpoch:=as.numeric(as.POSIXct(DATE,format='%Y-%m-%dT%H:%M:%S',tz='UTC'))]
lo <- as.numeric(as.POSIXct('1961-03-29 05:00:00',tz='UTC'))
hi <- as.numeric(as.POSIXct('2026-12-15 05:00:00',tz='UTC'))
d <- d[ActualEpoch>=lo&ActualEpoch<hi]
temp <- temperature_qc(d$temperature,d$temperature_Quality_Code,d$temperature_Source_Code)
d[,`:=`(TempC=temp$celsius,TempStatus=temp$status,
  ActualEST=format(as.POSIXct(ActualEpoch-18000,origin='1970-01-01',tz='UTC'),'%Y-%m-%d %H:%M:%S'),
  ActualHour=floor(ActualEpoch/3600)*3600)]
d[,`:=`(ActualYear=as.integer(substr(ActualEST,1,4)),ActualDate=substr(ActualEST,1,10))]
classes <- c('Snow','Grains','Crystals','Blowing','PastSnow','Ambiguous')
for(n in c('HasWX','AcceptedWX','UnclassifiedWX',paste0('Raw',classes),paste0('Accepted',classes)))d[,(n):=FALSE]
inventory <- list();candidates <- list();source_counts <- list()
for(v in wx) {
  system <- substr(v,9,10)
  p <- snow_parse(d[[v]],system,d[[paste0(v,'_Measurement_Code')]])
  q <- weather_qc(d[[v]],d[[paste0(v,'_Quality_Code')]],d[[paste0(v,'_Source_Code')]])$Status
  accepted <- q=='not_rejected'
  d[,HasWX:=HasWX|p$Present];d[,AcceptedWX:=AcceptedWX|(p$Present&accepted)]
  d[,UnclassifiedWX:=UnclassifiedWX|(q=='unclassified')]
  for(k in classes) {
    set(d,j=paste0('Raw',k),value=d[[paste0('Raw',k)]]|p[[k]])
    set(d,j=paste0('Accepted',k),value=d[[paste0('Accepted',k)]]|(p[[k]]&accepted))
  }
  inv <- data.table(Variable=v,Value=d[[v]],Measurement=d[[paste0(v,'_Measurement_Code')]],
    QC=d[[paste0(v,'_Quality_Code')]],Source=d[[paste0(v,'_Source_Code')]],
    ReportType=d[[paste0(v,'_Report_Type')]],Status=q)
  inventory[[v]] <- inv[,.(Records=.N),by=.(Variable,Value,Measurement,QC,Source,ReportType,Status)]
  source_counts[[v]] <- cbind(d[,.(Year=ActualYear)],inv)[Value!='',.(Records=.N),by=.(Year,Variable,Source,ReportType,Status)]
  # Preserve all unambiguous snow/grain/crystal/blowing/past-hour candidates,
  # including rejected codes; broad ambiguous thunderstorm codes stay inventoried.
  ids <- which(p$Snow|p$Grains|p$Crystals|p$Blowing|p$PastSnow)
  if(length(ids))candidates[[v]] <- cbind(d[ids,.(RawRow,DATE,ActualEST,TempC,TempStatus,
    DewPointC=dew_point_temperature,WetBulbC=wet_bulb_temperature)],inv[ids],p[ids,..classes])
}
d[,TemperatureConsistent:=TempStatus=='not_rejected'&is.finite(TempC)&TempC<=10]
d[,`:=`(CredibleSnow=AcceptedSnow&TemperatureConsistent,
  BroadSnow=(AcceptedSnow|AcceptedGrains|AcceptedCrystals)&TemperatureConsistent,
  SnowCodeTemperatureConflict=AcceptedSnow&TempStatus=='not_rejected'&is.finite(TempC)&TempC>10)]
fwrite(rbindlist(inventory),file.path(out,'weather_code_quality_inventory.csv'))
fwrite(rbindlist(source_counts),file.path(out,'weather_source_report_type_by_year.csv'))
candidates <- rbindlist(candidates,fill=TRUE)
fwrite(candidates,file.path(out,'snow_related_code_provenance.csv'),na='')
fwrite(d[RawSnow|RawGrains|RawCrystals|RawBlowing|RawPastSnow,
  c('RawRow','DATE','ActualEST','TempC','TempStatus','dew_point_temperature','wet_bulb_temperature',
    wxcols,'RawSnow','AcceptedSnow','CredibleSnow','BroadSnow','SnowCodeTemperatureConflict'),with=FALSE],
  file.path(out,'snow_candidate_records.csv'),na='')
raw_counts <- d[,.(HarmonizedRecords=.N,RawSnowRecords=sum(RawSnow),AcceptedSnowRecords=sum(AcceptedSnow),
  CredibleSnowRecords=sum(CredibleSnow),AcceptedSnowActualHourBins=uniqueN(ActualHour[AcceptedSnow]),
  CredibleSnowActualHourBins=uniqueN(ActualHour[CredibleSnow]),
  CredibleSnowDays=uniqueN(ActualDate[CredibleSnow])),by=.(Year=ActualYear)]
fwrite(raw_counts,file.path(out,'all_records_annual_counts.csv'))

# Fixed-hour sampling remains exactly the earlier selection, independent of snow.
datasets <- list();annuals <- list();monthlies <- list();hourly_coverage <- list();dates <- list()
for(variant in variants) {
  a <- fread(inputs[[variant]],select=c('TargetEpoch','RawRow','NominalEST','Year','Month','Hour','Date','Selected','TemperatureC'),
    colClasses=list(character=c('NominalEST','Date')))
  setorder(a,TargetEpoch)
  stopifnot(all(diff(a$TargetEpoch)==3600),!anyDuplicated(a$RawRow[a$Selected]),!anyNA(a$Selected))
  flags <- d[match(a$RawRow,d$RawRow),c('RawRow','TempC','HasWX','AcceptedWX','UnclassifiedWX','RawSnow',
    'AcceptedSnow','AcceptedGrains','AcceptedCrystals','AcceptedBlowing','AcceptedPastSnow','CredibleSnow',
    'BroadSnow','SnowCodeTemperatureConflict','ActualEST'),with=FALSE]
  stopifnot(identical(a$RawRow[a$Selected],flags$RawRow[a$Selected]),
    max(abs(a$TemperatureC[a$Selected]-flags$TempC[a$Selected]))<1e-10)
  a <- cbind(a,flags[,setdiff(names(flags),c('RawRow','TempC')),with=FALSE]);a[,Variant:=variant]
  fwrite(a,file.path(out,paste0('hourly_snow_',variant,'.csv.gz')),na='')
  annual <- a[,.(WindowHours=.N,SelectedHours=sum(Selected),
    WeatherCodeHours=sum(HasWX,na.rm=TRUE),AcceptedWeatherCodeHours=sum(AcceptedWX,na.rm=TRUE),
    BlankWeatherCodeHours=sum(Selected&!HasWX,na.rm=TRUE),
    RawSnowHours=sum(RawSnow,na.rm=TRUE),AcceptedSnowHours=sum(AcceptedSnow,na.rm=TRUE),
    SnowHours=sum(CredibleSnow,na.rm=TRUE),BroadSnowHours=sum(BroadSnow,na.rm=TRUE),
    SnowDays=uniqueN(Date[which(CredibleSnow)]),SnowCodeConflicts=sum(SnowCodeTemperatureConflict,na.rm=TRUE),
    PastSnowHours=sum(AcceptedPastSnow,na.rm=TRUE),BlowingSnowHours=sum(AcceptedBlowing,na.rm=TRUE)),by=Year]
  monthly <- a[,.(ExpectedHours=.N,SelectedHours=sum(Selected),
    WeatherCodeHours=sum(HasWX,na.rm=TRUE),SnowHours=sum(CredibleSnow,na.rm=TRUE)),by=.(Year,Month)]
  monthly[,Coverage:=SelectedHours/ExpectedHours]
  cold <- monthly[Month %in% c(1:3,11:12),.(ColdMonths=.N,MinimumColdMonthCoverage=min(Coverage)),by=Year]
  annual <- merge(annual,cold,by='Year')
  annual[,FullCalendarHours:=as.integer(as.Date(paste0(Year+1,'-01-01'))-as.Date(paste0(Year,'-01-01')))*24L]
  annual[,`:=`(PartialYear=Year %in% c(1961L,2026L),Coverage=SelectedHours/WindowHours,
    CodeFractionOfSelected=WeatherCodeHours/SelectedHours,Variant=variant)]
  annual[,TrendEligible:=!PartialYear&100L*SelectedHours>=95L*FullCalendarHours&
    ColdMonths==5L&MinimumColdMonthCoverage>=.90]
  annual[,ZeroMeaning:=ifelse(SnowHours==0,'no_temperature_consistent_snow_code_in_sample','snow_code_present')]
  monthly[,Variant:=variant]
  hc <- a[,.(ExpectedHours=.N,SelectedHours=sum(Selected),WeatherCodeHours=sum(HasWX,na.rm=TRUE),
    SnowHours=sum(CredibleSnow,na.rm=TRUE)),by=.(Year,Month,Hour)];hc[,Variant:=variant]
  dates[[variant]] <- a[CredibleSnow==TRUE,.(SnowHours=.N,FirstNominal=min(NominalEST),LastNominal=max(NominalEST),
    MinimumTemperatureC=min(TemperatureC),MaximumTemperatureC=max(TemperatureC)),by=.(Variant,Year,Date)]
  annuals[[variant]] <- annual;monthlies[[variant]] <- monthly;hourly_coverage[[variant]] <- hc;datasets[[variant]] <- a
}
annual <- rbindlist(annuals);monthly <- rbindlist(monthlies)
fwrite(annual,file.path(out,'annual_snow_counts_coverage.csv'))
fwrite(monthly,file.path(out,'monthly_snow_counts_coverage.csv'))
fwrite(rbindlist(hourly_coverage),file.path(out,'year_month_hour_coverage.csv'))
dates <- rbindlist(dates);fwrite(dates,file.path(out,'snow_dates_selected_reports.csv'))
fwrite(annual[Variant=='primary'],file.path(out,'primary_annual_snow_counts.csv'))
conflicts <- merge(d[SnowCodeTemperatureConflict==TRUE,.(RawRow,DATE,ActualEST,TempC,dew_point_temperature,
  wet_bulb_temperature)],datasets$primary[Selected==TRUE,.(RawRow,PrimaryNominal=NominalEST)],by='RawRow',all.x=TRUE)
fwrite(conflicts,file.path(out,'snow_code_temperature_conflicts.csv'),na='')
if(file.exists(file.path(out,'validation_manifest.json'))) {
  check <- system2('python3',shQuote(file.path(code,'validate_snow_metars.py')),stdout=TRUE,stderr=TRUE)
  if(!is.null(attr(check,'status')))stop(paste(check,collapse='\n'))
  cat(paste(check,collapse='\n'),'\n')
}

fits <- list();curves <- list();influence <- list()
count_fit <- function(z,metric,variant,lag=4L,label='Main') {
  z <- z[order(Year)];stopifnot(nrow(z)>=20L,sum(z[[metric]])>0)
  f <- fit_count(z$Year,z[[metric]],z$SelectedHours,8766)
  r <- summarize_fit(f,lag)
  fits[[length(fits)+1L]] <<- cbind(data.table(Variant=variant,Measure=metric,Lag=lag,Comparison=label),r$row)
  if(lag==4L&&label=='Main')curves[[length(curves)+1L]] <<- cbind(
    data.table(Variant=variant,Measure=metric),r$curve)
  invisible(f)
}
for(variant in variants)for(metric in c('SnowHours','AcceptedSnowHours','BroadSnowHours'))
  count_fit(annual[Variant==variant&TrendEligible==TRUE],metric,variant)
p <- annual[Variant=='primary'&TrendEligible==TRUE]
for(lag in c(1L,8L))count_fit(p,'SnowHours','primary',lag)
for(year in p[SnowHours>0]$Year) {
  f <- fit_count(p[Year!=year]$Year,p[Year!=year]$SnowHours,p[Year!=year]$SelectedHours,8766)
  influence[[as.character(year)]] <- cbind(data.table(OmittedYear=year),summarize_fit(f,4L)$row)
}
influence <- rbindlist(influence);fwrite(influence,file.path(out,'leave_one_positive_year_out.csv'))
trends <- rbindlist(fits);fwrite(trends,file.path(out,'recorded_snow_hour_trends.csv'))
curves <- rbindlist(curves);fwrite(curves,file.path(out,'recorded_snow_hour_fits.csv'))
# Year is the unit; annual any-snow logistic regression is supporting, not a
# separate assumption that snow hours within a storm are independent trials.
z <- p[order(Year)];X <- cbind(Intercept=1,Decade=(z$Year-2000)/10);y <- as.integer(z$SnowHours>0)
logistic <- glm.fit(X,y,family=binomial());stopifnot(logistic$converged)
mu <- logistic$fitted.values; bread <- solve(crossprod(X*sqrt(mu*(1-mu))))
cov <- bread%*%hac_meat(X*(y-mu),z$Year,4L)%*%bread
b <- unname(coef(logistic)[2]);se <- sqrt(cov[2,2])
any_trend <- data.table(Years=nrow(z),SnowYears=sum(y),OddsRatioPerDecade=exp(b),
  Lower=exp(b-qnorm(.975)*se),Upper=exp(b+qnorm(.975)*se),P=2*pnorm(-abs(b/se)))
fwrite(any_trend,file.path(out,'any_snow_year_logistic_trend.csv'))
blocks <- annual[Year>=1962&Year<=2025,.(Years=.N,EligibleYears=sum(TrendEligible),
  SnowYears=sum(SnowHours>0),ZeroReportYears=sum(SnowHours==0),SnowHours=sum(SnowHours),
  AcceptedSnowHours=sum(AcceptedSnowHours),SelectedHours=sum(SelectedHours),
  HoursPer100000Selected=1e5*sum(SnowHours)/sum(SelectedHours)),
  by=.(Variant,Period=ifelse(Year<=1993,'1962-1993','1994-2025'))]
fwrite(blocks,file.path(out,'equal_32_year_blocks.csv'))

stopifnot(all(annual$SnowHours<=annual$AcceptedSnowHours),all(annual$SnowHours<=annual$BroadSnowHours),
  all(annual$AcceptedSnowHours<=annual$RawSnowHours),all(annual$WeatherCodeHours<=annual$SelectedHours),
  all(annual$BlankWeatherCodeHours+annual$WeatherCodeHours==annual$SelectedHours),
  all(annual[,sum(SnowHours),by=Variant]$V1==dates[,sum(SnowHours),by=Variant]$V1),
  nrow(d[AcceptedSnow==TRUE])==sum(raw_counts$AcceptedSnowRecords),
  all(annual[PartialYear==TRUE]$TrendEligible==FALSE))
verification <- list(raw_snapshot_hash_verified=TRUE,selected_input_hashes_frozen=TRUE,
  codebook_and_design_hashed=TRUE,namespace_and_source_QC_tests_passed=TRUE,
  duplicated_weather_channels_not_double_counted=TRUE,previous_selected_timestamps_preserved=TRUE,
  exact_temperature_and_raw_row_matches_verified=TRUE,full_calendar_denominators_verified=TRUE,
  blank_weather_fields_separately_counted=TRUE,source_code_and_physical_screen_sensitivities_saved=TRUE,
  day_year_hour_count_identities_verified=TRUE,partial_years_excluded_from_models=TRUE,
  all_outputs_Git_ignored_and_untracked=TRUE)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(raw_sha256=jsonlite::fromJSON(inputs[['selection_manifest']])$raw_file_sha256,
  input_md5=as.list(setNames(hashes$MD5,hashes$Key)),clock='fixed EST, UTC-5',
  physical_screen='not-rejected valid temperature <=10 C; retained source-code counts also saved',
  documentation_url='https://www.ncei.noaa.gov/oa/global-historical-climatology-network/hourly/doc/ghcnh-present-weather-elements.pdf',
  validation_manifest_md5=if(file.exists(file.path(out,'validation_manifest.json')))
    unname(tools::md5sum(file.path(out,'validation_manifest.json'))) else NULL,
  code_md5=as.list(tools::md5sum(file.path(code,c('snow_reports.R','snow_rules.R','render_snow_reports.R','validate_snow_metars.py'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
source(file.path(code,'render_snow_reports.R'))
cat('\nPrimary annual snow counts:\n');print(annual[Variant=='primary'&(SnowHours>0|AcceptedSnowHours>0),
  .(Year,RawSnowHours,AcceptedSnowHours,SnowHours,SnowDays,SnowCodeConflicts,TrendEligible)])
cat('\nEqual blocks:\n');print(blocks[Variant=='primary'])
cat('\nTrends:\n');print(trends[Variant=='primary'&Lag==4,.(Measure,N,Estimate,Lower,Upper,P)])
