#!/usr/bin/env Rscript
# Seasonal directional frequencies at the previously selected fixed wind hours.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
args <- commandArgs(TRUE)
season <- if(!length(args))'summer' else sub('^--season=','',args)
stopifnot(length(season)==1L,season %in% c('spring','summer','fall','winter'),
  !length(args)||identical(args,paste0('--season=',season)))
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15')
out <- file.path(root,'wind-roses-v1',season);dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
verify <- system2('python3',shQuote(file.path(code,'download.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verify,'status')))stop(paste(verify,collapse='\n'))
inputs <- c(selected=file.path(root,'wind-calendar-v1/fixed_hour_wind_sensitivity.csv.gz'),
  wind_manifest=file.path(root,'wind-calendar-v1/analysis_manifest.json'),
  wind_checks=file.path(root,'wind-calendar-v1/verification.json'),
  wind_code=file.path(code,'wind_calendar.R'),source_manifest=file.path(root,'download_manifest.json'),
  documentation=file.path(root,'ghcnh_DOCUMENTATION.txt'),methods=file.path(code,'selection_rules.R'))
stopifnot(all(file.exists(inputs)),all(unlist(jsonlite::fromJSON(inputs[['wind_checks']]))),
  jsonlite::fromJSON(inputs[['wind_manifest']])$code_md5==unname(tools::md5sum(inputs[['wind_code']])))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)) {
  old <- fread(mf);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else fwrite(hashes,mf)
source(inputs[['methods']])
s <- fread(inputs[['selected']],colClasses=list(character=c('ActualUTC','NominalDate')))
s[,`:=`(NominalDate=as.Date(NominalDate),
  Year=as.integer(substr(NominalDate,1,4)),Month=as.integer(substr(NominalDate,6,7)))]
months <- switch(season,spring=3:5,summer=6:8,fall=9:11,winter=c(12L,1L,2L))
s <- s[Month %in% months]
s[,SeasonYear:=Year+as.integer(season=='winter'&Month==12L)]
first_year <- if(season %in% c('summer','fall'))1961L else 1962L
s <- s[SeasonYear>=first_year&SeasonYear<=2026L]
stopifnot(!anyDuplicated(s$TargetEpoch),!anyDuplicated(s$RawRow),all(abs(s$OffsetMinutes)<=15),
  !any(s$ReportType %in% c('FM16','SAOSP')),all(is.finite(s$ValueMS)&s$ValueMS>=0))
cols <- c('DATE','wind_speed',as.vector(outer('wind_direction',c('','_Quality_Code','_Measurement_Code',
  '_Source_Code','_Report_Type','_Source_Station_ID'),paste0)))
cat('Reading direction and provenance at selected wind timestamps...\n');flush.console()
raw <- fread(file.path(root,'GHCNh_USW00093805_por.psv'),sep='|',select=cols,colClasses='character',
  na.strings=NULL,quote='',showProgress=FALSE)
raw <- raw[s$RawRow]
stopifnot(all(raw$DATE==s$ActualUTC),all(as.numeric(raw$wind_speed)==s$ValueMS))
setnames(raw,c('DATE','wind_speed'),c('SourceUTC','SourceWindMS'))
s <- cbind(s,raw)
q <- temperature_qc(s$wind_direction,s$wind_direction_Quality_Code,s$wind_direction_Source_Code)
s[,`:=`(DirectionDegrees=q$celsius,DirectionQCStatus=q$status)]
s[,Category:=fifelse(ValueMS==0,'Calm','Direction unavailable/rejected')]
s[ValueMS>0&wind_direction_Measurement_Code=='V'&DirectionQCStatus=='not_rejected',Category:='Variable']
s[ValueMS>0&wind_direction_Measurement_Code!='V'&DirectionQCStatus=='not_rejected'&
  DirectionDegrees>0&DirectionDegrees<=360&!wind_direction_Report_Type %in% c('FM16','SAOSP'),Category:='Directional']
compass <- c('N','NNE','NE','ENE','E','ESE','SE','SSE','S','SSW','SW','WSW','W','WNW','NW','NNW')
sector_index <- function(degrees)as.integer(floor(((degrees+11.25)%%360)/22.5))
stopifnot(identical(sector_index(c(360,90,180,270,11.249,11.25,348.75)),c(0L,4L,8L,12L,0L,1L,0L)))
s[,Sector:=NA_integer_];s[Category=='Directional',Sector:=sector_index(DirectionDegrees)]
n <- nrow(s)
categories <- s[,.N,by=Category];categories[,Percent:=100*N/n]
counts <- s[Category=='Directional',.N,by=Sector]
rose <- merge(data.table(Sector=0:15,Direction=compass),counts,by='Sector',all.x=TRUE,sort=TRUE)
rose[is.na(N),N:=0L];rose[,Percent:=100*N/n]
stopifnot(sum(categories$N)==n,abs(sum(categories$Percent)-100)<1e-10,
  sum(rose$N)==sum(s$Category=='Directional'),!any(s[Category=='Calm',ValueMS]!=0))
coverage <- rbindlist(lapply(first_year:2026,function(year) {
  first <- as.Date(sprintf('%d-%s',if(season=='winter')year-1L else year,
    switch(season,spring='03-01',summer='06-01',fall='09-01',winter='12-01')))
  end <- as.Date(sprintf('%d-%s',year,switch(season,spring='06-01',summer='09-01',fall='12-01',winter='03-01')))
  z <- s[SeasonYear==year]
  data.table(SeasonYear=year,ExpectedHours=as.integer(end-first)*24L,SelectedHours=nrow(z),
    CalmHours=sum(z$Category=='Calm'),DirectionalHours=sum(z$Category=='Directional'),
    VariableHours=sum(z$Category=='Variable'),UnavailableDirectionHours=sum(z$Category=='Direction unavailable/rejected'))
}))
coverage[,Coverage:=SelectedHours/ExpectedHours]
stopifnot(sum(coverage$SelectedHours)==n,all(coverage$SelectedHours<=coverage$ExpectedHours))
fwrite(rose,file.path(out,'wind_direction_frequencies.csv'))
fwrite(categories,file.path(out,'wind_category_percentages.csv'))
fwrite(coverage,file.path(out,'hourly_coverage_by_season_year.csv'))
fwrite(s,file.path(out,'selected_hourly_wind_and_direction.csv.gz'))
fwrite(s[,.N,by=.(Category,DirectionQCStatus,wind_direction_Quality_Code,
  wind_direction_Source_Code,wind_direction_Report_Type,wind_direction_Measurement_Code)],
  file.path(out,'direction_quality_inventory.csv'))
pct <- function(category)sum(categories[Category==category,Percent])
calm <- pct('Calm');variable <- pct('Variable');unavailable <- pct('Direction unavailable/rejected')
rose[,Direction:=factor(Direction,levels=compass)]
radial_max <- ceiling(max(rose$Percent)/2)*2
hole <- radial_max*.32
title_season <- paste0(toupper(substr(season,1,1)),substr(season,2,nchar(season)))
season_months <- switch(season,spring='March-May',summer='June-August',fall='September-November',winter='December-February')
period_label <- if(season=='winter')'Winters ending 1962-2026' else sprintf('%d-2026',first_year)
polar_xy <- function(radius,degrees)data.table(x=radius*sin(degrees*pi/180),y=radius*cos(degrees*pi/180))
stopifnot(max(abs(as.matrix(polar_xy(1,c(0,90,180,270)))-
  cbind(c(0,1,0,-1),c(1,0,-1,0))))<1e-10)
petals <- rbindlist(lapply(seq_len(nrow(rose)),function(i) {
  angle <- seq(rose$Sector[i]*22.5-9.9,rose$Sector[i]*22.5+9.9,length.out=41L)
  rbind(polar_xy(hole+rose$Percent[i],angle),polar_xy(hole,rev(angle)))[,Sector:=rose$Sector[i]]
}))
rings <- rbindlist(lapply(seq(0,radial_max,2),function(v)polar_xy(hole+v,seq(0,360,length.out=361L))[,Percent:=v]))
spokes <- cbind(polar_xy(hole,0:15*22.5),setNames(polar_xy(hole+radial_max,0:15*22.5),c('xend','yend')))
labels <- polar_xy(hole+radial_max+.7,0:15*22.5);labels[,Direction:=compass]
ring_labels <- polar_xy(hole+seq(2,radial_max,2),rep(11.25,radial_max/2));ring_labels[,Label:=paste0(seq(2,radial_max,2),'%')]
p <- ggplot()+
  geom_path(data=rings,aes(x,y,group=Percent),color='#dddddd',linewidth=.4)+
  geom_segment(data=spokes,aes(x,y,xend=xend,yend=yend),color='#dddddd',linewidth=.35)+
  geom_polygon(data=petals,aes(x,y,group=Sector),fill='#17647b',color='white',linewidth=.4)+
  geom_label(data=ring_labels,aes(x,y,label=Label),fill='white',color='#666666',size=3,
    label.size=0,label.padding=grid::unit(.08,'lines'))+
  geom_text(data=labels,aes(x,y,label=Direction),size=3.8,color='#333333')+
  annotate('text',x=0,y=0,label=sprintf('Calm\n%.1f%%',calm),size=5.2,lineheight=1.05,fontface='bold',color='#333333')+
  coord_equal(xlim=c(-1,1)*(hole+radial_max+1.4),ylim=c(-1,1)*(hole+radial_max+1.4),expand=FALSE,clip='off')+
  labs(title=paste('Tallahassee airport:',tolower(title_season),'wind direction'),
    subtitle=paste0(season_months,' | ',period_label,' | One observation per fixed hour'),x=NULL,y=NULL,
    caption=sprintf(paste0('Petals show where the wind comes FROM, in 16 compass sectors; radial length measures frequency.\n',
      'Percentages use all %s selected wind hours: calm %.1f%%; variable %.1f%%; direction unavailable/rejected %.2f%%.\n',
      'Wind-hour coverage: %.1f%%. Calms are reported zero wind speed. Explicit specials excluded; no missing hours filled.'),
      format(n,big.mark=','),calm,variable,unavailable,100*n/sum(coverage$ExpectedHours)))+
  theme_void(base_size=12)+theme(
    plot.title=element_text(face='bold',size=17),plot.subtitle=element_text(size=11),
    plot.caption=element_text(size=9,hjust=.5),plot.margin=margin(16,24,12,24))
ggsave(file.path(out,paste0(season,'_wind_rose.png')),p,width=8.5,height=8.5,dpi=200,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
jsonlite::write_json(list(season=season,season_months=months,first_season_year=first_year,last_season_year=2026L,
  expected_hours=sum(coverage$ExpectedHours),selected_hours=n,calm_percent=calm,
  variable_percent=variable,unavailable_direction_percent=unavailable,
  denominator='All selected QC-accepted sustained-wind hours, including calm, variable and unavailable direction',
  direction='Meteorological FROM true north; clockwise, 16 sectors centered on compass points',
  calm_definition='Reported sustained wind speed equals zero m/s',
  input_md5=as.list(setNames(hashes$MD5,hashes$Key)),code_md5=unname(tools::md5sum(file.path(code,'wind_rose.R')))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(source_and_prior_code_hashes_verified=TRUE,original_raw_rows_and_wind_values_verified=TRUE,
  one_unique_observation_per_hour_verified=TRUE,complete_calendar_season_opportunities_verified=TRUE,
  independent_direction_qc_applied=TRUE,calm_variable_and_unavailable_not_assigned_to_north=TRUE,
  north_wrap_and_sector_boundaries_verified=TRUE,directional_and_other_categories_sum_to_all_selected_hours=TRUE,
  all_products_git_ignored_and_untracked=TRUE),file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(c(paste0('# ',title_season,' wind rose'),'',
  sprintf('%s, %s: %s selected sustained-wind hours out of %s expected (%.2f%% coverage).',
    season_months,period_label,format(n,big.mark=','),format(sum(coverage$ExpectedHours),big.mark=','),
    100*n/sum(coverage$ExpectedHours)),'',
  sprintf('![Wind rose](%s_wind_rose.png)',season),'',
  sprintf('Calm: %.2f%%. Variable direction: %.2f%%. Unavailable or rejected direction: %.2f%%.',calm,variable,unavailable),'',
  'The blue petals give percentages of all selected wind hours in 16 compass sectors, with north at the top and directions increasing clockwise. Directions indicate where the wind comes from, relative to true north. Petal length, rather than area, encodes percentage; its zero baseline is the inner circle.','',
  'Calm means an accepted sustained-wind value of zero m/s, including zero values without an explicit C measurement code. Calm direction may be missing or encoded 999 and is not treated as north. Noncalm variable-direction reports are kept separately; other unavailable, out-of-range, QC-rejected or explicit-special directions are excluded from petals but retained in the denominator. Petal percentages plus calm/variable/unavailable percentages sum to 100%. No speed categories or gusts are plotted.','',
  'This uses exactly the prior fixed-hour wind selection: nearest accepted wind-speed report within 15 minutes of a nominal fixed-EST (UTC-5) hour, excluding explicit FM16/SAOSP specials, with ties based on timing and provenance. The selected original raw rows supply direction and its separate source-aware quality screen. Availability of direction never determines which wind report is selected. These harmonized rows can carry variable-specific sources and report types.','',
  'All observed eligible hours within the completed calendar seasons are pooled, including hours from incompletely observed days or seasons; there is no daily-maximum completeness filter or imputation. Missing hours do not enter percentages. Each reported hour has equal weight, so observing-era or month/hour coverage differences remain possible influences. Only complete calendar-season opportunities are included; incomplete boundary spring/winter seasons are omitted.','',
  'These are airport-based descriptive frequencies, not a homogenized regional wind climatology. Instruments, calm thresholds, direction reporting and exposure can change over time. Earlier snapshots and wind products remain unchanged.','',
  'Direction reports are rounded at differing resolutions, commonly 10 degrees. The 16-sector bins can therefore show rounding-related heaping, especially at cardinal directions; this prototype does not add artificial angular jitter or infer unreported precision.','',
  sprintf('Run `Rscript hourly-coverage/wind_rose.R --season=%s`. All generated files remain Git-ignored in local-data/hourly-weather/ghcnh-2026-12-15/wind-roses-v1/%s/.',season,season)),file.path(out,'REPORT.md'))
print(categories);print(rose)
