#!/usr/bin/env Rscript
# Complete-calendar-year precipitation rankings for the 1961-forward record.
for(p in c('data.table','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/daily-weather/ghcnd-2026-12-15')
prior <- file.path(root,'annual-rainfall-v1')
out <- file.path(root,'annual-rankings-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
inputs <- c(annual=file.path(prior,'primary_annual_rainfall_inches.csv'),
  all_variants=file.path(prior,'annual_precipitation_totals_coverage.csv'),
  daily=file.path(prior,'daily_precipitation_audit.csv'),
  prior_inputs=file.path(prior,'input_manifest.json'),prior_manifest=file.path(prior,'analysis_manifest.json'),
  prior_checks=file.path(prior,'verification.json'))
stopifnot(all(file.exists(inputs)),all(unlist(jsonlite::fromJSON(inputs[['prior_checks']]))))
py <- paste('import pathlib,hashlib,json,sys;',
  'm=json.loads(pathlib.Path(sys.argv[1]).read_text());',
  'assert all(hashlib.sha256(pathlib.Path(v["path"]).read_bytes()).hexdigest()==v["sha256"] for v in m.values())')
verified <- system2('python3',c('-c',shQuote(py),shQuote(inputs[['prior_inputs']])),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verified,'status')))stop(paste(verified,collapse='\n'))
old_manifest <- jsonlite::fromJSON(inputs[['prior_manifest']])
old_code <- unlist(old_manifest$code_md5)
stopifnot(all(unname(tools::md5sum(names(old_code)))==unname(old_code)))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)) {
  saved <- fread(mf);stopifnot(identical(saved$Key,hashes$Key),identical(saved$MD5,hashes$MD5))
} else fwrite(hashes,mf)
annual <- fread(inputs[['annual']])[Year>=1961L]
daily <- fread(inputs[['daily']]);daily <- daily[Year>=1961L]
daily[,DATE:=as.Date(DATE)]
stopifnot(!anyDuplicated(daily$DATE),all(diff(daily$DATE)==1L))
# Recheck complete-year membership and exact sums from the saved daily audit.
independent <- daily[,.(ExpectedDays=.N,ValidDays=sum(PrimaryValid),Complete=all(PrimaryValid),
  SumTenthsMM=if(all(PrimaryValid))as.numeric(sum(PrimaryTenthsMM)) else NA_real_),by=Year]
check <- merge(annual,independent,by='Year',suffixes=c('Saved','Checked'))
stopifnot(nrow(check)==nrow(annual),all(check$ExpectedDaysSaved==check$ExpectedDaysChecked),
  all(check$ValidDaysSaved==check$ValidDaysChecked),all(check$AllDaysValid==check$Complete),
  all(check[Eligible==TRUE,TotalTenthsMM==SumTenthsMM]),
  max(abs(annual[Eligible==TRUE,TotalInches-TotalTenthsMM/254]))<1e-10,
  all(annual[Eligible==TRUE,ValidDays==ExpectedDays&CompleteMonths==12L&Coverage==1]),
  all(is.na(annual[Eligible==FALSE,TotalInches])))
rank_years <- function(z) {
  wet <- copy(z[Eligible==TRUE]);setorder(wet,-TotalTenthsMM,Year)
  dry <- copy(z[Eligible==TRUE]);setorder(dry,TotalTenthsMM,Year)
  wet[,`:=`(Direction='Wettest',Rank=seq_len(.N))]
  dry[,`:=`(Direction='Driest',Rank=seq_len(.N))]
  rbind(wet,dry)
}
ranked <- rank_years(annual)
top <- ranked[Rank<=10L];setorder(top,Direction,Rank)
stopifnot(nrow(top)==20L,all(diff(ranked[Direction=='Driest',TotalTenthsMM])>=0),
  all(diff(ranked[Direction=='Wettest',TotalTenthsMM])<=0),
  !any(top$Year %in% annual[Eligible==FALSE,Year]))
