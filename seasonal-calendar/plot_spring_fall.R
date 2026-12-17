#!/usr/bin/env Rscript
# Calendar means only: no peak dates, regressions or extrema searches.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
out <- file.path(repo,'local-data/temperature-calendar-seasons/spring-fall-epochs-v1')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
inputs <- c(primary=file.path(repo,'extension-2026/data/airport_daily_analysis.csv'),
  previous_manifest=file.path(repo,'winter-warming/data/source_manifest.csv'),
  native=file.path(out,'source/USW00093805.dly'),
  native_manifest=file.path(out,'source/download_manifest.json'),
  previous_native=file.path(repo,'local-data/daily-weather/ghcnd-2026-12-15/USW00093805.dly'),
  previous_native_manifest=file.path(repo,'local-data/daily-weather/ghcnd-2026-12-15/download_manifest.json'),
  methods=file.path(repo,'winter-warming/calendar_minimum_methods.R'))
stopifnot(all(file.exists(inputs)))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
manifest <- file.path(out,'input_manifest.csv')
if(file.exists(manifest)) {
  old <- fread(manifest);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else fwrite(hashes,manifest)
prior <- fread(inputs[['previous_manifest']])
stopifnot(all(unname(tools::md5sum(file.path(repo,prior$Path)))==prior$MD5))
py <- paste('import pathlib,hashlib,json,sys;',
  'p=pathlib.Path(sys.argv[1]);m=json.loads(p.read_text());',
  'a=m.get("files",[m]);',
  'assert all(hashlib.sha256((p.parent/v["file"]).read_bytes()).hexdigest()==v["sha256"] for v in a)')
for(f in inputs[c('native_manifest','previous_native_manifest')]) {
  check <- system2('python3',c('-c',shQuote(py),shQuote(f)),stdout=TRUE,stderr=TRUE)
  if(!is.null(attr(check,'status')))stop(paste(check,collapse='\n'))
}
source(inputs[['methods']])
PERIODS <- c('1962-1991','1997-2026')
YEARS <- c(1962:1991,1997:2026)
parse_raw <- function(path) {
  lines <- readLines(path)
  lines <- lines[substr(lines,18,21) %in% c('TMIN','TMAX') & as.integer(substr(lines,12,15)) %in% YEARS]
  rbindlist(lapply(lines,function(s) {
    first <- as.Date(paste0(substr(s,12,15),'-',substr(s,16,17),'-01'))
    n <- as.integer(seq(first,by='month',length.out=2L)[2]-first);i <- 22L+8L*(seq_len(n)-1L)
    data.table(DATE=first+seq_len(n)-1L,Element=substr(s,18,21),
      TenthsC=as.integer(substring(s,i,i+4L)),MFlag=substring(s,i+5L,i+5L),
      QFlag=substring(s,i+6L,i+6L),SFlag=substring(s,i+7L,i+7L))
  }))
}
raw <- parse_raw(inputs[['native']]);old_raw <- parse_raw(inputs[['previous_native']])
stopifnot(!anyDuplicated(raw[,.(DATE,Element)]))
revisions <- merge(old_raw,raw,by=c('DATE','Element'),suffixes=c('Old','New'))
revisions <- revisions[TenthsCOld!=TenthsCNew|MFlagOld!=MFlagNew|QFlagOld!=QFlagNew|SFlagOld!=SFlagNew]
fwrite(revisions,file.path(out,'native_changes_since_dec15.csv'))
raw[,`:=`(Valid=TenthsC!=-9999L&QFlag==' ',Year=as.integer(format(DATE,'%Y')),MonthDay=format(DATE,'%m-%d'))]
raw[,RoundedF:=fifelse(Valid,floor(TenthsC*.18+32+.5),NA_real_)]
primary <- fread(inputs[['primary']]);primary[,DATE:=as.Date(DATE)]
stopifnot(max(primary$DATE)==as.Date('2026-10-18'))
primary <- melt(primary,id.vars=c('DATE','source'),measure.vars=c('TMIN','TMAX'),
  variable.name='Element',value.name='PrimaryF')
daily <- merge(raw,primary,by=c('DATE','Element'),all.x=TRUE)
daily[,ValueF:=fifelse(DATE<=as.Date('2026-10-18'),PrimaryF,RoundedF)]
daily[,ValueSource:=fifelse(DATE<=as.Date('2026-10-18'),source,'New QC-passing native observation, rounded Fahrenheit')]
daily[,Period:=fifelse(Year<=1991,PERIODS[1],PERIODS[2])]
stopifnot(all(daily[DATE>as.Date('2026-10-18')&is.finite(ValueF),Valid]))
seasons <- list(Spring=c('03-01','05-31','02-14','06-15'),Fall=c('09-01','11-30','08-17','12-15'))
curves <- list();audits <- list();coverage <- list();notes <- list()
for(season in names(seasons)) {
  s <- seasons[[season]]
  ref <- data.table(RefDate=seq(as.Date(paste0('2001-',s[3])),as.Date(paste0('2001-',s[4])),by='day'))
  ref[,`:=`(MonthDay=format(RefDate,'%m-%d'),Position=.I)]
  target <- which(ref$MonthDay>=s[1]&ref$MonthDay<=s[2])
  expected <- if(season=='Spring')92L else 91L
  stopifnot(length(target)==expected)
  grid <- CJ(Year=YEARS,MonthDay=ref$MonthDay,Element=c('TMIN','TMAX'))
  grid <- merge(grid,daily,by=c('Year','MonthDay','Element'),all.x=TRUE)
  stopifnot(nrow(grid)==60L*nrow(ref)*2L,!anyNA(grid$DATE))
  grid[,InSeason:=MonthDay>=s[1]&MonthDay<=s[2]]
  grid[,Season:=season]
  audits[[season]] <- grid
  coverage[[season]] <- grid[,.(ExpectedSeasonDays=expected,
    ValidSeasonDays=sum(InSeason&is.finite(ValueF)),
    ProviderValidSeasonDays=sum(InSeason&Valid),
    MissingPadding=paste(as.character(DATE[!InSeason&!is.finite(ValueF)]),collapse=';')),
    by=.(Season,Period,Year,Element)]
  stopifnot(all(coverage[[season]]$ValidSeasonDays==expected))
  for(period in PERIODS)for(element in c('TMIN','TMAX')) {
    z <- merge(grid[Period==period&Element==element],ref,by='MonthDay')
    wide <- dcast(z,Position~Year,value.var='ValueF')
    mat <- as.matrix(wide[,setdiff(names(wide),'Position'),with=FALSE])
    stopifnot(ncol(mat)==30L)
    count <- rowSums(is.finite(mat));mean_f <- rowMeans(mat)
    stopifnot(all(count[target]==30L),all(is.finite(mean_f[target])))
    raw_curve <- calendar_curve(mean_f,target,1L)[,1]
    # NA windows remain NA; no partial-year means or shortened smoothing windows.
    smooth <- as.numeric(stats::filter(mean_f,rep(1/31,31),sides=2))[target]
    independently <- rowMeans(sapply(seq_len(30L),function(j)
      as.numeric(stats::filter(mat[,j],rep(1/31,31),sides=2))[target]))
    ok <- is.finite(smooth)
    stopifnot(identical(is.finite(smooth),is.finite(independently)),
      max(abs(smooth[ok]-independently[ok]))<1e-10)
    for(width in c(1L,31L))curves[[length(curves)+1L]] <- data.table(Season=season,
      Period=period,Element=element,WindowDays=width,RefDate=ref$RefDate[target],
      MeanF=if(width==1L)raw_curve else smooth,ValuesPerCalendarDate=30L)
    notes[[length(notes)+1L]] <- data.table(Season=season,Period=period,Element=element,
      SmoothedStart=as.character(min(ref$RefDate[target][ok])),
      SmoothedEnd=as.character(max(ref$RefDate[target][ok])))
  }
}
curves <- rbindlist(curves);audits <- rbindlist(audits);coverage <- rbindlist(coverage);notes <- rbindlist(notes)
fwrite(curves,file.path(out,'calendar_temperature_curves.csv'))
fwrite(audits,file.path(out,'daily_source_audit.csv'))
fwrite(coverage,file.path(out,'seasonal_coverage.csv'))
fwrite(notes,file.path(out,'smoothing_coverage.csv'))
fwrite(audits[!Valid&is.finite(ValueF)],file.path(out,'inherited_repairs_and_padding_audit.csv'))
colors <- setNames(c('#17647b','#b25d3c'),PERIODS)
for(season in names(seasons)) {
  d <- curves[Season==season]
  # The shared scale also permits direct comparison of the spring and fall plots.
  p <- ggplot()+
    geom_line(data=d[WindowDays==1L],aes(RefDate,MeanF,color=Period,group=interaction(Period,Element)),alpha=.3,linewidth=.45)+
    geom_line(data=d[WindowDays==31L&is.finite(MeanF)],aes(RefDate,MeanF,color=Period,group=interaction(Period,Element)),linewidth=1.1)+
    scale_color_manual(values=colors)+
    scale_x_date(date_breaks='2 weeks',date_labels='%b %d',expand=expansion(mult=c(.015,.015)))+
    scale_y_continuous(limits=c(35,95),breaks=seq(35,95,10))+
    labs(title=paste('Tallahassee airport:',tolower(season),'calendar-average temperatures'),
      subtitle='Average daily highs and lows; 1962-1991 versus 1997-2026 (30 years each)',
      x='Calendar date',y='Average temperature (°F)',color='Years',
      caption=paste0('Thin lines: raw calendar-day means. Thick lines: centered 31-day means. Each calendar date averages 30 years.\n',
        if(season=='Fall')'Recent 31-day curves end November 27: December 13-15 padding is not yet available.' else
          'February and June observations supply complete centered-window support.'))+
    theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
  # Place labels alongside the respective extrema without adding date estimates.
  x <- min(d$RefDate)+2L
  p <- p+annotate('text',x=x,y=c(94,38),label=c('Average daily high','Average daily low'),
    hjust=0,size=3.4,color='#444444')
  ggsave(file.path(out,paste0(tolower(season),'_calendar_temperatures.png')),p,width=10.5,height=6.5,
    dpi=180,bg='white',device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
}
jsonlite::write_json(list(all_source_hashes_verified=TRUE,all_60_years_per_season_complete=TRUE,
  raw_calendar_means_all_have_30_paired_values=TRUE,common_calendar_excludes_feb29=TRUE,
  centered_smoothing_independently_verified=TRUE,no_partial_cohort_or_shortened_window_smoothing=TRUE,
  all_outputs_git_ignored_and_untracked=TRUE,input_md5=as.list(setNames(hashes$MD5,hashes$Key)),
  renderer_md5=unname(tools::md5sum(file.path(code,'plot_spring_fall.R')))),
  file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(c('# Spring and fall calendar-temperature curves','',
  'Two airport-based calendar comparisons: spring (March-May) and fall (September-November), 1962-1991 versus 1997-2026. Every plotted raw calendar mean has 30 daily highs or lows. February 29 is excluded from spring smoothing support, matching the earlier common-calendar convention.','',
  'Both plots use the earlier blue/recent orange colors, thin raw means and thick centered 31-day means. Highs and lows share a Fahrenheit axis; spring and fall also use identical vertical limits. No warmest/coolest date, trend model or significance estimate is computed.','',
  'The preserved continuity series is retained through October 18, 2026, then extended for this separate product with QC-passing native GHCN-Daily observations rounded to integer Fahrenheit. Sources and prior analyses are not altered. Source hashes, daily flags, coverage and native changes since the December 15 snapshot are saved.','',
  'Spring 2026 has all 92 paired days; fall 2026 has all 91 paired days. The inherited October 8, 2002 low of 69 F (copied from the preceding day in the original study) remains in the primary series. Three inherited August 2025 values occur only in fall smoothing padding and remain documented in the audit. No new missing temperature is repaired.','',
  'The fresh snapshot has paired data through December 12, 2026. Thus recent fall 31-day curves stop November 27; the raw curves continue through November 30. Missing December 13-15 padding is not estimated, averaged over fewer years, or replaced with shorter windows. Earlier fall and both spring smoothed curves cover the whole season.','',
  'These are descriptive airport-based period means, not homogenized citywide normals. All new observations, curves, audits and figures remain in Git-ignored local-data/temperature-calendar-seasons/spring-fall-epochs-v1/.','',
  '![Spring](spring_calendar_temperatures.png)','',
  '![Fall](fall_calendar_temperatures.png)','',
  'Reproduce with `Rscript seasonal-calendar/plot_spring_fall.R` after restoring the frozen local source snapshot. See input_manifest.csv, source/download_manifest.json, verification.json, daily_source_audit.csv and seasonal_coverage.csv.'),file.path(out,'REPORT.md'))
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
print(coverage[Year==2026]);print(notes)
