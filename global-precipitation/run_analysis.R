#!/usr/bin/env Rscript
# Land precipitation counterparts, matching the temperature-antipode design.
for(p in c('data.table','ggplot2','jsonlite','ncdf4','maps'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
code <- dirname(normalizePath(sub('^--file=','',grep('^--file=',commandArgs(),value=TRUE))));repo <- dirname(code)
stopifnot(!length(commandArgs(TRUE)))
root <- file.path(repo,'local-data/global-precipitation/gpcc-2026-12-23');out <- file.path(root,'antipode-v1')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
checked <- system2('python3',shQuote(file.path(code,'download.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(checked,'status')))stop(paste(checked,collapse='\n'))
old <- file.path(repo,'local-data/daily-weather/ghcnd-2026-12-15/annual-rainfall-v1')
prior <- jsonlite::fromJSON(file.path(old,'input_manifest.json'))
py <- paste('import pathlib,hashlib,json,sys;',
  'm=json.loads(pathlib.Path(sys.argv[1]).read_text());',
  'assert all(hashlib.sha256(pathlib.Path(v["path"]).read_bytes()).hexdigest()==v["sha256"] for v in m.values())')
v <- system2('python3',c('-c',shQuote(py),shQuote(file.path(old,'input_manifest.json'))),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(v,'status')))stop(paste(v,collapse='\n'))
stopifnot(all(unlist(jsonlite::fromJSON(file.path(old,'verification.json')))))
inputs <- c(source_manifest=file.path(root,'source/download_manifest.json'),
  monthly=file.path(old,'monthly_precipitation_totals_coverage.csv'),daily=file.path(old,'daily_precipitation_audit.csv'),
  previous_manifest=file.path(old,'input_manifest.json'),
  previous_analysis=file.path(old,'analysis_manifest.json'),
  gauge_history=file.path(old,'precipitation_equipment_history.csv'),
  station_inventory=file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15/ghcnh-station-list.txt'))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)){f <- fread(mf);stopifnot(identical(f$Key,hashes$Key),identical(f$MD5,hashes$MD5))}else fwrite(hashes,mf)
monthly <- fread(inputs[['monthly']])[Year>=1962&Year<=2025]
local <- monthly[Variant=='Primary'];setorder(local,Year,Month)
stopifnot(nrow(local)==768L,!anyDuplicated(local[,.(Year,Month)]))
# Independent daily aggregation checks complete totals, integer units and coverage.
daily <- fread(inputs[['daily']],select=c('Year','Month','PrimaryValid','PrimaryTenthsMM'))[Year>=1962&Year<=2025]
ind <- daily[,.(CheckValid=sum(PrimaryValid),CheckMM=if(all(PrimaryValid))sum(PrimaryTenthsMM)/10 else NA_real_),by=.(Year,Month)]
ci <- merge(local,ind,by=c('Year','Month'))
stopifnot(all(ci$CheckValid==ci$ValidDays),max(abs(ci[Complete==TRUE,TotalMM-CheckMM]))<1e-10)
completeyears <- local[,.(CompleteYear=all(Complete)),by=Year][CompleteYear==TRUE,Year]
stopifnot(identical(completeyears,setdiff(1962:2025,2004L)))
local[,`:=`(LocalMM=TotalMM,PrimaryYear=Year %in% completeyears)]
fwrite(local,file.path(out,'local_monthly_precipitation_and_coverage.csv'))
# Read time coordinates from each package rather than assuming file-name dates.
files <- sort(list.files(file.path(root,'source'),pattern='\\.nc$',full.names=TRUE))
stopifnot(length(files)==25L)
mat <- count <- distance <- list();times <- list();attrs <- list()
cat('Reading GPCC precipitation and station-support fields...\n');flush.console()
for(j in seq_along(files)){
  nc <- ncdf4::nc_open(files[j]);lon <- ncdf4::ncvar_get(nc,'lon');lat <- ncdf4::ncvar_get(nc,'lat')
  if(j==1L){longitude <- lon;latitude <- lat}else stopifnot(identical(lon,longitude),identical(lat,latitude))
  units <- ncdf4::ncatt_get(nc,'precip','units')$value;stopifnot(units=='mm/month')
  tu <- ncdf4::ncatt_get(nc,'time','units')$value;stopifnot(startsWith(tu,'hours since '))
  origin <- as.POSIXct(sub('hours since ','',tu,fixed=TRUE),tz='UTC')
  dates <- as.Date(origin+3600*ncdf4::ncvar_get(nc,'time'),tz='UTC')
  tt <- data.table(Date=dates,Year=as.integer(format(dates,'%Y')),Month=as.integer(format(dates,'%m')))
  take <- which(tt$Year>=1962&tt$Year<=2025);stopifnot(length(take)>0)
  ncell <- length(lon)*length(lat)
  readvar <- function(v)t(matrix(ncdf4::ncvar_get(nc,v,collapse_degen=FALSE),nrow=ncell))
  mat[[j]] <- readvar('precip')[take,,drop=FALSE]
  count[[j]] <- readvar('gauge')[take,,drop=FALSE]
  distance[[j]] <- readvar('dist_int')[take,,drop=FALSE]
  times[[j]] <- tt[take];attrs[[basename(files[j])]] <- ncdf4::ncatt_get(nc,0)
  ncdf4::nc_close(nc)
}
Gfull <- do.call(rbind,mat);gauge <- do.call(rbind,count);dist <- do.call(rbind,distance);time <- rbindlist(times)
rm(mat,count,distance);invisible(gc(FALSE))
ord <- order(time$Year,time$Month);time <- time[ord];Gfull <- Gfull[ord,];gauge <- gauge[ord,];dist <- dist[ord,]
stopifnot(nrow(time)==768L,identical(time$Year,local$Year),identical(time$Month,local$Month),
  all(Gfull[is.finite(Gfull)]>=0),!anyDuplicated(time[,.(Year,Month)]))
grid <- as.data.table(expand.grid(Longitude=longitude,Latitude=latitude));grid[,Cell:=.I]
grid[,`:=`(ObservedMonths=colSums(is.finite(Gfull)),
  MonthsWithGauge=colSums(is.finite(gauge)&gauge>0),
  SupportWithin500kmFraction=colSums(is.finite(dist)&dist<=500)/768,
  MedianInterpolationDistanceKm=apply(dist,2,median,na.rm=TRUE),MeanAnnualMM=colMeans(Gfull)*12)]
grid[,CompleteGrid:=ObservedMonths==768L]
initial <- grid[CompleteGrid==TRUE,Cell];Ginitial <- Gfull[,initial,drop=FALSE]
stopifnot(ncol(Ginitial)>500L)
rows <- which(local$PrimaryYear);L <- local$LocalMM[rows];G <- Ginitial[rows,,drop=FALSE];dates <- time[rows]
# Zero-variance dry months cannot define a correlation. Require variability in
# both halves as well, so every candidate can receive a split-period check.
minimum_sd <- rep(Inf,ncol(G))
for(period in c('Full','Early','Late'))for(m in 1:12){
  ix <- which(dates$Month==m&(if(period=='Early')dates$Year<=1993 else if(period=='Late')dates$Year>=1994 else TRUE))
  x <- cbind(1,(dates$Year[ix]-2000)/10)
  sd <- sqrt(colSums(lm.fit(x,G[ix,,drop=FALSE])$residuals^2)/(length(ix)-2))
  minimum_sd <- pmin(minimum_sd,sd)
}
grid[,MinimumMonthPeriodResidualSDMM:=NA_real_];grid[match(initial,Cell),MinimumMonthPeriodResidualSDMM:=minimum_sd]
grid[,Eligible:=CompleteGrid&is.finite(MinimumMonthPeriodResidualSDMM)&MinimumMonthPeriodResidualSDMM>1e-6]
fwrite(grid,file.path(out,'grid_coverage_variability_and_station_support.csv'))
keep <- which(grid$Eligible);grid <- grid[Eligible==TRUE];Gfull <- Gfull[,keep,drop=FALSE]
G <- Gfull[rows,,drop=FALSE];stopifnot(all(is.finite(Gfull)),all(is.finite(L)))
rm(gauge,dist,Ginitial);invisible(gc(FALSE))
metrics <- c(setNames(lapply(1:12,identity),month.abb),list(YearRound=1:12,DJF=c(12,1,2),MAM=3:5,JJA=6:8,SON=9:11))
normal <- function(x){if(is.null(dim(x)))x/sqrt(sum(x*x)) else sweep(x,2,sqrt(colSums(x*x)),'/')}
fields <- list();norms <- list()
for(period in c('Full','Early','Late','FullQuadratic','FullSqrt','FullSpearman','AvailableMonths')){
  rr <- matrix(NA_real_,12L,ncol(G));ls <- gs <- vector('list',12L)
  for(m in 1:12){
    if(period=='AvailableMonths'){
      ix <- which(time$Month==m&local$Complete);yy <- local$Year[ix];l <- local$LocalMM[ix];g <- Gfull[ix,,drop=FALSE]
    }else{
      ix <- which(dates$Month==m&(if(period=='Early')dates$Year<=1993 else if(period=='Late')dates$Year>=1994 else TRUE))
      yy <- dates$Year[ix];l <- L[ix];g <- G[ix,,drop=FALSE]
    }
    t <- (yy-2000)/10;X <- if(period=='FullQuadratic')cbind(1,t,t*t) else cbind(1,t)
    if(period=='FullSqrt'){l <- sqrt(l);g <- sqrt(g)}
    res <- lm.fit(X,cbind(l,g))$residuals
    stopifnot(max(abs(crossprod(X,res)))<1e-6)
    if(period=='FullSpearman'){
      res <- apply(res,2,rank,ties.method='average');res <- sweep(res,2,colMeans(res),'-')
    }
    ls[[m]] <- normal(res[,1]);gs[[m]] <- normal(res[,-1,drop=FALSE])
    rr[m,] <- as.numeric(crossprod(ls[[m]],gs[[m]]));stopifnot(all(is.finite(rr[m,])))
  }
  if(period=='Full')norms <- list(Local=ls,Grid=gs)
  for(metric in names(metrics))fields[[length(fields)+1L]] <- data.table(Period=period,Metric=metric,Cell=grid$Cell,R=colMeans(rr[metrics[[metric]],,drop=FALSE]))
}
fields <- merge(rbindlist(fields),grid,by='Cell');fwrite(fields,file.path(out,'correlation_fields.csv.gz'))
series <- cbind(data.table(Year=dates$Year,Month=dates$Month),as.data.table(G));setnames(series,c('Year','Month',paste0('Cell',grid$Cell)))
fwrite(series,file.path(out,'primary_gridded_monthly_precipitation_mm.csv.gz'))
fwrite(data.table(Year=dates$Year,Month=dates$Month,LocalMM=L),file.path(out,'primary_local_monthly_precipitation_mm.csv'))
# Domains audit sparse-station and hyperarid minima without hiding them.
domains <- list(AllLand=rep(TRUE,nrow(grid)),BetterSupported=grid$SupportWithin500kmFraction>=.90,NonHyperarid=grid$MeanAnnualMM>=100)
stopifnot(all(vapply(domains,sum,integer(1))>100))
search <- split <- top <- list()
for(metric in names(metrics))for(domain in names(domains)){
  cells <- grid$Cell[domains[[domain]]]
  a <- fields[Period=='Full'&Metric==metric&Cell %in% cells][order(R,Cell)];winner <- copy(a[1])
  winner[,Domain:=domain]
  sensitivity_specs <- c(EarlyR='Early',LateR='Late',QuadraticR='FullQuadratic',SqrtR='FullSqrt',SpearmanR='FullSpearman',AvailableMonthsR='AvailableMonths')
  for(nm in names(sensitivity_specs)){
    spec <- unname(sensitivity_specs[nm])
    winner[,(nm):=fields[Period==spec&Metric==metric&Cell==winner$Cell,R]]
  }
  search[[length(search)+1L]] <- winner
  top[[length(top)+1L]] <- a[seq_len(min(20L,nrow(a)))][,Domain:=domain]
  for(train in c('Early','Late')){
    test <- if(train=='Early')'Late' else 'Early'
    best <- fields[Period==train&Metric==metric&Cell %in% cells][order(R,Cell)][1]
    split[[length(split)+1L]] <- data.table(Metric=metric,Domain=domain,Discovery=train,Validation=test,Cell=best$Cell,
      Longitude=best$Longitude,Latitude=best$Latitude,DiscoveryR=best$R,ValidationR=fields[Period==test&Metric==metric&Cell==best$Cell,R])
  }
}
search <- rbindlist(search);split <- rbindlist(split);search[,MapCountry:=maps::map.where('world',Longitude,Latitude)]
fwrite(search,file.path(out,'strongest_negative_candidates.csv'));fwrite(split,file.path(out,'split_period_discovery_validation.csv'))
fwrite(rbindlist(top),file.path(out,'twenty_strongest_cells_per_metric.csv'))
# Same full-year grid for the shift reference; the unsupported 2004 row stays
# missing and is shifted with the entire local twelve-month vector.
null <- list();full_years <- 1962:2025
base_local <- matrix(NA_real_,64L,12L)
for(m in 1:12)base_local[match(completeyears,full_years),m] <- norms$Local[[m]]
for(shift in 0:63){
  perm <- ((seq_len(64L)-1L+shift)%%64L)+1L;rr <- matrix(NA_real_,12L,ncol(G))
  for(m in 1:12){
    l <- base_local[perm,m];ok <- which(is.finite(l));X <- cbind(1,(full_years[ok]-2000)/10)
    gi <- which(time$Month==m)[ok]
    res <- lm.fit(X,cbind(l[ok],Gfull[gi,,drop=FALSE]))$residuals
    rr[m,] <- as.numeric(crossprod(normal(res[,1]),normal(res[,-1,drop=FALSE])))
  }
  for(metric in names(metrics)){
    r <- colMeans(rr[metrics[[metric]],,drop=FALSE])
    for(domain in names(domains))null[[length(null)+1L]] <- data.table(ShiftYears=shift,Metric=metric,Domain=domain,MinimumR=min(r[domains[[domain]]]))
  }
}
null <- rbindlist(null);fwrite(null,file.path(out,'spatial_search_circular_shift_reference.csv'))
diagnostic <- null[,.(ObservedMinimum=MinimumR[ShiftYears==0],ShiftReferenceFraction=mean(MinimumR<=MinimumR[ShiftYears==0]+1e-12)),by=.(Metric,Domain)]
i <- match(paste(search$Metric,search$Domain),paste(diagnostic$Metric,diagnostic$Domain))
stopifnot(max(abs(search$R-diagnostic$ObservedMinimum[i]))<1e-9)
fwrite(diagnostic,file.path(out,'spatial_search_diagnostic.csv'))
# Strongest locations under alternative skewness treatments, not only their
# correlations at the primary selected cell.
alternative <- fields[Period %in% c('FullSqrt','FullSpearman'),.SD[which.min(R)],by=.(Period,Metric)]
alternative <- merge(alternative,fields[Period=='Full',.(Metric,Cell,PrimaryR=R)],by=c('Metric','Cell'))
fwrite(alternative,file.path(out,'skewness_sensitivity_selected_locations.csv'))
# Numeric positive controls near the airport; no ocean-antipode extrapolation.
s <- readLines(inputs[['station_inventory']],warn=FALSE);s <- strsplit(trimws(s[startsWith(s,'USW00093805 ')]),'[[:space:]]+')[[1]]
airport_lat <- as.numeric(s[2]);airport_lon <- as.numeric(s[3])
near <- grid$Cell[which.min((grid$Latitude-airport_lat)^2+(grid$Longitude-airport_lon)^2)]
fwrite(fields[Period=='Full'&Cell==near],file.path(out,'near_airport_grid_positive_control.csv'))
world <- map_data('world')
make_map <- function(ms,title,filename,ncol,width,height){
  labels <- c(YearRound='Year-round',DJF='Winter months (DJF)',MAM='Spring months (MAM)',JJA='Summer months (JJA)',SON='Fall months (SON)',setNames(month.abb,month.abb))
  a <- fields[Period=='Full'&Metric %in% ms];a[,Panel:=factor(Metric,levels=ms,labels=unname(labels[ms]))]
  b <- search[Domain=='AllLand'&Metric %in% ms];b[,Panel:=factor(Metric,levels=ms,labels=unname(labels[ms]))]
  p <- ggplot(a,aes(Longitude,Latitude))+geom_tile(aes(fill=R),width=2.5,height=2.5)+
    geom_path(data=world,aes(long,lat,group=group),inherit.aes=FALSE,color='#555555',linewidth=.18)+
    geom_point(data=b,aes(Longitude,Latitude),inherit.aes=FALSE,shape=4,size=2.7,stroke=.9)+
    geom_point(data=data.table(Longitude=airport_lon,Latitude=airport_lat),aes(Longitude,Latitude),inherit.aes=FALSE,shape=8,size=2.2)+
    facet_wrap(~Panel,ncol=ncol)+coord_quickmap(xlim=c(-180,180),ylim=c(-60,85),expand=FALSE)+
    scale_fill_gradient2(low='#8c510a',mid='white',high='#01665e',limits=c(-1,1),midpoint=0,name='Correlation')+
    scale_x_continuous(breaks=c(-120,0,120))+scale_y_continuous(breaks=c(-60,0,60))+
    labs(title=title,subtitle='1962–2025, excluding incomplete 2004 | Calendar-month linear trends removed',x=NULL,y=NULL,
      caption='Star: Tallahassee. Cross: most negative eligible land cell, selected from the full map. Brown: opposing precipitation departures.\nPooled panels standardize within each calendar month; these are not correlations of annual or seasonal totals.\nGPCC Monthly V2025, 2.5° land-only gauge analysis. Gray: ocean/unsupported cells. Validation and station-support audits saved separately.')+
    theme_minimal(base_size=11)+theme(panel.grid=element_blank(),panel.background=element_rect(fill='#eeeeee',color=NA),legend.position='bottom',plot.caption=element_text(hjust=0,size=8.5))
  ggsave(file.path(out,filename),p,width=width,height=height,dpi=180,bg='white',device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
}
make_map('YearRound','Tallahassee’s precipitation-anomaly counterparts','year_round_precipitation_counterparts.png',1,11,6.5)
make_map(c('DJF','MAM','JJA','SON'),'Where do precipitation anomalies oppose Tallahassee?','seasonal_precipitation_counterparts.png',2,12,8)
make_map(month.abb,'Tallahassee’s precipitation counterparts by calendar month','monthly_precipitation_counterparts.png',3,14,12)
fwrite(grid,file.path(out,'eligible_grid_cells.csv'))
jsonlite::write_json(list(years=range(completeyears),complete_years=completeyears,omitted_primary_years=2004L,
  primary_pairs=length(L),available_month_pairs=sum(local$Complete),split_counts=c(Early=sum(completeyears<=1993),Late=sum(completeyears>=1994)),
  eligible_cells=nrow(grid),complete_grid_cells=length(initial),all_grid_cells=length(longitude)*length(latitude),domain_counts=as.list(vapply(domains,sum,integer(1))),
  local_units='monthly total mm from daily integer tenths-mm, complete months only',global_units='GPCC precip, mm/month; precip_infill not used',
  normalization='Within-calendar-month unit variance after trend removal. Pooled r is equal-weight mean of monthly r.',
  sqrt_control='Square root of each nonnegative total before detrending',spearman_control='Pearson correlation of ranks of linearly detrended raw totals',
  grid_attributes=attrs,geographic_antipode='Not evaluated: GPCC is land-only and the opposite point is in the Indian Ocean',
  shift_reference='All 64 calendar-year rotations; the missing 2004 vector rotates with local residuals. Fit both trends on each rotated complete mask.',
  code_md5=as.list(tools::md5sum(file.path(code,c('download.py','run_analysis.R','render_report.R','validate.py'))))),file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(GPCCSourceSHA256AndPublisherMD5Verified=TRUE,FrozenAirportSourceSHA256Verified=TRUE,
  AirportDailyAndMonthlySumsAgree=TRUE,AllPrimaryYearsComplete=TRUE,NetCDFTimesAndMonthlyMMUnitsVerified=TRUE,
  NoNewMissingPrecipitationFilled=TRUE,NoClimatologicalInfillVariableUsed=TRUE,AllCandidateCellsVariableInBothHalves=TRUE,
  ZeroShiftReproducesDirectSearch=TRUE,DataGitIgnored=TRUE),file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
source(file.path(code,'render_report.R'));render_precipitation_report(out)
cat('Candidate regions:\n');print(search[Metric %in% c('YearRound','DJF','MAM','JJA','SON')&Domain %in% c('AllLand','BetterSupported'),
  .(Metric,Domain,Longitude,Latitude,MapCountry,R,EarlyR,LateR,SqrtR,SpearmanR,SupportWithin500kmFraction)])
cat('Split checks:\n');print(split[Metric %in% c('YearRound','DJF','JJA')&Domain=='AllLand'])
cat('Search-wide diagnostic:\n');print(diagnostic[Metric%in%c('YearRound','DJF','MAM','JJA','SON')&Domain=='AllLand'])
