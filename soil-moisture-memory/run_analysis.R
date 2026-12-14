#!/usr/bin/env Rscript
# Offline matched-date test of the soil-moisture / KBDI memory explanation.
# Run: Rscript soil-moisture-memory/run_analysis.R
for (p in c('ggplot2','jsonlite')) {
  if (!requireNamespace(p, quietly=TRUE)) stop('Missing package: ',p)
}
args <- commandArgs(TRUE)
if (length(args)) stop('This frozen analysis accepts no arguments.')
filearg <- grep('^--file=',commandArgs(),value=TRUE)
root <- dirname(normalizePath(sub('^--file=','',filearg)))
out <- file.path(root,'results')
manifest <- read.csv(file.path(root,'data/source_manifest.csv'))
paths <- file.path(root,'data',manifest$File)
stopifnot(!anyDuplicated(manifest$File),all(file.exists(paths)))
if (any(unname(tools::md5sum(paths))!=manifest$MD5)) {
  stop('Frozen input hash mismatch; prepare a separate release for revised data.')
}
dir.create(out,showWarnings=FALSE)
WINDOWS <- c(1L,7L,14L,28L,56L)
DEPTHS <- c(2L,4L,8L,20L,40L)
B <- 2000L
SEED <- 20261214L
x <- read.csv(file.path(root,'data/wakulla-soil-moisture-kbdi.csv'))
required <- c('ObservationDate','KBDIDate','DepthInches','DepthCm','SoilMoisturePct',
  'QCFlag','ValidRange','DeficitMm','SpinupDays','PrimaryEligible',
  'DeficitSameDateMm','SpinupSameDate')
stopifnot(all(required %in% names(x)))
x$ObservationDate <- as.Date(x$ObservationDate)
x$KBDIDate <- as.Date(x$KBDIDate)
stopifnot(!anyNA(x$ObservationDate),
  !anyDuplicated(x[c('ObservationDate','DepthInches')]),
  all(x$KBDIDate==x$ObservationDate-1L),
  all(abs(x$DepthCm-x$DepthInches*2.54)<1e-10),
  setequal(unique(x$DepthInches),DEPTHS))
metadata <- jsonlite::fromJSON(file.path(root,'data/metadata.json'),simplifyVector=FALSE)[[1]]
sensors <- Filter(function(v)v$elementCode=='SMS'&&v$durationName=='DAILY',metadata$stationElements)
stopifnot(metadata$stationTriplet=='2009:FL:SCAN',
  setequal(vapply(sensors,function(v)abs(v$heightDepth),numeric(1)),DEPTHS),
  all(vapply(sensors,function(v)v$storedUnitCode=='pct'&&v$ordinal==1,logical(1))))
soil_ok <- is.finite(x$SoilMoisturePct)&x$SoilMoisturePct>=0&
  x$SoilMoisturePct<=100&!is.na(x$QCFlag)&x$QCFlag=='V'
