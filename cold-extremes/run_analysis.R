#!/usr/bin/env Rscript
# Frozen, offline cold-event counterpart to the airport extreme-heat analysis.
# Rscript cold-extremes/run_analysis.R
for(p in c('MASS','ggplot2','jsonlite')) if(!requireNamespace(p,quietly=TRUE)) stop('Missing package: ',p)
if(length(commandArgs(TRUE))) stop('This frozen release accepts no arguments.')
farg <- grep('^--file=',commandArgs(),value=TRUE)
root <- dirname(normalizePath(sub('^--file=','',farg)))
repo <- dirname(root); out <- file.path(root,'results')
mf <- read.csv(file.path(root,'data/source_manifest.csv'))
stopifnot(!anyDuplicated(mf$Path))
paths <- file.path(repo,mf$Path)
if(any(!file.exists(paths))||any(unname(tools::md5sum(paths))!=mf$MD5))
  stop('Frozen input missing or hash mismatch. Preserve this release; refresh separately.')
dir.create(out,showWarnings=FALSE)
d <- read.csv(file.path(repo,'extension-2026/data/airport_daily_analysis.csv'))
d$DATE <- as.Date(d$DATE)
stopifnot(!anyNA(d$DATE),!anyDuplicated(d$DATE),all(d$TMIN<=d$TMAX),
  all(is.finite(d$TMIN)),all(is.finite(d$TMAX)),all(d$TMIN==round(d$TMIN)),
  all(d$TMAX==round(d$TMAX)))
cutoff <- max(d$DATE)
stopifnot(cutoff==as.Date('2026-10-18'))
# Decode original GHCN bytes independently, retaining all QC/measurement/source flags.
lines <- readLines(file.path(repo,'extension-2026/data/USW00093805.dly'))
lines <- lines[substr(lines,18,21) %in% c('TMIN','TMAX')]
raw <- do.call(rbind,lapply(lines,function(s) {
  yr <- as.integer(substr(s,12,15)); mo <- as.integer(substr(s,16,17))
  first <- as.Date(sprintf('%04d-%02d-01',yr,mo))
  days <- as.integer(seq(first,by='month',length.out=2)[2]-first)
  j <- seq_len(days); pos <- 22L+8L*(j-1L)
  vals <- as.integer(substring(s,pos,pos+4L))
  q <- substring(s,pos+6L,pos+6L)
  data.frame(DATE=first+j-1L,Element=substr(s,18,21),TenthsC=vals,
    MFlag=substring(s,pos+5L,pos+5L),QFlag=q,SFlag=substring(s,pos+7L,pos+7L),
    Valid=vals != -9999L&q==' ')
}))
raw <- raw[raw$DATE>=min(d$DATE)&raw$DATE<=cutoff,]
stopifnot(!anyDuplicated(raw[c('DATE','Element')]))
raw$ExactF <- ifelse(raw$Valid,raw$TenthsC/10*1.8+32,NA_real_)
raw$RoundedF <- floor(raw$ExactF+.5)
primary_i <- match(raw$DATE,d$DATE)
raw$PrimaryF <- ifelse(raw$Element=='TMIN',d$TMIN[primary_i],d$TMAX[primary_i])
raw$PrimaryColdEvent <- ifelse(raw$Element=='TMIN',raw$PrimaryF<=32,raw$PrimaryF<50)
raw$RoundedColdEvent <- ifelse(raw$Element=='TMIN',raw$RoundedF<=32,raw$RoundedF<50)
raw$ExactColdEvent <- ifelse(raw$Element=='TMIN',raw$ExactF<=32,raw$ExactF<50)
raw$ClassificationChanged <- raw$PrimaryColdEvent!=raw$RoundedColdEvent
write.csv(raw,file.path(out,'ghcn_threshold_audit.csv'),row.names=FALSE,na='')
write.csv(subset(raw,!Valid&!is.na(PrimaryF)),file.path(out,'historical_flag_audit.csv'),row.names=FALSE,na='')
write.csv(subset(raw,Valid&!is.na(PrimaryF)&PrimaryF!=RoundedF),
  file.path(out,'source_discrepancies.csv'),row.names=FALSE,na='')

