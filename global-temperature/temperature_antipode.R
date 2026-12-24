#!/usr/bin/env Rscript
# Exploratory spatial counterparts: strongest negative anomaly correlations.
for(p in c('data.table','ggplot2','jsonlite','ncdf4','maps'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
code <- dirname(normalizePath(sub('^--file=','',grep('^--file=',commandArgs(),value=TRUE))));repo <- dirname(code)
stopifnot(!length(commandArgs(TRUE)))
root <- file.path(repo,'local-data/global-temperature/antipode-2026-12-23');out <- file.path(root,'analysis-v1')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
check <- system2('python3',shQuote(file.path(code,'download_antipode.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(check,'status')))stop(paste(check,collapse='\n'))
previous <- file.path(repo,'local-data/global-temperature/berkeley-2026-12-23/monthly-correlation-v1')
prior <- fread(file.path(previous,'input_manifest.csv'));stopifnot(all(unname(tools::md5sum(prior$Path))==prior$MD5))
stopifnot(all(unlist(jsonlite::fromJSON(file.path(previous,'verification.json')))))
inputs <- c(grid=file.path(root,'source/Global_TAVG_Gridded_5deg.nc'),grid_documentation=file.path(root,'source/High-Res_Gridded_README.txt'),
  source_manifest=file.path(root,'source/download_manifest.json'),local_pairs=file.path(previous,'primary_monthly_pairs.csv'),
  prior_manifest=file.path(previous,'input_manifest.csv'),
  station_inventory=file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15/ghcnh-station-list.txt'))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
f <- file.path(out,'input_manifest.csv')
if(file.exists(f)){old <- fread(f);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))}else fwrite(hashes,f)
# Inventory coordinates are used only for the geographic comparison, not as a site history.
sline <- readLines(inputs[['station_inventory']],warn=FALSE);sline <- sline[startsWith(sline,'USW00093805 ')]
stopifnot(length(sline)==1L);coord <- strsplit(trimws(sline),'[[:space:]]+')[[1]]
airport_lat <- as.numeric(coord[2]);airport_lon <- as.numeric(coord[3])
antipode_lat <- -airport_lat;antipode_lon <- ((airport_lon+360)%%360)-180
nc <- ncdf4::nc_open(inputs[['grid']]);longitude <- ncdf4::ncvar_get(nc,'longitude');latitude <- ncdf4::ncvar_get(nc,'latitude')
time <- ncdf4::ncvar_get(nc,'time');year <- floor(time+1e-8);month <- round(12*(time-year)+.5)
stopifnot(all(month %in% 1:12),!anyDuplicated(paste(year,month)))
ids <- which(year>=1962&year<=2025)
stopifnot(length(ids)==768L,all(diff(ids)==1L),identical(as.integer(month[ids]),rep(1:12,64L)))
z <- ncdf4::ncvar_get(nc,'temperature',start=c(1,1,min(ids)),count=c(-1,-1,length(ids)))
land <- ncdf4::ncvar_get(nc,'land_mask');area <- ncdf4::ncvar_get(nc,'areal_weight')
attrs <- ncdf4::ncatt_get(nc,0);ncdf4::nc_close(nc)
stopifnot(identical(dim(z),c(length(longitude),length(latitude),768L)))
grid <- as.data.table(expand.grid(Longitude=longitude,Latitude=latitude));grid[,Cell:=.I]
grid[,`:=`(LandFraction=as.vector(land),AreaWeight=as.vector(area))]
G <- t(matrix(z,nrow=nrow(grid),ncol=768L));rm(z)
coverage <- data.table(Cell=grid$Cell,ObservedMonths=colSums(is.finite(G)),ExpectedMonths=768L)
coverage[,Eligible:=ObservedMonths==ExpectedMonths]
grid <- merge(grid,coverage,by='Cell',sort=TRUE);fwrite(grid,file.path(out,'grid_coverage_and_land_mask.csv'))
keep <- grid$Eligible;G <- G[,keep,drop=FALSE];grid <- grid[Eligible==TRUE]
stopifnot(all(is.finite(G)),all(grid$LandFraction>=0&grid$LandFraction<=1.00001))
local <- fread(inputs[['local_pairs']]);setorder(local,Year,Month)
stopifnot(identical(local$Year,as.integer(year[ids])),identical(local$Month,as.integer(month[ids])))
years <- 1962:2025
# Identical annual sample at each eligible cell; no sparse-coverage champions.
metrics <- c(setNames(lapply(1:12,identity),month.abb),list(YearRound=1:12,DJF=c(12,1,2),MAM=3:5,JJA=6:8,SON=9:11))
normalize <- function(x){if(is.null(dim(x)))x/sqrt(sum(x*x)) else sweep(x,2,sqrt(colSums(x*x)),'/')}
fields <- list();norms <- list()
for(period in c('Full','Early','Late','FullQuadratic')){
  useyears <- switch(period,Early=1962:1993,Late=1994:2025,years)
  rr <- matrix(NA_real_,12L,ncol(G));ls <- gs <- vector('list',12L)
  for(m in 1:12){
    take <- which(local$Month==m&local$Year %in% useyears);t <- (local$Year[take]-2000)/10
    X <- if(period=='FullQuadratic')cbind(1,t,t*t) else cbind(1,t)
    residuals <- lm.fit(X,cbind(local$LocalC[take],G[take,,drop=FALSE]))$residuals
    ls[[m]] <- normalize(residuals[,1]);gs[[m]] <- normalize(residuals[,-1,drop=FALSE])
    rr[m,] <- as.numeric(crossprod(ls[[m]],gs[[m]]))
    stopifnot(max(abs(crossprod(X,residuals)))<1e-6,all(is.finite(rr[m,])))
  }
  if(period=='Full')norms <- list(Local=ls,Grid=gs)
  for(metric in names(metrics))fields[[length(fields)+1L]] <- data.table(Period=period,Metric=metric,Cell=grid$Cell,
    R=colMeans(rr[metrics[[metric]],,drop=FALSE]))
}
fields <- merge(rbindlist(fields),grid,by='Cell');fwrite(fields,file.path(out,'correlation_fields.csv.gz'))
# Preserve cell series for independent numerical checks without NetCDF dependencies.
fwrite(data.table(Year=local$Year,Month=local$Month,LocalC=local$LocalC),file.path(out,'local_monthly_temperatures.csv'))
series <- data.table(Year=local$Year,Month=local$Month);series <- cbind(series,as.data.table(G));setnames(series,c('Year','Month',paste0('Cell',grid$Cell)))
fwrite(series,file.path(out,'gridded_monthly_anomalies_1962_2025.csv.gz'))
nearest <- function(lon,lat)which.min((grid$Longitude-lon)^2+(grid$Latitude-lat)^2)
geocell <- grid$Cell[nearest(antipode_lon,antipode_lat)];localcell <- grid$Cell[nearest(airport_lon,airport_lat)]
# Rank globally and among majority-land cells; tied minima use stable cell ID.
search <- list();split <- list();tops <- list()
for(metric in names(metrics))for(domain in c('AllSurface','MajorityLand')){
  a <- fields[Period=='Full'&Metric==metric]
  if(domain=='MajorityLand')a <- a[LandFraction>=.5]
  setorder(a,R,Cell);winner <- a[1];winner[,Domain:=domain]
  winner[,`:=`(EarlyR=fields[Period=='Early'&Metric==metric&Cell==winner$Cell,R],
    LateR=fields[Period=='Late'&Metric==metric&Cell==winner$Cell,R],
    QuadraticR=fields[Period=='FullQuadratic'&Metric==metric&Cell==winner$Cell,R])]
  search[[length(search)+1L]] <- winner
  tops[[length(tops)+1L]] <- a[1:min(20L,.N)][,Domain:=domain]
  for(train in c('Early','Late')){
    test <- if(train=='Early')'Late' else 'Early'
    b <- fields[Period==train&Metric==metric];if(domain=='MajorityLand')b <- b[LandFraction>=.5]
    setorder(b,R,Cell);best <- b[1]
    split[[length(split)+1L]] <- data.table(Metric=metric,Domain=domain,Discovery=train,Validation=test,
      Cell=best$Cell,Longitude=best$Longitude,Latitude=best$Latitude,DiscoveryR=best$R,
      ValidationR=fields[Period==test&Metric==metric&Cell==best$Cell,R])
  }
}
search <- rbindlist(search);split <- rbindlist(split)
search[,MapCountry:=maps::map.where('world',Longitude,Latitude)]
fwrite(search,file.path(out,'strongest_negative_candidates.csv'));fwrite(split,file.path(out,'split_period_discovery_validation.csv'))
fwrite(rbindlist(tops),file.path(out,'twenty_strongest_cells_per_metric.csv'))
geo <- fields[Period=='Full'&Cell %in% c(geocell,localcell)]
geo[,Location:=ifelse(Cell==geocell,'Nearest geographic-antipode cell','Nearest airport cell')]
fwrite(geo,file.path(out,'geographic_antipode_and_airport_comparison.csv'))
# Search-aware diagnostic: shift all 12 local-month series together by whole
# years, re-remove time trends, and repeat the entire spatial search each time.
# Finite 64-shift reference; approximate stationarity, not an exact randomization test.
null <- list()
X <- cbind(1,(years-2000)/10)
for(shift in 0:63){
  ix <- ((seq_len(64L)-1L+shift)%%64L)+1L
  rr <- matrix(NA_real_,12,nrow(grid))
  for(m in 1:12){
    ls <- normalize(lm.fit(X,norms$Local[[m]][ix])$residuals)
    rr[m,] <- as.numeric(crossprod(ls,norms$Grid[[m]]))
  }
  for(metric in names(metrics))for(domain in c('AllSurface','MajorityLand')){
    score <- colMeans(rr[metrics[[metric]],,drop=FALSE]);if(domain=='MajorityLand')score <- score[grid$LandFraction>=.5]
    null[[length(null)+1L]] <- data.table(ShiftYears=shift,Metric=metric,Domain=domain,MinimumR=min(score))
  }
}
null <- rbindlist(null);fwrite(null,file.path(out,'spatial_search_circular_shift_reference.csv'))
diagnostic <- null[,.(ObservedMinimum=MinimumR[ShiftYears==0],
  ShiftReferenceFraction=mean(MinimumR<=MinimumR[ShiftYears==0]+1e-12)),by=.(Metric,Domain)]
# The zero-shift result must reproduce the direct map calculation.
i <- match(paste(search$Metric,search$Domain),paste(diagnostic$Metric,diagnostic$Domain))
stopifnot(max(abs(search$R-diagnostic$ObservedMinimum[i]))<1e-10)
fwrite(diagnostic,file.path(out,'spatial_search_diagnostic.csv'))
# World maps; white is zero, blue means opposite departures at Tallahassee.
world <- map_data('world')
make_map <- function(metrics_to_show,title,filename,ncol,width,height){
  a <- fields[Period=='Full'&Metric %in% metrics_to_show]
  labels <- c(YearRound='Year-round',DJF='Winter months (DJF)',MAM='Spring months (MAM)',JJA='Summer months (JJA)',SON='Fall months (SON)',setNames(month.abb,month.abb))
  a[,Panel:=factor(Metric,levels=metrics_to_show,labels=unname(labels[metrics_to_show]))]
  best <- search[Domain=='AllSurface'&Metric %in% metrics_to_show]
  best[,Panel:=factor(Metric,levels=metrics_to_show,labels=unname(labels[metrics_to_show]))]
  p <- ggplot(a,aes(Longitude,Latitude))+geom_tile(aes(fill=R),width=5,height=5)+
    geom_path(data=world,aes(long,lat,group=group),inherit.aes=FALSE,color='#525252',linewidth=.18)+
    geom_point(data=best,aes(Longitude,Latitude),inherit.aes=FALSE,shape=4,stroke=.9,size=2.7,color='black')+
    geom_point(data=data.table(Longitude=airport_lon,Latitude=airport_lat),inherit.aes=FALSE,aes(Longitude,Latitude),shape=8,size=2.2)+
    facet_wrap(~Panel,ncol=ncol)+coord_quickmap(xlim=c(-180,180),ylim=c(-87.5,87.5),expand=FALSE)+
    scale_fill_gradient2(low='#2166ac',mid='white',high='#b2182b',limits=c(-1,1),midpoint=0,name='Correlation')+
    scale_x_continuous(breaks=c(-120,0,120))+scale_y_continuous(breaks=c(-60,0,60))+
    labs(title=title,subtitle='1962–2025 | Calendar-month linear trends removed at airport and every grid cell',x=NULL,y=NULL,
      caption='Star: Tallahassee airport. Cross: most negative grid cell in each panel (selected from the map, not independently validated).\nYearRound and season panels pool standardized monthly departures; they do not correlate annual or seasonal mean temperatures.\nBerkeley Earth BEST-HR beta, 5° land/ocean grid. Ocean cells primarily represent SST. Split-period validation and search diagnostics saved separately.')+
    theme_minimal(base_size=11)+theme(panel.grid=element_blank(),legend.position='bottom',plot.caption=element_text(hjust=0,size=8.5))
  ggsave(file.path(out,filename),p,width=width,height=height,dpi=180,bg='white',device=grDevices::png,
    type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
}
make_map(c('YearRound'),'Tallahassee’s temperature-anomaly counterparts','year_round_temperature_counterparts.png',1,11,6.7)
make_map(c('DJF','MAM','JJA','SON'),'Where do temperature anomalies oppose Tallahassee?','seasonal_temperature_counterparts.png',2,12,8.4)
make_map(month.abb,'Tallahassee’s temperature-anomaly counterparts by month','monthly_temperature_counterparts.png',3,14,13)
# Export all candidates for independent correlation and split-selection checks.
fwrite(grid,file.path(out,'eligible_grid_cells.csv'))
jsonlite::write_json(list(airport_latitude=airport_lat,airport_longitude=airport_lon,geographic_antipode_latitude=antipode_lat,
  geographic_antipode_longitude=antipode_lon,nearest_antipode_cell=geocell,nearest_airport_cell=localcell,
  eligible_cells=nrow(grid),all_grid_cells=length(longitude)*length(latitude),majority_land_cells=sum(grid$LandFraction>=.5),
  years=c(1962,2025),split=c('1962–1993','1994–2025'),grid_attributes=attrs,
  metric_definition='For month: detrended Pearson across years. YearRound/seasons: mean monthly r, equivalent to pooled within-month unit-variance residual correlation.',
  validation='Select cell in 32-year discovery period; evaluate unchanged cell in other 32 years, with both local trends fit separately within each period.',
  shift_reference='All 64 circular year shifts, including observed zero shift; all months shifted together and time trends refit. Diagnostic fractions assume approximate circular stationarity; not exact p values.',
  novelty='Exploratory application of established one-point correlation / teleconnectivity concepts; not a claim of a new physical antipode.',
  code_md5=as.list(tools::md5sum(file.path(code,c('temperature_antipode.R','download_antipode.py','render_antipode_report.R','validate_antipode.py'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(SourceSHA256Verified=TRUE,PriorMonthlySourceHashesVerified=TRUE,TimeIndexVerified=TRUE,
  FullSampleEveryCell=TRUE,NoGriddedValuesFilled=TRUE,TrendsRemovedSeparately=TRUE,
  ZeroShiftMatchesDirectSearch=TRUE,DataGitIgnored=TRUE),file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
source(file.path(code,'render_antipode_report.R'));render_antipode_report(out)
cat('Full-period candidates:\n');print(search[Metric %in% c('YearRound','DJF','MAM','JJA','SON','Jan','Jul'),.(Metric,Domain,Longitude,Latitude,MapCountry,R,EarlyR,LateR,QuadraticR)])
cat('Honest split selections:\n');print(split[Metric %in% c('YearRound','DJF','JJA')])
cat('Geographic-antipode comparison:\n');print(geo[Metric %in% c('YearRound','DJF','JJA'),.(Metric,Location,Longitude,Latitude,R)])