kb_ok <- is.finite(x$DeficitMm)&!is.na(x$SpinupDays)&x$SpinupDays>=365
stopifnot(identical(x$PrimaryEligible,soil_ok&kb_ok))
# Keep the full calendar; never let averaging or lagging jump across missing days.
dates <- seq(min(x$ObservationDate),max(x$ObservationDate),by='day')
n <- length(dates)
d <- data.frame(ObservationDate=dates,KBDIDate=dates-1L)
d$Year <- as.integer(format(d$KBDIDate,'%Y'))
d$Month <- as.integer(format(d$KBDIDate,'%m'))
d$YearMonth <- format(d$KBDIDate,'%Y-%m')
sm <- matrix(NA_real_,n,length(DEPTHS),dimnames=list(NULL,paste0('d',DEPTHS)))
for (j in seq_along(DEPTHS)) {
  a <- x[x$DepthInches==DEPTHS[j],]
  i <- match(dates,a$ObservationDate)
  eligible <- soil_ok[x$DepthInches==DEPTHS[j]][i]
  sm[,j] <- ifelse(!is.na(eligible)&eligible,a$SoilMoisturePct[i],NA_real_)
}
# All depths must report the same airport index and eligibility on a given date.
for (field in c('DeficitMm','SpinupDays','DeficitSameDateMm','SpinupSameDate')) {
  z <- split(x[[field]],x$ObservationDate)
  stopifnot(all(vapply(z,function(v)length(unique(v[!is.na(v)]))<=1L,logical(1))))
  vals <- vapply(z,function(v)if(all(is.na(v)))NA_real_ else v[which(!is.na(v))[1]],numeric(1))
  d[[field]] <- vals[match(as.character(dates),names(vals))]
}
target_ok <- is.finite(d$DeficitMm)&!is.na(d$SpinupDays)&d$SpinupDays>=365
same_ok <- is.finite(d$DeficitSameDateMm)&!is.na(d$SpinupSameDate)&d$SpinupSameDate>=365
rolling <- function(v,k) {
  # A trailing mean includes today's midnight measurement and k-1 earlier days.
  if (k==1L) return(v)
  good <- is.finite(v)
  s <- c(0,cumsum(ifelse(good,v,0)))
  count <- c(0,cumsum(good))
  ends <- k:length(v)
  ans <- rep(NA_real_,length(v))
  valid <- count[ends+1L]-count[ends-k+1L]==k
  ans[ends[valid]] <- (s[ends[valid]+1L]-s[ends[valid]-k+1L])/k
  ans
}
# Explicit checks against calendar-based direct means, including a missing day.
toy <- c(1:60,NA_real_,62:130)
for (k in WINDOWS) {
  expected <- vapply(seq_along(toy),function(i) {
    if(i<k) return(NA_real_)
    z <- toy[(i-k+1L):i]
    if(anyNA(z))NA_real_ else mean(z)
  },numeric(1))
  stopifnot(isTRUE(all.equal(rolling(toy,k),expected)))
}
features <- expand.grid(WindowDays=WINDOWS,DepthInches=DEPTHS)
features$DepthCm <- features$DepthInches*2.54
features$Name <- paste0('d',features$DepthInches,'_w',features$WindowDays)
f <- vapply(seq_len(nrow(features)),function(j)
  rolling(sm[,match(features$DepthInches[j],DEPTHS)],features$WindowDays[j]),numeric(n))
colnames(f) <- features$Name
instant <- target_ok&complete.cases(sm)
common <- target_ok&complete.cases(f)
stopifnot(all(!common|instant),sum(common)>1000)
write.csv(data.frame(d,sm,CommonInstant=instant,CommonAllWindows=common,f),
  file.path(out,'matched_daily.csv'),row.names=FALSE,na='')

