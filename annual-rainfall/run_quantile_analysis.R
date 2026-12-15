#!/usr/bin/env Rscript
# Conditional quantile trends on the same complete post-move annual totals.
for(p in c('data.table','jsonlite','ggplot2','quantreg'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
if(length(commandArgs(TRUE)))stop('This frozen analysis accepts no arguments.')
root <- file.path(repo,'local-data','daily-weather','ghcnd-2026-12-15')
prior <- file.path(root,'annual-rainfall-v1');out <- file.path(root,'annual-quantiles-v1')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
py <- paste('import pathlib,json,hashlib,sys;',
  'm=json.loads(pathlib.Path(sys.argv[1]).read_text());',
  'assert all(hashlib.sha256(pathlib.Path(v["path"]).read_bytes()).hexdigest()==v["sha256"] for v in m.values());',
  'print("Previous annual-analysis source hashes verified.")')
verified <- system2('python3',c('-c',shQuote(py),shQuote(file.path(prior,'input_manifest.json'))),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verified,'status')))stop(paste(verified,collapse='\n'))
cat(paste(verified,collapse='\n'),'\n')
stopifnot(all(unlist(jsonlite::fromJSON(file.path(prior,'verification.json')))))
inputs <- c(annual=file.path(prior,'primary_annual_rainfall_inches.csv'),
  all_variants=file.path(prior,'annual_precipitation_totals_coverage.csv'),
  ols=file.path(prior,'annual_rainfall_trends.csv'),
  prior_inputs=file.path(prior,'input_manifest.json'),prior_verification=file.path(prior,'verification.json'),
  prior_manifest=file.path(prior,'analysis_manifest.json'),design=file.path(code,'QUANTILE_DESIGN.md'))
