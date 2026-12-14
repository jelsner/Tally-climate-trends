#!/usr/bin/env Rscript
# Offline reproduction of historical Tallahassee/global-warming trend ratios.
# Run: Rscript warming-normalization/run_analysis.R
# Dependencies: MASS (recommended with R) and sandwich. No automatic installs.

args <- commandArgs(trailingOnly = TRUE)
if (any(args %in% c('--help', '-h'))) {
  cat('Usage: Rscript warming-normalization/run_analysis.R [--repo-root=PATH] [--output-dir=PATH]\n',
      'Defaults: repository is the parent of this script directory; results go beside the script.\n',
      'Reads frozen inputs; never downloads or rewrites historical source files.\n', sep='')
  quit(status=0)
}
for (pkg in c('MASS','sandwich')) {
  if (!requireNamespace(pkg,quietly=TRUE)) {
    stop('Missing R package: ',pkg,'. Install it before rerunning.',call.=FALSE)
  }
}
file_arg <- grep('^--file=',commandArgs(),value=TRUE)
if (length(file_arg)!=1L) stop('Run this script with Rscript.',call.=FALSE)
script_dir <- dirname(normalizePath(sub('^--file=','',file_arg),mustWork=TRUE))
opts <- list('repo-root'=dirname(script_dir), 'output-dir'=file.path(script_dir,'results'))
for (arg in args) {
  if (!grepl('^--[^=]+=.+$',arg)) stop('Expected --option=VALUE: ',arg,call.=FALSE)
  name <- sub('^--([^=]+)=.*$','\\1',arg)
  if (!name %in% names(opts)) stop('Unknown option: ',name,call.=FALSE)
  opts[[name]] <- sub('^--[^=]+=','',arg)
}
repo <- normalizePath(path.expand(opts[['repo-root']]),mustWork=TRUE)
out <- path.expand(opts[['output-dir']])
inputs <- c(
  global=file.path(script_dir,'data','gistemp_global_snapshot.csv'),
  kbdi_annual=file.path(script_dir,'data','kbdi_annual_snapshot.csv'),
  kbdi_monthly=file.path(script_dir,'data','kbdi_monthly_snapshot.csv'),
  heat_annual=file.path(repo,'extension-2026','data','annual_counts.csv'),
  heat_daily=file.path(repo,'extension-2026','data','airport_daily_analysis.csv'))
if (any(!file.exists(inputs))) stop('Missing input(s): ',paste(inputs[!file.exists(inputs)],collapse=', '),call.=FALSE)
expected <- read.csv(file.path(script_dir,'data','source_manifest.csv'),stringsAsFactors=FALSE)
if (!setequal(expected$Key,names(inputs)) || anyDuplicated(expected$Key)) stop('Invalid source manifest.')
hashes <- unname(tools::md5sum(inputs))
if (any(hashes != expected$MD5[match(names(inputs),expected$Key)])) {
  stop('Source hash mismatch. Preserve this frozen release; prepare a separate version for updated data.',call.=FALSE)
}
FIRST <- 1945L; LAST <- 2025L
required <- function(d, cols) {
  if (!all(cols %in% names(d))) stop('Missing columns: ',paste(setdiff(cols,names(d)),collapse=', '))
}
unique_years <- function(d) {
  if (anyNA(d$Year) || anyDuplicated(d$Year)) stop('Missing or duplicate years.')
  d[order(d$Year),,drop=FALSE]
}
# Reproduce the existing lag-3 Newey-West local covariance convention.
fit_trend <- function(year,value) {
  keep <- is.finite(value) & is.finite(year)
  d <- unique_years(data.frame(Year=year[keep],Value=value[keep]))
  if (nrow(d)<20L) stop('Fewer than 20 eligible annual observations.')
  m <- lm(Value~Year,d)
  b <- unname(coef(m)[2])
  se <- unname(sqrt(diag(sandwich::NeweyWest(m,lag=3,prewhite=FALSE,adjust=TRUE)))[2])
  crit <- qt(.975,df.residual(m))
  list(slope=b,se=se,lower=b-crit*se,upper=b+crit*se,
       p=2*pt(-abs(b/se),df.residual(m)),n=nrow(d),first=min(d$Year),last=max(d$Year))
}
# GISTEMP annual J-D anomalies in Celsius, baseline 1951-1980.
g <- read.csv(inputs[['global']],skip=1,na.strings='***',check.names=FALSE)
required(g,c('Year','J-D'))
g <- unique_years(data.frame(Year=g$Year,GlobalAnomalyC=as.numeric(g[['J-D']])) )
g <- subset(g,Year>=FIRST & Year<=LAST)
stopifnot(identical(as.integer(g$Year),FIRST:LAST),all(is.finite(g$GlobalAnomalyC)))
gf <- fit_trend(g$Year,g$GlobalAnomalyC)
if (gf$slope<=0) stop('Global reference must be positive for this normalization.')