calendar <- data.frame(DATE=seq(as.Date('1940-01-01'),as.Date('2026-12-31'),by='day'))
calendar$Year <- as.integer(format(calendar$DATE,'%Y'))
for(e in c('TMIN','TMAX')) calendar[[e]] <- d[[e]][match(calendar$DATE,d$DATE)]
calendar$Source <- d$source[match(calendar$DATE,d$DATE)]
write.csv(calendar,file.path(out,'daily_primary.csv'),row.names=FALSE,na='')
aggregate_years <- function(v) {
  do.call(rbind,lapply(split(v,v$Year),function(a) {
    data.frame(Year=a$Year[1],CalendarDays=nrow(a),TMINValid=sum(is.finite(a$TMIN)),
      TMAXValid=sum(is.finite(a$TMAX)),
      FreezingLows=sum(a$TMIN<=32,na.rm=TRUE),CoolHighs=sum(a$TMAX<50,na.rm=TRUE),
      BothComplete=all(is.finite(a$TMIN))&&all(is.finite(a$TMAX)),
      TMINComplete=all(is.finite(a$TMIN)),TMAXComplete=all(is.finite(a$TMAX)))
  }))
}
annual <- aggregate_years(calendar)
annual$Eligible <- annual$BothComplete&annual$Year<=2025
write.csv(annual,file.path(out,'annual_counts_coverage.csv'),row.names=FALSE)
write.csv(calendar[!is.finite(calendar$TMIN)|!is.finite(calendar$TMAX),],
  file.path(out,'missing_calendar_dates.csv'),row.names=FALSE,na='')
a <- annual[annual$Eligible,]
stopifnot(nrow(a)==84,setequal(a$Year,setdiff(1941:2025,1942)))
# Verify annual event aggregation by a second grouping route.
for(e in c('TMIN','TMAX')) {
  ev <- if(e=='TMIN')d$TMIN<=32 else d$TMAX<50
  counts <- tapply(ev,format(d$DATE,'%Y'),sum)
  target <- if(e=='TMIN')a$FreezingLows else a$CoolHighs
  stopifnot(identical(as.integer(counts[as.character(a$Year)]),as.integer(target)))
}