center <- function(z,g) z-ave(z,g,FUN=mean)
correlations <- function(y,z,a) {
  ans <- rbind(cor(y,z),cor(center(y,a$Month),
    apply(z,2,center,g=a$Month)),WithinYearMonth=cor(center(y,a$YearMonth),
    apply(z,2,center,g=a$YearMonth)))
  rownames(ans) <- c('Raw','MonthAnomaly','WithinYearMonth')
  ans
}
instant_results <- list()
results <- list()
boot_summary <- list()
boot_draws <- list()
coverage <- list()
for (period in c('Full','2007-2024')) {
  period_ok <- if(period=='Full')rep(TRUE,n) else d$Year>=2007&d$Year<=2024
  for (sample in c('CommonInstant','CommonAllWindows')) {
    keep <- period_ok&if(sample=='CommonInstant')instant else common
    a <- d[keep,]
    z <- sm[keep,,drop=FALSE]
    r <- correlations(a$DeficitMm,z,a)
    for (mode in rownames(r)) {
      instant_results[[length(instant_results)+1L]] <- data.frame(Period=period,
        Sample=sample,Adjustment=mode,N=nrow(a),Years=length(unique(a$Year)),
        DepthInches=DEPTHS,DepthCm=DEPTHS*2.54,R=as.numeric(r[mode,]))
    }
    coverage[[length(coverage)+1L]] <- data.frame(Period=period,Sample=sample,
      N=nrow(a),Years=length(unique(a$Year)),FirstObservation=min(a$ObservationDate),
      LastObservation=max(a$ObservationDate),FirstKBDI=min(a$KBDIDate),
      LastKBDI=max(a$KBDIDate))
  }
  keep <- common&period_ok
  a <- d[keep,]
  z <- f[keep,,drop=FALSE]
  r <- correlations(a$DeficitMm,z,a)
  # Cross-check Pearson centering against a regression residual calculation.
  stopifnot(isTRUE(all.equal(as.numeric(r['MonthAnomaly',]),as.numeric(cor(
    residuals(lm(a$DeficitMm~factor(a$Month))),
    residuals(lm(z~factor(a$Month))))),tolerance=1e-10)))
  for (mode in rownames(r)) {
    results[[length(results)+1L]] <- data.frame(Period=period,Adjustment=mode,
      N=nrow(a),Years=length(unique(a$Year)),features,R=as.numeric(r[mode,]))
  }
  # Same-date sensitivity on one shared subset for both alignment conventions.
  sk <- same_ok[keep]
  sr <- correlations(a$DeficitSameDateMm[sk],z[sk,,drop=FALSE],a[sk,])
  pr <- correlations(a$DeficitMm[sk],z[sk,,drop=FALSE],a[sk,])
  for (align in c('PreviousDayShared','SameDateShared')) for(mode in rownames(r)) {
    results[[length(results)+1L]] <- data.frame(Period=period,Adjustment=paste(align,mode,sep='_'),
      N=sum(sk),Years=length(unique(a$Year[sk])),features,
      R=as.numeric(if(align=='SameDateShared')sr[mode,] else pr[mode,]))
  }
  # Resample paired, already-filtered sequences as whole calendar years.
  # Sufficient statistics permit exact recentering within each resample.
  years <- seq(min(a$Year),max(a$Year))
  group <- factor(a$YearMonth)
  ng <- as.numeric(table(group))
  gdate <- as.Date(paste0(levels(group),'-01'))
  gy <- match(as.integer(format(gdate,'%Y')),years)
  gm <- as.integer(format(gdate,'%m'))
  y <- a$DeficitMm
  sx <- rowsum(z,group,reorder=TRUE)
  sx2 <- rowsum(z^2,group,reorder=TRUE)
  sy <- as.numeric(rowsum(y,group,reorder=TRUE))
  sy2 <- as.numeric(rowsum(y^2,group,reorder=TRUE))
  sxy <- rowsum(z*y,group,reorder=TRUE)
  calc <- function(w,mode) {
    wg <- w[gy]
    take <- wg>0
    swx <- sx[take,,drop=FALSE]*wg[take]
    swy <- sy[take]*wg[take]
    nn <- ng[take]*wg[take]
    groups <- switch(mode,Raw=rep(1L,sum(take)),MonthAnomaly=gm[take],
      WithinYearMonth=seq_len(sum(take)))
    gx <- rowsum(swx,groups,reorder=TRUE)
    gyv <- as.numeric(rowsum(swy,groups,reorder=TRUE))
    gn <- as.numeric(rowsum(nn,groups,reorder=TRUE))
    cv <- colSums(sxy*wg)-colSums(gx*(gyv/gn))
    vx <- colSums(sx2*wg)-colSums(gx^2/gn)
    vy <- sum(sy2*wg)-sum(gyv^2/gn)
    cv/sqrt(vx*vy)
  }
  for (mode in rownames(r)) stopifnot(isTRUE(all.equal(
    unname(calc(rep(1,length(years)),mode)),as.numeric(r[mode,]),tolerance=1e-9)))
  # Independently verify the weighted bootstrap formula against literal paired
  # row replication with omitted and multiply sampled years.
  testw <- rep(c(0L,1L,2L),length.out=length(years))
  testrows <- rep(seq_len(nrow(a)),times=testw[match(a$Year,years)])
  direct <- correlations(y[testrows],z[testrows,,drop=FALSE],a[testrows,])
  for(mode in rownames(r)) stopifnot(isTRUE(all.equal(unname(calc(testw,mode)),
    as.numeric(direct[mode,]),tolerance=1e-9)))
  for (block in c(1L,2L)) {
    set.seed(SEED+block+if(period=='Full')0L else 100L)
    # Non-circular moving blocks of 1 or 2 consecutive calendar years; retain
    # no-data years in the calendar frame. Trim the final sampled block.
    weights <- replicate(B,{
      starts <- sample.int(length(years)-block+1L,ceiling(length(years)/block),replace=TRUE)
      ids <- as.vector(vapply(starts,function(s)s+seq_len(block)-1L,integer(block)))
      tabulate(ids[seq_along(years)],nbins=length(years))
    })
    for (mode in rownames(r)) {
      br <- vapply(seq_len(B),function(b)calc(weights[,b],mode),numeric(ncol(z)))
      baseline <- match(paste0('d',features$DepthInches,'_w1'),features$Name)
      # Positive gain means a stronger association in the EXPECTED negative direction.
      gain <- br[baseline,,drop=FALSE]-br
      observed_gain <- as.numeric(r[mode,baseline]-r[mode,])
      ci <- t(apply(br,1,quantile,c(.025,.975),na.rm=TRUE))
      gi <- t(apply(gain,1,quantile,c(.025,.975),na.rm=TRUE))
      boot_summary[[length(boot_summary)+1L]] <- data.frame(Period=period,
        Adjustment=mode,BlockYears=block,Replicates=B,N=nrow(a),features,
        R=as.numeric(r[mode,]),RLower=ci[,1],RUpper=ci[,2],
        Gain=observed_gain,GainLower=gi[,1],GainUpper=gi[,2])
      # Retain draws for the prespecified main comparison (5 cm, 28 days).
      j <- match('d2_w28',features$Name)
      boot_draws[[length(boot_draws)+1L]] <- data.frame(Period=period,
        Adjustment=mode,BlockYears=block,Replicate=seq_len(B),Gain=gain[j,])
    }
  }
}
metrics <- do.call(rbind,results)
bootstrap <- do.call(rbind,boot_summary)
write.csv(do.call(rbind,instant_results),file.path(out,'matched_depth_correlations.csv'),row.names=FALSE)
write.csv(metrics,file.path(out,'smoothing_correlations.csv'),row.names=FALSE)
write.csv(bootstrap,file.path(out,'bootstrap_intervals.csv'),row.names=FALSE)
write.csv(do.call(rbind,boot_draws),file.path(out,'primary_bootstrap_draws.csv'),row.names=FALSE)
write.csv(do.call(rbind,coverage),file.path(out,'sample_coverage.csv'),row.names=FALSE)
# Check whether requiring complete 56-day windows determines the main finding.
# These use less restrictive matched dates, still identical for all five depths.
selection <- list()
for(period in c('Full','2007-2024')) for(max_window in c(28L,56L)) {
  cols <- features$WindowDays<=max_window
  take <- target_ok&complete.cases(f[,cols,drop=FALSE])&
    (if(period=='Full')rep(TRUE,n) else d$Year>=2007&d$Year<=2024)
  rr <- correlations(d$DeficitMm[take],f[take,cols,drop=FALSE],d[take,])
  for(mode in rownames(rr)) selection[[length(selection)+1L]] <- data.frame(
    Period=period,MaxWindowDays=max_window,Adjustment=mode,N=sum(take),
    features[cols,],R=as.numeric(rr[mode,]))
}
write.csv(do.call(rbind,selection),file.path(out,'window_coverage_sensitivity.csv'),row.names=FALSE)
annual <- aggregate(cbind(CommonInstant=as.integer(instant),CommonAllWindows=as.integer(common)),
  list(Year=d$Year),sum)