stopifnot(all(file.exists(inputs)))
hashes <- data.frame(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
manifest <- file.path(out,'input_manifest.csv')
if(file.exists(manifest)) {
  old <- read.csv(manifest);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else write.csv(hashes,manifest,row.names=FALSE)
source(file.path(code,'quantile_methods.R'));test_quantile_methods()
annual <- fread(inputs[['annual']])
z <- annual[Eligible==TRUE&Year>=1962&Year<=2025][order(Year)]
stopifnot(nrow(z)==63L,identical(z$Year,setdiff(1962:2025,2004L)),
  all(z$ValidDays==z$ExpectedDays),all(is.finite(z$TotalInches)),!anyDuplicated(z$Year))
fwrite(z,file.path(out,'analysis_years_and_totals.csv'))
X <- cbind(Intercept=1,Decade=(z$Year-2000)/10);y <- z$TotalInches
main <- rq_four(X,y);beta <- main$coefficients
enumerated <- enumerated_losses(X[,2],y)
independent <- rbindlist(lapply(seq_along(TAUS),function(j) {
  tau <- TAUS[j];f <- quantreg::rq.fit.fnb(X,y,tau=tau)
  original_loss <- check_loss(y-X%*%beta[,j],tau)
  other_loss <- check_loss(y-X%*%f$coefficients,tau)
  # An independent formula fit additionally checks year-to-decade scaling.
  per_year <- quantreg::rq(y~I(z$Year-2000),tau=tau,method='br')
  stopifnot(abs(original_loss-enumerated[j])<1e-6,abs(original_loss-other_loss)<1e-4,
    abs(unname(coef(per_year)[2])*10-beta[2,j])<1e-7)
  data.table(Tau=tau,BRLoss=original_loss,EnumerationMinimum=enumerated[j],FNLoss=other_loss,
    MaximumCoefficientDifference=max(abs(beta[,j]-f$coefficients)),NonuniqueBR=main$nonunique[j])
}))
fwrite(independent,file.path(out,'independent_solver_checks.csv'))

grid <- merge(data.table(Year=1962:2025),z[,.(Year,TotalInches)],by='Year',all.x=TRUE,sort=TRUE)
stopifnot(nrow(grid)==64L,identical(grid[!is.finite(TotalInches)]$Year,2004L))
GX <- cbind(Intercept=1,Decade=(grid$Year-2000)/10)
specs <- data.table(BlockLength=c(4L,1L,8L),Replicates=c(9999L,4999L,4999L),Seed=19622025L+c(4L,1L,8L))
draws <- list();diagnostics <- list();solver_audit <- list()
for(s in seq_len(nrow(specs))) {
  L <- specs$BlockLength[s];B <- specs$Replicates[s];set.seed(specs$Seed[s])
  cat('Resampling calendar blocks of length',L,'for',B,'replicates\n');flush.console()
  ints <- slopes <- matrix(NA_real_,B,4L);nonunique <- matrix(FALSE,B,4L)
  n_used <- n_unique <- integer(B);indices <- matrix(NA_integer_,B,64L)
  for(b in seq_len(B)) {
    ids <- circular_indices(64L,L,sample.int(64L,ceiling(64L/L),replace=TRUE))
    indices[b,] <- ids;keep <- is.finite(grid$TotalInches[ids]);selected <- ids[keep]
    n_used[b] <- length(selected);n_unique[b] <- uniqueN(grid$Year[selected])
    stopifnot(n_used[b]==64L-sum(ids==which(grid$Year==2004L)),n_unique[b]>=3L)
    bx <- GX[selected,,drop=FALSE];by <- grid$TotalInches[selected]
    f <- rq_four(bx,by);ints[b,] <- f$coefficients[1,];slopes[b,] <- f$coefficients[2,]
    nonunique[b,] <- f$nonunique
    if(b<=if(L==4L)100L else 20L)for(j in seq_along(TAUS)) {
      fn <- quantreg::rq.fit.fnb(bx,by,tau=TAUS[j])
      delta <- abs(check_loss(by-bx%*%f$coefficients[,j],TAUS[j])-
        check_loss(by-bx%*%fn$coefficients,TAUS[j]))
      stopifnot(is.finite(delta),delta<1e-4)
      solver_audit[[length(solver_audit)+1L]] <- data.table(BlockLength=L,Replicate=b,Tau=TAUS[j],
        ObjectiveDifference=delta,MaximumCoefficientDifference=max(abs(fn$coefficients-f$coefficients[,j])),
        NonuniqueBR=f$nonunique[j])
    }
  }
  stopifnot(all(is.finite(slopes)),all(is.finite(ints)))
  set.seed(specs$Seed[s])
  for(b in 1:3) {
    ids <- circular_indices(64L,L,sample.int(64L,ceiling(64L/L),replace=TRUE))
    stopifnot(identical(ids,indices[b,]))
    take <- ids[is.finite(grid$TotalInches[ids])]
    again <- rq_four(GX[take,,drop=FALSE],grid$TotalInches[take])
    stopifnot(max(abs(again$coefficients[2,]-slopes[b,]))<1e-8)
  }
  draws[[as.character(L)]] <- list(slopes=slopes,intercepts=ints,nonunique=nonunique)
  diagnostics[[as.character(L)]] <- data.table(BlockLength=L,Tau=TAUS,Replicates=B,
    NonuniqueWarnings=colSums(nonunique),MinimumUsedYears=min(n_used),MaximumUsedYears=max(n_used),
    MinimumUniqueYears=min(n_unique),MaximumUniqueYears=max(n_unique),Failures=0L)
  samples <- data.table(Replicate=seq_len(B),as.data.table(indices))
  setnames(samples,c('Replicate',sprintf('CalendarIndex%02d',1:64)))
  fwrite(samples,file.path(out,paste0('bootstrap_calendar_indices_L',L,'.csv.gz')))
  coefs <- data.table(BlockLength=L,Replicate=rep(seq_len(B),each=4L),Tau=rep(TAUS,B),
    Intercept=as.vector(t(ints)),Slope=as.vector(t(slopes)),Nonunique=as.vector(t(nonunique)),
    UsedYears=rep(n_used,each=4L),UniqueYears=rep(n_unique,each=4L))
  fwrite(coefs,file.path(out,paste0('bootstrap_coefficients_L',L,'.csv.gz')))
}
diagnostics <- rbindlist(diagnostics);fwrite(diagnostics,file.path(out,'bootstrap_diagnostics.csv'))
fwrite(specs,file.path(out,'bootstrap_settings.csv'))
solver_audit <- rbindlist(solver_audit);fwrite(solver_audit,file.path(out,'resample_solver_checks.csv'))

estimates <- list();contrasts <- list();curves <- list()
for(L in specs$BlockLength)for(j in seq_along(TAUS)) {
  b <- draws[[as.character(L)]]$slopes[,j]
  ci <- quantile(b,c(.025,.975),names=FALSE,type=7)
  family <- quantile(b,c(.05/(2*4),1-.05/(2*4)),names=FALSE,type=7)
  estimates[[length(estimates)+1L]] <- data.table(Tau=TAUS[j],Percentile=TAUS[j]*100,
    N=nrow(z),FirstYear=min(z$Year),LastYear=max(z$Year),BlockLength=L,Replicates=length(b),
    InterceptAt2000=beta[1,j],Estimate=beta[2,j],Lower=ci[1],Upper=ci[2],
    BonferroniLower=family[1],BonferroniUpper=family[2],BootstrapSE=sd(b),BootstrapMedian=median(b),
    NominalUpperTailSize=nrow(z)*(1-TAUS[j]),
    Fitted1962=as.numeric(GX[1,]%*%beta[,j]),Fitted2025=as.numeric(tail(GX,1)%*%beta[,j]),
    ObservedAboveLine=sum(y-X%*%beta[,j]>1e-7),OnFittedLine=sum(abs(y-X%*%beta[,j])<=1e-7),
    Units='inches/decade')
  if(j>1L) {
    dif <- b-draws[[as.character(L)]]$slopes[,1]
    ci <- quantile(dif,c(.025,.975),names=FALSE,type=7)
    fam <- quantile(dif,c(.05/(2*3),1-.05/(2*3)),names=FALSE,type=7)
    contrasts[[length(contrasts)+1L]] <- data.table(Tau=TAUS[j],ComparedWithTau=.50,BlockLength=L,
      Estimate=beta[2,j]-beta[2,1],Lower=ci[1],Upper=ci[2],BonferroniLower=fam[1],BonferroniUpper=fam[2])
  }
  if(L==4L) {
    fitted <- outer(GX[,2],b,'*')+rep(draws[[as.character(L)]]$intercepts[,j],each=nrow(grid))
    q <- t(apply(fitted,1,quantile,probs=c(.025,.975),names=FALSE,type=7))
    curves[[length(curves)+1L]] <- data.table(Year=grid$Year,Tau=TAUS[j],
      Fitted=as.numeric(GX%*%beta[,j]),Lower=q[,1],Upper=q[,2])
  }
}
estimates <- rbindlist(estimates);contrasts <- rbindlist(contrasts);curves <- rbindlist(curves)
fwrite(estimates,file.path(out,'quantile_trend_estimates_all_block_lengths.csv'))
fwrite(estimates[BlockLength==4L],file.path(out,'quantile_trend_estimates.csv'))
fwrite(contrasts,file.path(out,'upper_quantile_minus_median_contrasts.csv'))
fwrite(curves,file.path(out,'fitted_quantiles.csv'))

influence <- rbindlist(lapply(z$Year,function(year) {
  a <- z[Year!=year];f <- rq_four(cbind(1,(a$Year-2000)/10),a$TotalInches)
  data.table(OmittedYear=year,OmittedTotalInches=z[Year==year]$TotalInches,Tau=TAUS,
    Estimate=f$coefficients[2,],Nonunique=f$nonunique)
}))
fwrite(influence,file.path(out,'leave_one_year_out_quantiles.csv'))
influence_summary <- influence[,.(MinimumSlope=min(Estimate),MaximumSlope=max(Estimate),
  OmissionGivingMinimum=OmittedYear[which.min(Estimate)],OmissionGivingMaximum=OmittedYear[which.max(Estimate)]),by=Tau]
fwrite(influence_summary,file.path(out,'quantile_influence_summary.csv'))
provider <- fread(inputs[['all_variants']])[Variant=='ProviderOnly'&Eligible==TRUE&Year>=1962&Year<=2025][order(Year)]
stopifnot(identical(provider$Year,setdiff(z$Year,2025L)))
pf <- rq_four(cbind(1,(provider$Year-2000)/10),provider$TotalInches)
provider_sensitivity <- data.table(Tau=TAUS,N=nrow(provider),Estimate=pf$coefficients[2,],Nonunique=pf$nonunique)
stopifnot(max(abs(provider_sensitivity$Estimate-influence[OmittedYear==2025L]$Estimate))<1e-8)
fwrite(provider_sensitivity,file.path(out,'provider_only_quantile_slopes.csv'))
crossings <- rbindlist(lapply(seq_len(3L),function(j) {
  dif <- as.numeric(GX%*%(beta[,j+1]-beta[,j]))
  data.table(Year=grid$Year,LowerTau=TAUS[j],UpperTau=TAUS[j+1],UpperMinusLower=dif)[UpperMinusLower< -1e-7]
}))
fwrite(crossings,file.path(out,'quantile_line_crossings.csv'))
verification <- list(previous_source_hashes_and_verification_passed=TRUE,derived_inputs_hash_frozen=TRUE,
  identical_63_year_sample_verified=TRUE,all_calendar_year_values_preserved=TRUE,
  four_quantile_objective_minima_independently_verified=TRUE,Frisch_Newton_objective_agreement_verified=TRUE,
  per_year_to_per_decade_scaling_verified=TRUE,synthetic_quantile_and_block_tests_passed=TRUE,
  missing_2004_calendar_slot_retained=TRUE,all_quantiles_share_resampling_indices=TRUE,
  all_requested_resamples_finite_and_returned=TRUE,nonunique_warnings_recorded=TRUE,
  seeded_indices_and_refits_reproduced=TRUE,
  selected_resample_objectives_independently_checked=TRUE,paired_contrasts_use_same_draws=TRUE,
  influence_and_crossing_checks_saved=TRUE,all_outputs_Git_ignored_and_untracked=TRUE)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(input_md5=as.list(setNames(hashes$MD5,hashes$Key)),taus=TAUS,
  sample_years=z$Year,bootstrap=specs,interval='Percentile, type 7, approximate; pointwise 95% and Bonferroni families',
  quantreg_version=as.character(packageVersion('quantreg')),
  code_md5=as.list(tools::md5sum(file.path(code,c('run_quantile_analysis.R','quantile_methods.R','render_quantile_report.R'))))),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
source(file.path(code,'render_quantile_report.R'))
cat('\nPrimary quantile estimates:\n');print(estimates[BlockLength==4L,
  .(Percentile,N,Estimate,Lower,Upper,BonferroniLower,BonferroniUpper,Fitted1962,Fitted2025)])
cat('\nPaired slope contrasts:\n');print(contrasts[BlockLength==4L])