# NB2 log likelihood and joint score for beta and log(theta), as in the heat fit.
ll_score <- function(par,X,y) {
  eta <- as.vector(X%*%par[1:2]); mu <- exp(eta); theta <- exp(par[3])
  ll <- lgamma(y+theta)-lgamma(theta)-lgamma(y+1)+theta*(log(theta)-log(theta+mu))+
    y*(eta-log(theta+mu))
  se <- theta*(y-mu)/(theta+mu)
  st <- digamma(y+theta)-digamma(theta)+log(theta/(theta+mu))+1-(theta+y)/(theta+mu)
  list(ll=ll,score=cbind(X*se,theta*st),mu=mu)
}
# Newey-West meat uses actual calendar-year differences, never compressing gaps.
hac <- function(score,years,lag=4L) {
  meat <- crossprod(score)
  for(k in seq_len(lag)) {
    old <- match(years-k,years); take <- which(!is.na(old))
    cc <- crossprod(score[take,,drop=FALSE],score[old[take],,drop=FALSE])
    meat <- meat+(1-k/(lag+1))*(cc+t(cc))
  }
  meat*nrow(score)/(nrow(score)-ncol(score))
}
fit_nb <- function(year,y) {
  z <- data.frame(y=y,t=(year-2000)/10)
  mass <- MASS::glm.nb(y~t,data=z,control=glm.control(maxit=100))
  X <- model.matrix(~t,z)
  init <- c(unname(coef(mass)),log(mass$theta))
  fn <- function(p)-sum(ll_score(p,X,y)$ll)
  gr <- function(p)-colSums(ll_score(p,X,y)$score)
  opt <- optim(init,fn,gr,method='BFGS',control=list(reltol=1e-12,maxit=1000))
  H <- optimHess(opt$par,fn,gr)
  H <- (H+t(H))/2
  stopifnot(max(abs(gr(opt$par)))<1e-4,min(eigen(H,symmetric=TRUE)$values)>0)
  cov <- solve(H); ls <- ll_score(opt$par,X,y)
  robust <- cov%*%hac(ls$score,year)%*%cov
  stopifnot(max(abs(opt$par[1:2]-coef(mass)))<1e-5,
    abs(sum(ls$ll)-as.numeric(logLik(mass)))<1e-6)
  res <- (y-ls$mu)/sqrt(ls$mu+ls$mu^2/exp(opt$par[3]))
  list(par=opt$par,cov=cov,hac=robust,mu=ls$mu,years=year,y=y,res=res,
    ll=sum(ls$ll),mass=mass,gradient=max(abs(gr(opt$par))))
}
fits <- list(); tables <- list(); curves <- list(); linear <- list()
for(start in c(1941L,1945L,1962L,1997L)) for(endpoint in c('FreezingLows','CoolHighs')) {
  z <- a[a$Year>=start,]; year <- z$Year; y <- z[[endpoint]]
  f <- fit_nb(year,y); key <- paste(endpoint,start,sep='_'); fits[[key]] <- f
  slope <- f$par[2]; se <- sqrt(f$cov[2,2]); hs <- sqrt(f$hac[2,2])
  Xend <- cbind(1,(c(min(year),max(year))-2000)/10)
  pred <- exp(as.vector(Xend%*%f$par[1:2]))
  old <- match(year-1,year); take <- which(!is.na(old))
  tables[[key]] <- data.frame(Endpoint=endpoint,Start=min(year),End=max(year),N=length(y),
    Events=sum(y),LogSlopePerDecade=slope,ChangePctPerDecade=100*expm1(slope),
    ModelLowerPct=100*expm1(slope-1.96*se),ModelUpperPct=100*expm1(slope+1.96*se),
    HACLowerPct=100*expm1(slope-1.96*hs),HACUpperPct=100*expm1(slope+1.96*hs),
    Theta=exp(f$par[3]),FittedFirst=pred[1],FittedLast=pred[2],
    ResidualLag1=cor(f$res[take],f$res[old[take]]),Gradient=f$gradient,
    MASSBetaDifference=max(abs(f$par[1:2]-coef(f$mass))))
  curveX <- cbind(1,(year-2000)/10)
  ee <- as.vector(curveX%*%f$par[1:2]); ss <- sqrt(rowSums((curveX%*%f$hac[1:2,1:2])*curveX))
  curves[[key]] <- data.frame(Endpoint=endpoint,Start=start,Year=year,Mean=exp(ee),
    Lower=exp(ee-1.96*ss),Upper=exp(ee+1.96*ss))
  lmfit <- lm(y~I((year-2000)/10)); XX <- model.matrix(lmfit)
  bread <- solve(crossprod(XX))
  lv <- bread%*%hac(XX*residuals(lmfit),year)%*%bread
  b <- coef(lmfit)[2]; s <- sqrt(lv[2,2])
  linear[[key]] <- data.frame(Endpoint=endpoint,Start=min(year),End=max(year),N=length(y),
    DaysPerDecade=b,Lower=b-1.96*s,Upper=b+1.96*s)
}
trends <- do.call(rbind,tables); curves <- do.call(rbind,curves)
write.csv(trends,file.path(out,'trend_estimates.csv'),row.names=FALSE)
write.csv(do.call(rbind,linear),file.path(out,'linear_trends.csv'),row.names=FALSE)
write.csv(curves,file.path(out,'fitted_means.csv'),row.names=FALSE)