heat <- read.csv(inputs[['heat_annual']],stringsAsFactors=FALSE)
required(heat,c('year','observed_days','assumed_no_events_after_cutoff','TMAX_100','TMIN_77'))
heat$Year <- heat$year
heat <- unique_years(subset(heat,Year>=FIRST & Year<=LAST))
leap <- (heat$Year %%4==0 & heat$Year %%100!=0) | heat$Year %%400==0
stopifnot(identical(as.integer(heat$Year),FIRST:LAST),
          all(heat$observed_days==365L+leap),
          all(tolower(heat$assumed_no_events_after_cutoff)=='false'))
for (v in c('TMAX_100','TMIN_77')) stopifnot(all(is.finite(heat[[v]])),all(heat[[v]]>=0),all(heat[[v]]==floor(heat[[v]])))
# Audit complete calendar dates and recalculate threshold counts from saved daily F.
daily <- read.csv(inputs[['heat_daily']],stringsAsFactors=FALSE)
required(daily,c('DATE','TMAX','TMIN'))
daily$DATE <- as.Date(daily$DATE)
if (anyNA(daily$DATE) || anyDuplicated(daily$DATE)) stop('Invalid or duplicate heat dates.')
daily <- daily[daily$DATE>=as.Date(paste0(FIRST,'-01-01')) & daily$DATE<=as.Date(paste0(LAST,'-12-31')),]
daily <- daily[order(daily$DATE),]
stopifnot(isTRUE(all.equal(daily$DATE,seq(as.Date(paste0(FIRST,'-01-01')),as.Date(paste0(LAST,'-12-31')),by='day'))),
          all(is.finite(daily$TMAX)),all(is.finite(daily$TMIN)))
daily$Year <- as.integer(format(daily$DATE,'%Y'))
audit <- aggregate(cbind(HotDays=as.integer(daily$TMAX>=100),HotNights=as.integer(daily$TMIN>=77)),
                   by=list(Year=daily$Year),FUN=sum)
stopifnot(identical(audit$Year,as.integer(heat$Year)),
          all(audit$HotDays==heat$TMAX_100),all(audit$HotNights==heat$TMIN_77))

k <- read.csv(inputs[['kbdi_annual']])
required(k,c('Year','MeanDeficit'))
k <- unique_years(subset(k,Year>=FIRST & Year<=LAST))
monthly <- read.csv(inputs[['kbdi_monthly']])
required(monthly,c('Year','Month','Days','KBDIDays','MeanDeficit'))
monthly <- subset(monthly,Year>=FIRST & Year<=LAST)
if (anyDuplicated(monthly[c('Year','Month')])) stop('Duplicate KBDI year-months.')
stopifnot(all(monthly$Month %in% 1:12),
          all(monthly$KBDIDays[is.finite(monthly$MeanDeficit)]==monthly$Days[is.finite(monthly$MeanDeficit)]))
# Confirm the annual deficit is the day-weighted mean of 12 eligible months.
for (yr in k$Year) {
  d <- subset(monthly,Year==yr)
  good <- nrow(d)==12L && all(is.finite(d$MeanDeficit))
  got <- k$MeanDeficit[k$Year==yr]
  if (good) stopifnot(is.finite(got),abs(got-weighted.mean(d$MeanDeficit,d$Days))<1e-8)
  else stopifnot(is.na(got))
}
annual_row <- function(f,label,unit) data.frame(
  Indicator=label,Unit=unit,N=f$n,FirstYear=f$first,LastYear=f$last,
  LocalSlopePerDecade=f$slope*10,LocalLower95PerDecade=f$lower*10,LocalUpper95PerDecade=f$upper*10,
  GlobalCPerDecade=gf$slope*10,PerGlobalDegree=f$slope/gf$slope,
  ConditionalLower95=f$lower/gf$slope,ConditionalUpper95=f$upper/gf$slope,P=f$p)