fwrite(annual,file.path(out,'annual_totals_and_coverage_1961_forward.csv'))
fwrite(annual[Eligible==FALSE],file.path(out,'excluded_years.csv'))
fwrite(ranked,file.path(out,'all_annual_rainfall_rankings.csv'))
fwrite(top,file.path(out,'top_ten_driest_and_wettest_years.csv'))
# Existing provider-only and post-move comparisons retain their own year sets.
variants <- fread(inputs[['all_variants']])[Year>=1961L&Variant %in% c('Primary','ProviderOnly')]
sensitivity <- rbindlist(lapply(c('Primary','ProviderOnly'),function(variant)
  rbindlist(lapply(c(1961L,1962L),function(first_year) {
    z <- rank_years(variants[Variant==variant&Year>=first_year])
    z[,MinimumYear:=first_year];z[Rank<=10L]
  }))))
fwrite(sensitivity,file.path(out,'top_ten_source_and_start_year_sensitivities.csv'))
wet <- top[Direction=='Wettest'][order(Rank)];dry <- top[Direction=='Driest'][order(Rank)]
years <- annual[Eligible==TRUE,Year]
writeLines(c('# Ten driest and wettest calendar years, 1961 onward','',
  sprintf('Ranked by total calendar-year precipitation at Tallahassee airport from %d through %d: %d complete years. Daily observations supply annual totals; hourly accumulations are not summed.',min(years),max(years),length(years)),'',
  '| Rank | Driest year | Total, inches | Wettest year | Total, inches |',
  '|---:|---:|---:|---:|---:|',
  sprintf('| %d | %d%s | %.2f | %d%s | %.2f |',dry$Rank,dry$Year,
    ifelse(dry$Straddles1961Move,'*',''),dry$TotalInches,wet$Year,
    ifelse(wet$Straddles1961Move,'*',''),wet$TotalInches),'',
  '*1961 spans the March 29 airport relocation and is included to match the requested 1961-forward period. A separate 1962-forward sensitivity excludes it.','',
  'Only complete January-December totals are ranked. The year 2004 has three unavailable daily amounts and is excluded; 2026 is unfinished and excluded. Partial totals are never ranked against complete years, scaled to a full year, or filled with zero.','',
  'The primary annual-rainfall release supplies quality-screened daily amounts and its documented August 18, 2025 trace supplement from the preserved official NOAA monthly daily summary. The 2025 year is therefore complete in the supplemented primary analysis; a provider-only sensitivity excludes it. No new repair or supplement is introduced.','',
  'Ranks use native integer tenths of millimeters before conversion to inches (divide by 254). Displayed totals are rounded to two decimals; exact ties are ordered by year. Complete-year status and totals are independently rechecked against the saved daily audit. All source and prior-code hashes are verified.','',
  'These are airport-based recorded precipitation totals, including liquid-equivalent frozen precipitation. Source, gauge and observing-history limitations remain those documented in the preceding annual-rainfall analysis. This ranking does not estimate trends or rainfall intensity.','',
  'Run `Rscript annual-rainfall/rank_years.R` after the annual rainfall analysis. Outputs remain in Git-ignored local-data/daily-weather/ghcnd-2026-12-15/annual-rankings-v1/. Earlier temperature and rainfall reports and snapshots remain unchanged.','',
  'Main files: top_ten_driest_and_wettest_years.csv, all_annual_rainfall_rankings.csv, annual_totals_and_coverage_1961_forward.csv, excluded_years.csv, top_ten_source_and_start_year_sensitivities.csv, input_manifest.csv and verification.json.'),file.path(out,'REPORT.md'))
jsonlite::write_json(list(prior_source_and_code_hashes_verified=TRUE,
  complete_calendar_year_membership_rechecked=TRUE,annual_totals_recomputed_from_daily_audit=TRUE,
  native_integer_sorting_and_inch_conversion_verified=TRUE,incomplete_years_not_ranked=TRUE,
  top_ten_order_and_membership_verified=TRUE,generated_files_git_ignored_and_untracked=TRUE,
  input_md5=as.list(setNames(hashes$MD5,hashes$Key)),
  code_md5=unname(tools::md5sum(file.path(code,'rank_years.R')))),
  file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
print(top[,.(Direction,Rank,Year,TotalInches,Straddles1961Move)])