# Provider-QC and precision sensitivities; official LCD supplies the same three
# documented August 2025 measurements as the heat study. No cold event is repaired.
precision <- list(); modern_annual <- list()
for(precision_name in c('RoundedF','ExactF')) {
  m <- calendar[c('DATE','Year')]
  for(e in c('TMIN','TMAX')) {
    rr <- raw[raw$Element==e,]
    m[[e]] <- rr[[precision_name]][match(m$DATE,rr$DATE)]
  }
  repairs <- data.frame(DATE=as.Date(c('2025-08-18','2025-08-18','2025-08-28')),
    Element=c('TMAX','TMIN','TMIN'),Value=c(94,75,66))
  for(i in seq_len(nrow(repairs))) {
    j <- match(repairs$DATE[i],m$DATE); e <- repairs$Element[i]
    stopifnot(is.na(m[[e]][j]));m[[e]][j] <- repairs$Value[i]
  }
  ma <- aggregate_years(m); ma$Precision <- precision_name
  modern_annual[[precision_name]] <- ma
  for(start in c(1941,1962)) for(endpoint in c('FreezingLows','CoolHighs')) {
    flag <- if(endpoint=='FreezingLows')'TMINComplete' else 'TMAXComplete'
    z <- subset(ma,Year>=start&Year<=2025&ma[[flag]])
    z <- z[z$Year %in% a$Year,]
    for(source in c('ProviderQC','PrimaryMatched')) {
      y <- if(source=='ProviderQC')z[[endpoint]] else a[[endpoint]][match(z$Year,a$Year)]
      f <- fit_nb(z$Year,y); b <- f$par[2]; s <- sqrt(f$hac[2,2])
      precision[[length(precision)+1L]] <- data.frame(Precision=precision_name,Source=source,
        Endpoint=endpoint,Start=start,End=max(z$Year),N=nrow(z),
        ChangePctPerDecade=100*expm1(b),Lower=100*expm1(b-1.96*s),Upper=100*expm1(b+1.96*s))
    }
  }
}
write.csv(do.call(rbind,modern_annual),file.path(out,'provider_annual_counts_coverage.csv'),row.names=FALSE)
write.csv(do.call(rbind,precision),file.path(out,'source_precision_sensitivity.csv'),row.names=FALSE)
neighbor <- list()
for(start in c(1941,1962))for(e in c('TMIN','TMAX'))for(th in if(e=='TMIN')c(31,32,33) else c(49,50,51)) {
  event <- if(e=='TMIN')calendar[[e]]<=th else calendar[[e]]<th
  count <- tapply(event,calendar$Year,function(v)if(anyNA(v))NA_integer_ else sum(v))
  yr <- as.integer(names(count)); take <- yr %in% a$Year&yr>=start&is.finite(count)
  f <- fit_nb(yr[take],as.numeric(count[take])); b <- f$par[2]; s <- sqrt(f$hac[2,2])
  neighbor[[length(neighbor)+1L]] <- data.frame(Start=start,Element=e,ThresholdF=th,
    Operator=if(e=='TMIN')'<=' else '<',ChangePctPerDecade=100*expm1(b),
    Lower=100*expm1(b-1.96*s),Upper=100*expm1(b+1.96*s))
}
write.csv(do.call(rbind,neighbor),file.path(out,'neighbor_thresholds.csv'),row.names=FALSE)
normals <- do.call(rbind,lapply(list(c(1962,1991),c(1996,2025)),function(yrs) {
  z <- subset(a,Year>=yrs[1]&Year<=yrs[2]);
  data.frame(Period=paste(yrs,collapse='-'),N=nrow(z),FreezingLows=mean(z$FreezingLows),CoolHighs=mean(z$CoolHighs))
}))
write.csv(normals,file.path(out,'period_means.csv'),row.names=FALSE)
meta <- jsonlite::fromJSON(file.path(repo,'extension-2026/data/HOMR_USW00093805.json'),simplifyVector=FALSE)$stationCollection$stations[[1]]
station_history <- do.call(rbind,lapply(meta$relocations,function(v)data.frame(Date=substr(v$date,1,10),Relocation=v$relocation)))
write.csv(station_history,file.path(out,'documented_relocations.csv'),row.names=FALSE)