results <- rbind(
  annual_row(fit_trend(k$Year,k$MeanDeficit),'Annual mean KBDI-equivalent moisture deficit','mm'),
  annual_row(fit_trend(heat$Year,heat$TMAX_100),'Annual hot days: Tmax >=100 F','days/year'),
  annual_row(fit_trend(heat$Year,heat$TMIN_77),'Annual hot nights: Tmin >=77 F','nights/year'))
monthly_results <- do.call(rbind,lapply(1:12,function(m) {
  d <- subset(monthly,Month==m)
  cbind(Month=m,MonthName=month.name[m],annual_row(fit_trend(d$Year,d$MeanDeficit),'Monthly mean KBDI-equivalent moisture deficit','mm'))
}))
monthly_results$AdjustedP <- p.adjust(monthly_results$P,method='BH')
# Original NB2 log-link specification, refit over the requested 1945-2025 period.
heat$x <- (heat$Year-2000)/20
nb <- do.call(rbind,lapply(c('TMAX_100','TMIN_77'),function(v) {
  m <- MASS::glm.nb(reformulate('x',v),data=heat)
  if (!isTRUE(m$converged) || length(m$th.warn)) stop('Negative-binomial fit failed: ',v)
  mu <- as.numeric(predict(m,newdata=data.frame(x=(c(FIRST,LAST)-2000)/20),type='response'))
  data.frame(Indicator=v,N=nrow(heat),FirstYear=FIRST,LastYear=LAST,
    FittedAnnualCount1945=mu[1],FittedAnnualCount2025=mu[2],
    LogCountSlopePerYear=unname(coef(m)[2])/20,
    AverageCountIncreasePerDegree=diff(mu)/(gf$slope*(LAST-FIRST)),AnnualCountChange=diff(mu))
}))
# Denominator sensitivities: each local endpoint or its exact eligible years.
sensitivity <- do.call(rbind,lapply(seq_len(nrow(results)),function(i) {
  yrs <- if (i==1L) k$Year[is.finite(k$MeanDeficit)] else heat$Year
  eg <- subset(g,Year<=max(yrs)); mg <- subset(g,Year %in% yrs)
  b <- results$LocalSlopePerDecade[i]/10
  data.frame(Indicator=results$Indicator[i],CommonReference=results$PerGlobalDegree[i],
             MatchedEndpoint=b/fit_trend(eg$Year,eg$GlobalAnomalyC)$slope,
             MatchedEligibleYears=b/fit_trend(mg$Year,mg$GlobalAnomalyC)$slope)
}))
fmt <- function(x,digits=2) formatC(x,format='f',digits=digits)
md_table <- function(headers,rows) {
  c(paste0('| ',paste(headers,collapse=' | '),' |'),
    paste0('| ',paste(rep('---',length(headers)),collapse=' | '),' |'),
    apply(rows,1,function(x) paste0('| ',paste(x,collapse=' | '),' |')))
}
annual_table <- md_table(c('Annual indicator','Local trend per decade','Increase per global degree C','Conditional 95% interval','Eligible years'),
  cbind(results$Indicator,paste(fmt(results$LocalSlopePerDecade,3),results$Unit),
        paste(fmt(results$PerGlobalDegree),results$Unit),
        paste(fmt(results$ConditionalLower95),'to',fmt(results$ConditionalUpper95)),
        paste0(results$FirstYear,'-',results$LastYear,' (n=',results$N,')')))
month_table <- md_table(c('Month','mm per global degree C','Conditional 95% interval','Adjusted p','Last eligible year'),
  cbind(monthly_results$MonthName,fmt(monthly_results$PerGlobalDegree,1),
        paste(fmt(monthly_results$ConditionalLower95,1),'to',fmt(monthly_results$ConditionalUpper95,1)),
        fmt(monthly_results$AdjustedP,3),monthly_results$LastYear))