write.csv(annual,file.path(out,'annual_coverage.csv'),row.names=FALSE)

# Direct memory diagnostic: calendar-lag correlations on identical endpoint pairs
# for all depths and KBDI. Each depth's month means use common instantaneous days.
memory <- list()
for(period in c('Full','2007-2024')) {
  po <- if(period=='Full')rep(TRUE,n) else d$Year>=2007&d$Year<=2024
  base <- instant&po
  v <- cbind(KBDI=d$DeficitMm,sm)
  va <- v
  for(j in seq_len(ncol(v))) {
    means <- tapply(v[base,j],d$Month[base],mean)
    va[,j] <- v[,j]-means[as.character(d$Month)]
  }
  for(lag in c(1L,7L,14L,28L,56L)) {
    ii <- (lag+1L):n
    ii <- ii[base[ii]&base[ii-lag]]
    for(mode in c('Raw','MonthAnomaly')) {
      vv <- if(mode=='Raw')v else va
      ac <- vapply(seq_len(ncol(vv)),function(j)cor(vv[ii,j],vv[ii-lag,j]),numeric(1))
      memory[[length(memory)+1L]] <- data.frame(Period=period,Adjustment=mode,
        LagDays=lag,N=length(ii),Variable=colnames(v),R=ac)
    }
  }
}
write.csv(do.call(rbind,memory),file.path(out,'calendar_lag_correlations.csv'),row.names=FALSE)
library(ggplot2)
plotdata <- subset(bootstrap,Period=='Full'&BlockYears==1&Adjustment %in% c('Raw','MonthAnomaly'))
plotdata$Depth <- factor(paste0(plotdata$DepthCm,' cm'),levels=paste0(DEPTHS*2.54,' cm'))
plotdata$Adjustment <- factor(plotdata$Adjustment,levels=c('Raw','MonthAnomaly'),
  labels=c('Original values','Seasonal cycle removed'))