library(ggplot2)
obs <- rbind(data.frame(Year=a$Year,Count=a$FreezingLows,Endpoint='FreezingLows'),
  data.frame(Year=a$Year,Count=a$CoolHighs,Endpoint='CoolHighs'))
obs$Endpoint <- factor(obs$Endpoint,levels=c('FreezingLows','CoolHighs'))
labels <- c(FreezingLows='Freezing lows: daily minimum <=32 F',CoolHighs='Cool highs: daily maximum <50 F')
plotcurves <- subset(curves,Start %in% c(1941,1962))
plotcurves$Endpoint <- factor(plotcurves$Endpoint,levels=c('FreezingLows','CoolHighs'))
plotcurves$Fit <- factor(plotcurves$Start,levels=c(1941,1962),labels=c('Full record (84 complete years)','1962-2025 (after airport move)'))
p <- ggplot(obs,aes(Year,Count))+geom_col(fill='#adb9c3',width=.8)+
  geom_ribbon(data=plotcurves,aes(y=NULL,ymin=Lower,ymax=Upper,fill=Fit,group=Fit),alpha=.12)+
  geom_line(data=plotcurves,aes(y=Mean,color=Fit),linewidth=.85)+
  geom_vline(xintercept=1961.24,linetype='dashed',color='#555555',linewidth=.4)+
  facet_wrap(~Endpoint,ncol=1,scales='free_y',labeller=as_labeller(labels))+
  scale_color_manual(values=c('#795548','#176178'))+
  scale_fill_manual(values=c('#795548','#176178'))+
  scale_x_continuous(breaks=c(1941,1961,1980,2000,2025))+
  labs(title='Tallahassee airport cold-event counts',
    subtitle='Complete calendar years through 2025; missing March excludes 1942',
    x=NULL,y='Days per calendar year',color=NULL,fill=NULL,
    caption='Lines: negative-binomial mean trends; bands: 95% dependence-robust mean intervals.\nDashed line: March 1961 station relocation. Airport-based indicators; site history limits citywide interpretation.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
ggsave(file.path(out,'cold_trends.png'),p,width=10,height=7.5,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
ggsave(file.path(out,'cold_trends.pdf'),p,width=10,height=7.5,device=grDevices::pdf)

report <- c('# Tallahassee freezing lows and cool daytime highs','',
  'Analysis date: December 14, 2026. Uses the preserved October 22, 2026 source snapshot; no new observations downloaded. Complete calendar years end in 2025.','',
  '**The answer depends on the period.** Across the full available record, neither cold-event trend is clearly different from zero under dependence-robust uncertainty. Over 1962-2025, after the documented move to the current airport, both counts decline. The cold record is not a simple mirror of steadily increasing hot extremes.','',
  '## Definitions and eligible years','',
  '- Freezing lows: count dates whose daily minimum is **32 F or below** (inclusive). This is a daily minimum, not a separately measured nighttime interval.',
  '- Cool highs: count dates whose daily maximum is **strictly below 50 F**. A maximum of exactly 50 F is not counted.',
  '- Primary precision matches the heat analysis: nearest whole degree Fahrenheit. The raw GHCN record is in tenths Celsius; unrounded comparisons are a sensitivity.',
  '- Primary full record: 84 complete calendar years from 1941 through 2025, excluding 1942 (March is absent). Both daily extrema must be available on every date. All zero-count years remain.',
  '- Exclude 1940 (record starts March 1), 1942 (31 missing March days), and 2026 (observed only through October 18). The heat study\'s assumption about no further hot events cannot complete cold-event counts. No missing day is classified as a non-event.','',
  '## Trend estimates','',
  'Negative-binomial NB2 annual counts with log mean linear in calendar year. Percent changes below are multiplicative changes in expected annual counts **per decade**, not temperature changes. Intervals use the joint coefficient/dispersion information and a four-calendar-year-lag Newey-West score sandwich.','',
  '| Endpoint | Period | Years | Change per decade | Dependence-robust 95% interval | Fitted first-year count | Fitted 2025 count |',
  '|---|---|---:|---:|---:|---:|---:|')
for(i in seq_len(nrow(trends))) {
  r <- trends[i,]; report <- c(report,sprintf('| %s | %d-%d | %d | %+.2f%% | %+.2f%% to %+.2f%% | %.1f | %.1f |',
    r$Endpoint,r$Start,r$End,r$N,r$ChangePctPerDecade,r$HACLowerPct,r$HACUpperPct,r$FittedFirst,r$FittedLast))
}
report <- c(report,'',
  'The 1962 start is the first full calendar year after the March 29, 1961 relocation, rather than a fitted change point or a start date optimized for trend strength. The 1945 start matches the climate-normalization era; 1997 follows the 1996 metadata-era boundary. These are sensitivity analyses, not independent replications or homogenization. All intervals are pointwise, without multiple-comparison adjustment.','',
  '![Annual counts and trends](cold_trends.png)','',
  '## Absolute count trends and period means','',
  'A separate ordinary least-squares trend estimates change in days per decade, with four-year-lag calendar-aware robust intervals. This additive model summarizes the observed range; it is not extrapolated to negative counts. See [linear_trends.csv](linear_trends.csv).','',
  '| Period | Complete years | Mean freezing lows/year | Mean cool highs/year |','|---|---:|---:|---:|',
  sprintf('| %s | %d | %.2f | %.2f |',normals$Period,normals$N,normals$FreezingLows,normals$CoolHighs),'',
  'These two 30-year samples describe the record; their difference is not a separate significance test. Annual winter weather remains highly variable. Calendar-year counts combine parts of two winters; a July-June cold-season analysis would answer a different question.','',
  '## Source checks and station history','',
  'The primary daily series is the same derivative used by the preserved heat extension: archived airport observations through 2018, then quality-passing GHCN values rounded to integer F, with three documented August 2025 LCD supplements. It is an inherited station record, not a newly homogenized or uniformly provider-QC-only series.','',
  'The documented historical repairs are July 8, 2005 (96/71 F) and October 8, 2002 minimum (69 F carried from the preceding day). August 2025 supplements are August 18 (94/75 F) and August 28 minimum (66 F). None can be a cold event at the requested thresholds. They remain documented repairs, not independent observations or unnoticed imputation.','',
  'On overlapping quality-passing dates, archived whole-F values are checked against the frozen GHCN source; [source_discrepancies.csv](source_discrepancies.csv) records differences. Older archived values can have flags in modern GHCN. Four retained freezing-low events have D flags (January 1-2, 1948 and 1949); one retained cool-high event has an I flag (March 13, 1951, 47 F). The primary analysis preserves the heat series, while [historical_flag_audit.csv](historical_flag_audit.csv) exposes every flagged/missing provider value with an archived counterpart.','',
  'Provider-QC-only complete-year fits and matching primary-year fits appear in [source_precision_sensitivity.csv](source_precision_sensitivity.csv), for both rounded F and exact Celsius-to-F conversion. The same official August 2025 supplements are retained. This separates changes in coverage from changes in classification; no flagged value is silently replaced by a non-event. Adjacent 31/33 F freezing and 49/51 F cool-high cutoffs are in [neighbor_thresholds.csv](neighbor_thresholds.csv).','',
  'On eligible provider-QC years, rounded and unrounded classifications and the matching primary counts are identical at the requested thresholds. For 1962-2025, the QC-only fits retain 61 freezing-low years and 62 cool-high years, with changes of -10.38% and -11.73% per decade; both robust intervals remain below zero. Across the full historical span, the QC-only cool-high trend is -6.48% per decade (95% interval -12.34% to -0.22%), a marginal result that differs from the inconclusive primary full-record fit because the eligible years differ. Thus the full-span cool-high inference is coverage-sensitive; it should not be characterized as robust evidence of no change. The full-span freezing-low trend remains inconclusive. All adjacent-threshold post-1961 trends remain negative with robust intervals below zero.','',
  'Frozen NOAA HOMR records relocations on March 1, 1940 (3.5 mi W), June 10, 1946 (3700 ft SE), and March 29, 1961 (3 mi SSW). The station name changes from Tallahassee Dale Mabry Field to Tallahassee Municipal Airport on March 29, 1961. The 2021 coordinate update is not by itself evidence of a physical move.','',
  'The older segment has fewer freezing days than the 1960s-1980s, making a single full-record log-linear trend inadequate as a description of the entire pattern. The 1961 relocation could contribute to that contrast; these data alone cannot separate its influence from climate variability. The post-1961 fit still spans equipment and observing changes and is not proven homogeneous. No site correction is estimated or applied.','',
  '## Reproduction and interpretation','',
  'Run `Rscript cold-extremes/run_analysis.R` from the repository root. Requires R, MASS, ggplot2 and jsonlite. The script verifies all frozen input hashes, daily coverage, duplicates, threshold aggregation, Celsius conversion and QC flags; joint NB estimates are checked against independent MASS likelihood/coefficient results. No heat source, threshold, result or frozen validation model is overwritten.','',
  'The main regression uses the same NB2 family as the heat study. Model-based intervals are also saved. Robust covariance uses four actual calendar-year lags, so missing 1942 does not compress the lag spacing; the finite-sample factor is n/(n-3) for the two coefficients and log dispersion. There is no retrospective forecast or causal attribution analysis.','',
  'Airport-based cold-event indicators do not measure every Tallahassee neighborhood. These results show fewer cold events over the post-relocation era, while the full-record trend remains inconclusive. A high count in a single year is compatible with a declining long-term mean.','',
  '- [Annual counts and coverage](annual_counts_coverage.csv)',
  '- [Trend estimates](trend_estimates.csv) and [absolute trends](linear_trends.csv)',
  '- [Fitted means](fitted_means.csv)',
  '- [Daily primary series](daily_primary.csv) and [GHCN threshold audit](ghcn_threshold_audit.csv)',
  '- [Provider and precision sensitivities](source_precision_sensitivity.csv)',
  '- [Threshold sensitivities](neighbor_thresholds.csv)',
  '- [Figure PDF](cold_trends.pdf)','',
  'Source URLs and retrieval dates remain in `extension-2026/data/source_manifest.json`; this module\'s `data/source_manifest.csv` freezes the referenced local files. Official provider resources: [GHCN-Daily station file](https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly), [format and QC](https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt), [HOMR](https://www.ncei.noaa.gov/access/homr/).')
writeLines(report,file.path(out,'REPORT.md'))
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
jsonlite::write_json(list(analysis_date='2026-12-14',source_retrieved='2026-10-22',
  cutoff=as.character(cutoff),last_complete_year=2025,thresholds=list(TMIN='<=32 F',TMAX='<50 F'),
  primary_years=a$Year,model='NB2 log-linear, joint observed information; calendar-year lag-4 HAC',
  sha_policy='Frozen inputs verified by MD5; original provider SHA256 manifest also retained',
  input_hashes=as.list(setNames(mf$MD5,mf$Path))),file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
print(trends[,c('Endpoint','Start','End','N','ChangePctPerDecade','HACLowerPct','HACUpperPct','FittedFirst','FittedLast')],row.names=FALSE)
cat('\nPeriod means:\n');print(normals,row.names=FALSE)