nb_table <- md_table(c('Indicator','Fitted annual count in 1945','Fitted annual count in 2025','Average annual count increase per degree C'),
  cbind(nb$Indicator,fmt(nb$FittedAnnualCount1945,3),fmt(nb$FittedAnnualCount2025,3),fmt(nb$AverageCountIncreasePerDegree)))
report <- c(
  '# Tallahassee climate trends per degree of global warming','',
  'This report expresses historical airport climate trends relative to global warming. The ratios describe co-trends; they do not attribute all local change to global warming or estimate a response to the next degree of warming.','',
  sprintf('The NASA GISTEMP v4 annual global land-ocean record gives a linear warming rate of **%s degrees C per decade** over 1945-2025 (81 years; 95%% interval %s to %s). Fitted warming over the 80 elapsed years is **%s degrees C**. This is a fitted change, not a raw endpoint difference.',fmt(gf$slope*10,4),fmt(gf$lower*10,4),fmt(gf$upper*10,4),fmt(gf$slope*80,3)),'',
  '## Annual indicators','',annual_table,'',
  'Hot days have daily maximum temperature at least 100 degrees F (approximately 37.8 degrees C); hot nights have daily minimum at least 77 degrees F (25 degrees C). A hot night here is a high daily minimum, not a separate sunset-to-sunrise measurement. All 81 heat years from 1945 through 2025 have complete calendar coverage. Saved counts were independently recalculated from daily observations, retaining the earlier integer-Fahrenheit processing and documented repairs. No partial 2026 counts enter these calculations.','',
  sprintf('Suggested communication: "Relative to global warming since 1945, Tallahassee airport trends correspond to approximately %s mm more annual mean modeled moisture deficit, %s additional very hot days per year, and %s additional very hot nights per year for each 1 degree C of global warming. This normalization does not attribute all local change to warming."',fmt(results$PerGlobalDegree[1],0),fmt(results$PerGlobalDegree[2],0),fmt(results$PerGlobalDegree[3],0)),'',
  '## What the water indicator means','',
  'KBDI is modeled moisture deficit rather than directly measured soil moisture or an annual water-loss flux. One KBDI point is equivalent to 0.254 mm of water deficit. Larger values mean drier modeled conditions. Annual mean deficit is the day-weighted average of 12 complete eligible months. Do not sum the monthly trends or multiply the mean deficit by 365 and label the result annual water loss. It does not measure municipal water supply, groundwater, or conditions in every neighborhood.','',
  sprintf('The annual KBDI fit retains %s eligible years spanning %s-%s. The August 18, 2025 weather gap and required 365-day restart/spin-up period exclude the 2025 annual mean. Existing KBDI settings, flags and exclusions are preserved (initial KBDI 400, fixed mean annual rainfall 60 inches). No missing rain was filled and the index was not recalculated here.',results$N[1],results$FirstYear[1],results$LastYear[1]),'',
  sprintf('Using a global reference ending with the last eligible annual KBDI year changes its normalized estimate from %s to %s mm per degree C. The full exact-eligible-year and endpoint sensitivity results are in [denominator_sensitivity.csv](denominator_sensitivity.csv).',fmt(sensitivity$CommonReference[1]),fmt(sensitivity$MatchedEndpoint[1])),'',
  '## Method and uncertainty','',
  'For an additive summary, each local linear time slope is divided by the global linear time slope. Both are ordinary least squares. This is a ratio of temporal trends, not a regression of local conditions on global temperature. The global anomaly baseline (1951-1980) does not affect the slope. Each monthly index uses the same annual-mean global reference. Warming has not been linear throughout the period; the results are period-dependent historical summaries. Station history and other local influences can contribute to local trends.','',
  'Local and global trend intervals use lag-3 Newey-West covariance, without prewhitening, finite-sample adjustment n/(n-2), and a t(n-2) reference. As in the existing KBDI analysis, covariance lags operate on retained annual observations when years are missing. Conditional local intervals divide the local limits by the observed positive global slope; they exclude uncertainty in that denominator and its covariance with local slopes. The global interval is reported separately above. These are pointwise intervals. The three annual comparisons are not multiplicity-adjusted.','',
  '## Check against the earlier heat count models','',
  'The earlier heat scripts use negative-binomial NB2 counts with a log-linear time trend. That multiplicative model differs from the primary additive linear summary above. Refit over 1945-2025, retaining zero-count years, it gives:','',nb_table,'',
  'The last column is the fitted 2025-minus-1945 annual count change divided by fitted global warming over that same period. It is a full-period secant average, not a constant instantaneous count response. Linear fits are descriptive additive summaries, not nonnegative count-generating forecast models. No original or frozen validation model is overwritten.','',
  '## Monthly moisture-deficit supplement','',month_table,'',
  'Monthly intervals use the same fixed-denominator convention. Adjusted p-values use Benjamini-Hochberg correction across the twelve local monthly tests; normalization by a positive fixed global slope does not change these tests. August-December have no eligible 2025 KBDI mean and end in 2024. Earlier missing or spin-up-affected months are also excluded.','',
  '## Sources and reproduction','',
  '- GISTEMP Team (2026), GISS Surface Temperature Analysis, version 4, NASA Goddard Institute for Space Studies. Frozen download accessed 2026-12-14: [NASA GISTEMP](https://data.giss.nasa.gov/gistemp/), [annual/monthly global CSV](https://data.giss.nasa.gov/gistemp/tabledata_v4/GLB.Ts+dSST.csv). Only 1945-2025 annual J-D values enter the analysis.',
  '- Lenssen et al. (2024), A GISTEMPv4 observational uncertainty ensemble, Journal of Geophysical Research: Atmospheres, 129, e2023JD040179. [DOI](https://doi.org/10.1029/2023JD040179).',
  '- KBDI annual/monthly processed snapshots copied without alteration from the neighboring KBDI repository. Its documented quality control and spin-up rules determine eligibility. [Index documentation](https://www.drought.gov/data-maps-tools/keetch-byram-drought-index).',
  '- Heat inputs are the existing `extension-2026/data/annual_counts.csv` and `airport_daily_analysis.csv`. See `extension-2026/README.md` and `REPORT.md` for source history, rounding, station checks, and documented NOAA LCD repairs. This script does not refresh weather observations.','',
  'From the repository root, run:','',
  '```sh','Rscript warming-normalization/run_analysis.R','```','',
  'Dependencies are R, MASS and sandwich. The script runs offline; it verifies frozen source hashes before computing results. It checks full daily heat coverage, threshold counts and KBDI monthly-to-annual aggregation. Outputs include this generated report, annual and monthly result CSVs, the global reference, negative-binomial comparison, denominator sensitivities, a coverage audit, input hashes and R session information.','')