p <- ggplot(plotdata,aes(WindowDays,-R,color=Depth,group=Depth))+
  geom_hline(yintercept=0,color='grey70')+
  geom_errorbar(aes(ymin=-RUpper,ymax=-RLower),width=1.2,alpha=.4)+
  geom_line(linewidth=.7)+geom_point(size=2)+facet_wrap(~Adjustment,ncol=2)+
  scale_x_continuous(breaks=WINDOWS)+scale_color_brewer(palette='Dark2')+
  labs(title='Does averaging soil moisture improve agreement with airport KBDI?',
    subtitle=sprintf('Wakulla SCAN; identical %s dates for all depths and windows',format(sum(common),big.mark=',')),
    x='Trailing averaging window (days; 1 = unaveraged)',
    y='Agreement with dryness (-Pearson r; higher = stronger)',color='Sensor depth',
    caption='Bars: pointwise 95% whole-year bootstrap intervals. Gaps are not filled.\nA stronger association does not establish a calibrated soil-water deficit.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
ggsave(file.path(out,'smoothing_comparison.png'),p,width=10,height=5.5,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
ggsave(file.path(out,'smoothing_comparison.pdf'),p,width=10,height=5.5,device=grDevices::pdf)

main <- subset(bootstrap,Period=='Full'&Adjustment=='MonthAnomaly'&
  BlockYears==1&DepthInches==2&WindowDays==28)
inst <- do.call(rbind,instant_results)
depth_table <- subset(inst,Period=='Full'&Sample=='CommonInstant'&Adjustment=='MonthAnomaly')
main_table <- subset(bootstrap,Period=='Full'&Adjustment=='MonthAnomaly'&BlockYears==1&DepthInches==2)
other_table <- subset(bootstrap,Period=='Full'&Adjustment=='MonthAnomaly'&BlockYears==1&WindowDays %in% c(1,28))
paired_depth <- reshape(other_table[c('DepthCm','WindowDays','R')],idvar='DepthCm',
  timevar='WindowDays',direction='wide')
fmt <- function(v) sprintf('%.3f',v)
report <- c('# Does soil-moisture memory help explain agreement with KBDI?',
  '', 'Analysis date: December 14, 2026. Exploratory, offline analysis of frozen observations.', '',
  sprintf('**The main test supports the memory explanation at 5 cm.** On %s identical dates, the correlation between airport KBDI and 5.08-cm moisture changes from %s for instantaneous moisture to %s for a 28-day trailing average after removing the month-of-year cycle.',
    format(main$N,big.mark=','),fmt(main_table$R[main_table$WindowDays==1]),fmt(main$R)),
  sprintf('The gain in the expected negative direction is %.3f (pointwise 95%% whole-year bootstrap interval %.3f to %.3f). This establishes an improvement in this descriptive association, not the physical cause or a calibrated soil-water estimate.',main$Gain,main$GainLower,main$GainUpper),
  '', '## Matched-date depth comparison', '',
  'First compare the five instantaneous sensors on the same 6,046 dates, spanning April 29, 1997 through September 23, 2024 (24 years with observations; substantial gaps). Month-of-year means are removed separately from soil moisture and KBDI on those paired dates.', '',
  '| Depth (cm) | Seasonal-anomaly correlation |', '|---|---:|',
  sprintf('| %.2f | %.3f |',depth_table$DepthCm,depth_table$R), '',
  'The broad advantage of deeper observations remains after controlling for differing observation dates. It is not perfectly monotonic at all periods or under all adjustments.', '',
  '## Averaging test', '',
  'The main averaging comparison uses 3,978 dates spanning June 23, 1997 through September 23, 2024, with observations in 22 years. Every depth and every window uses exactly these dates. Requiring 56 consecutive valid observations at every depth reduces the sample relative to the instantaneous comparison. These dates are not a continuous 22-year record.', '',
  '| 5.08-cm averaging window | Seasonal-anomaly r | Gain toward expected negative association | 95% interval for gain |',
  '|---|---:|---:|---:|',
  sprintf('| %s | %.3f | %.3f | %.3f to %.3f |',ifelse(main_table$WindowDays==1,'1 day',paste(main_table$WindowDays,'days')),main_table$R,
    main_table$Gain,main_table$GainLower,main_table$GainUpper), '',
  'The 28-day comparison was designated as the main test before inspecting these results. The other fixed windows describe sensitivity; their intervals are pointwise and not adjusted for multiple comparisons. No optimal averaging period is claimed.', '',
  '| Depth (cm) | Instantaneous r | 28-day mean r |', '|---|---:|---:|',
  sprintf('| %.2f | %.3f | %.3f |',paired_depth$DepthCm,paired_depth$R.1,paired_depth$R.28), '',
  'Averaging helps the shallowest sensor most. Adding a long trailing window to already persistent deeper moisture can delay its response relative to the current KBDI, weakening rather than improving agreement. This is a plausible interpretation, not a diagnosed process at Wakulla.', '',
  '![Averaging-window comparison](smoothing_comparison.png)', '',
  '## Robustness and direct memory diagnostics', '',
  'The 5.08-cm, 28-day comparison has the following results. Positive gain means the smoothed correlation is more negative than the instantaneous correlation on identical dates.', '',
  '| Period | Adjustment | Resampling block | Gain | 95% interval |', '|---|---|---|---:|---:|')
sens <- subset(bootstrap,DepthInches==2&WindowDays==28)
report <- c(report,sprintf('| %s | %s | %d year(s) | %.3f | %.3f to %.3f |',
  sens$Period,sens$Adjustment,sens$BlockYears,sens$Gain,sens$GainLower,sens$GainUpper), '',
  'Raw uses original values. MonthAnomaly subtracts each variable\'s paired-date month-of-year mean. WithinYearMonth subtracts each year/month mean, reducing the influence of persistent offsets and slow changes. It also removes some of the slow drought signal the memory hypothesis concerns. The shorter-period, two-year-block interval for WithinYearMonth includes zero; the result is less decisive under that stricter adjustment.', '',
  'The direct lag diagnostic uses actual calendar-day lags, common endpoints for all five sensors and KBDI, and month anomalies. At a 7-day lag, KBDI correlation is about 0.81, 5-cm moisture about 0.31, and 102-cm moisture about 0.83. That is consistent with greater persistence at 102 cm than at 5 cm. The 10-cm record also has very high persistence despite weak KBDI correspondence, demonstrating that persistence alone is insufficient and can reflect offsets or other processes. These descriptive lag correlations are not estimates of a single physical memory constant.', '',
  'The less restrictive 28-day-coverage sample retains 4,740 dates: the 5-cm seasonal-anomaly correlation changes from -0.178 to -0.305 with 28-day averaging. Same-date KBDI pairing on the main sample changes the corresponding correlations to -0.262 and -0.371; thus the improvement remains, though its magnitude is smaller. Details are in [window_coverage_sensitivity.csv](window_coverage_sensitivity.csv) and [smoothing_correlations.csv](smoothing_correlations.csv). The timing comparison uses an identical shared subset for both conventions.', '',
  '## Methods and provenance', '',
  '- Source: USDA NRCS Wakulla #1 SCAN (`2009:FL:SCAN`, 30.30585 N, 84.42477 W), approximately 12.03 km southwest of the Tallahassee airport reference station (`USW00093805`). In-ground volumetric moisture is percent; KBDI-equivalent deficit is millimeters. No unit conversion or index recalculation is performed here.',
  '- The prepared paired snapshot and original metadata/manifests were copied unchanged from the neighboring KBDI project. Original provider retrieval: October 15, 2026; requested data end: October 12, 2026. The primary V-only pairs end September 23, 2024. No current provider refresh or maintenance-history retrieval was performed for this test.',
  '- Use only V-flagged, finite 0-100% moisture. Retain the original airport index and its minimum 365 consecutive weather-day spin-up requirement. N, E, and other flags are excluded. No missing moisture or weather is filled.',
  '- DAILY SMS is an instantaneous midnight reading. Observation D is paired with nominal end-of-day KBDI D-1, retaining the previous analysis\'s alignment. A k-day mean uses midnight D and the preceding k-1 calendar days, with no future observations. All k measurements must be valid. Target-day KBDI must pass spin-up; a preceding moisture-only day need not have an eligible KBDI.',
  '- Windows: 1 (instantaneous), 7, 14, 28, and 56 days at all five depths. No gap is compressed. The main common sample requires all 25 depth/window combinations. All reported correlations are Pearson correlations.',
  '- Primary uncertainty: 2,000 paired calendar-year bootstrap replicates, seed 20261214 (deterministic offsets for period/block). Keep all dates from sampled years together, including the effects of overlapping trailing windows, and reestimate centering in each replicate. Two-year non-circular moving blocks are a sensitivity; empty calendar years remain in the sampling frame. Windows are computed on the true sequence before resampling, never across artificial bootstrap joins. Dependence extending beyond the selected blocks and structural sensor changes remain limitations.',
  '- Gain is r_instantaneous minus r_smoothed: positive means stronger agreement in the expected negative direction. Intervals use percentile bootstrap quantiles. Do not treat paired-day counts as independent sample sizes.',
  '- The runner checks frozen hashes, duplicates, depth units and dates, QC/spin-up agreement, consistent airport values across depths, rolling means against direct calculations including gaps, anomaly correlations against regression residuals, and bootstrap sufficient-statistic calculations against literal row replication.', '',
  '## Interpretation limits', '',
  'These results support temporal smoothing as one contributor to the depth pattern. They do not show that KBDI measures moisture at a specific depth, that depth alone causes stronger correlation, or that smoothing removes sensor problems. NRCS documents a loam conversion equation; sensor history and apparent level changes remain unresolved. Differing soil texture, roots, drainage, water-table influences, and the 12-km rainfall separation can also affect correspondence.', '',
  'Requiring complete windows selects a subset of the record; missingness may be informative. Month centering does not fully remove day-of-year seasonality. The 2007-2024 and within-year/month comparisons address some sensitivity without resolving those limitations. No exclusions or adjustments were chosen to improve agreement.', '',
  'The result is an exploratory check on airport-based indicators of local Tallahassee dryness. It does not establish citywide moisture conditions or validate the full historical KBDI trend. The analysis is in-sample and does not evaluate predictive skill.', '',
  '## Reproduce and inspect', '',
  'Run `Rscript soil-moisture-memory/run_analysis.R` from the repository root. Requires R, ggplot2 and jsonlite. All inputs are local and hashed; the neighboring repository is not required.', '',
  '- [Matched daily data](matched_daily.csv)',
  '- [Matched depth correlations](matched_depth_correlations.csv)',
  '- [All averaging correlations and timing sensitivities](smoothing_correlations.csv)',
  '- [Bootstrap intervals](bootstrap_intervals.csv)',
  '- [Primary bootstrap draws](primary_bootstrap_draws.csv)',
  '- [Sample coverage](sample_coverage.csv) and [annual coverage](annual_coverage.csv)',
  '- [Calendar-lag diagnostic](calendar_lag_correlations.csv)',
  '- [Window-coverage sensitivity](window_coverage_sensitivity.csv)',
  '- [Figure PDF](smoothing_comparison.pdf)', '',
  'Provider documentation: [station](https://wcc.sc.egov.usda.gov/nwcc/site?sitenum=2009), [sensors and midnight timing](https://wcc.sc.egov.usda.gov/nwcc/sensors?sitenum=2009), [loam conversion notes](https://wcc.sc.egov.usda.gov/nwcc/sitenotes?sitenum=2009).')
writeLines(report,file.path(out,'REPORT.md'))
cat('\nPrimary 28-day, 5-cm seasonal-anomaly comparison:\n')
print(main)
cat('\nCommon-date coverage:\n')
print(do.call(rbind,coverage))
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
jsonlite::write_json(list(analysis_date='2026-12-14',seed=SEED,replicates=B,
  windows_days=WINDOWS,primary='5.08 cm, 28-day trailing mean versus instantaneous; month anomalies; full period',
  bootstrap='Calendar-year blocks (1-year primary; 2-year sensitivity), paired statistics; recenter every resample',
  qc='V only, finite 0-100 percent, no imputation, complete trailing windows',
  timing='Midnight soil moisture D paired with end-of-day KBDI D-1; same-date sensitivity on shared dates',
  kbdi='Inherited index and 365-day gap/spin-up eligibility, no recalculation',
  inputs=as.list(setNames(manifest$MD5,manifest$File))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