# Write only generated files, after all data checks and fits succeed.
if (!dir.exists(out) && !dir.create(out,recursive=TRUE)) stop('Cannot create output directory: ',out)
out <- normalizePath(out,mustWork=TRUE)
save_csv <- function(d,name) write.csv(d,file.path(out,name),row.names=FALSE)
save_csv(results,'annual_per_degree.csv')
save_csv(monthly_results,'monthly_per_degree.csv')
save_csv(nb,'negative_binomial_check.csv')
save_csv(sensitivity,'denominator_sensitivity.csv')
save_csv(g,'global_annual_1945_2025.csv')
save_csv(data.frame(FirstYear=FIRST,LastYear=LAST,N=gf$n,SlopeCPerDecade=gf$slope*10,
  Lower95=gf$lower*10,Upper95=gf$upper*10,FittedChangeC=gf$slope*(LAST-FIRST)),'global_reference.csv')
save_csv(audit,'heat_count_audit.csv')
save_csv(data.frame(Key=names(inputs),Path=unname(inputs),MD5=hashes),'input_manifest.csv')
writeLines(report,file.path(out,'REPORT.md'),useBytes=TRUE)
capture.output(sessionInfo(),file=file.path(out,'session-info.txt'))
cat('Verified inputs and coverage. Results:\n')
print(results[c('Indicator','PerGlobalDegree','ConditionalLower95','ConditionalUpper95')],row.names=FALSE)
cat('\nGenerated report: ',file.path(out,'REPORT.md'),'\n',sep='')
