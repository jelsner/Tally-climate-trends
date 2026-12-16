# Conditional daily-temperature and summer-average quantiles, with year blocks.
weighted_four <- function(g,counts=rep(1L,65L)) {
  w <- g$Frequency*counts[match(g$Year,years)];take <- w>0
  X <- cbind(1,(g$Year[take]-2000)/10);y <- g$TemperatureF[take];w <- w[take]
  rq_four(X*w,y*w)
}
model_data <- function(variant,model,element) {
  if(model=='Daily')summer[Variant==variant,.(Frequency=.N),
    by=.(Year,TemperatureF=get(if(element=='TMIN')'LowF' else 'HighF'))][order(Year,TemperatureF)] else
    annual[Variant==variant,.(Year,TemperatureF=get(if(element=='TMIN')'MeanLowF' else 'MeanHighF'),Frequency=1L)][order(Year)]
}
QMODELS <- c('Daily','SummerMean');QELEMENTS <- 'TMAX'
qpoints <- list();qcurve_sensitivity <- list();qchecks <- list();qdata <- list();qbeta <- list()
for(variant in unique(annual$Variant))for(model in QMODELS)for(element in QELEMENTS) {
  g <- model_data(variant,model,element);f <- weighted_four(g)
  X <- cbind(1,(g$Year-2000)/10);w <- g$Frequency
  if(variant=='Primary') {
    key <- paste(model,element,sep='_');qdata[[key]] <- g;qbeta[[key]] <- f$coefficients
  }
  for(j in seq_along(TAUS)) {
    beta <- f$coefficients[,j];tau <- TAUS[j]
    qpoints[[length(qpoints)+1L]] <- data.table(Variant=variant,Model=model,Element=element,Tau=tau,
      Summers=uniqueN(g$Year),Observations=sum(g$Frequency),Intercept=beta[1],Estimate=beta[2],Nonunique=f$nonunique[j])
    qcurve_sensitivity[[length(qcurve_sensitivity)+1L]] <- data.table(Variant=variant,Model=model,
      Element=element,Tau=tau,Year=years,Fitted=as.numeric(cbind(1,(years-2000)/10)%*%beta))
    if(variant=='Primary') {
      fn <- quantreg::rq.fit.fnb(X*w,g$TemperatureF*w,tau=tau,eps=1e-8)
      loss <- sum(w*(g$TemperatureF-X%*%beta)*(tau-(g$TemperatureF-X%*%beta<0)))
      other <- check_loss(g$TemperatureF*w-(X*w)%*%fn$coefficients,tau)
      stopifnot(abs(loss-other)<1e-3)
      expanded_loss <- loss
      if(model=='Daily') {
        a <- summer[Variant=='Primary'];xx <- cbind(1,(a$Year-2000)/10)
        yy <- a[[if(element=='TMIN')'LowF' else 'HighF']]
        expanded <- rq_checked(xx,yy,tau)
        expanded_loss <- check_loss(yy-xx%*%expanded$coefficients,tau)
        stopifnot(abs(loss-expanded_loss)<1e-5)
      } else stopifnot(abs(loss-enumerated_losses(X[,2],g$TemperatureF,taus=tau))<1e-6)
      qchecks[[length(qchecks)+1L]] <- data.table(Model=model,Element=element,Tau=tau,WeightedBRLoss=loss,
        FNLoss=other,ExpandedLoss=expanded_loss,MaximumCoefficientDifference=max(abs(beta-fn$coefficients)),
        NonuniqueBR=f$nonunique[j])
    }
  }
}
qpoints <- rbindlist(qpoints);qcurve_sensitivity <- rbindlist(qcurve_sensitivity)
fwrite(qpoints,file.path(out,'quantile_point_estimates_source_sensitivities.csv'))
fwrite(qcurve_sensitivity,file.path(out,'quantile_fitted_source_sensitivities.csv'))
fwrite(rbindlist(qchecks),file.path(out,'quantile_independent_objective_checks.csv'))
qsettings <- data.table(BlockLength=c(4L,1L,8L),Replicates=c(9999L,4999L,4999L),Seed=19622026L+c(4L,1L,8L))
qdraws <- list();qdiag <- list();qsolver <- list()
for(s in seq_len(nrow(qsettings))) {
  L <- qsettings$BlockLength[s];B <- qsettings$Replicates[s];set.seed(qsettings$Seed[s])
  cat('Summer quantile bootstrap: block length',L,';',B,'draws\n');flush.console()
  ids <- vapply(seq_len(B),function(b)circular_indices(65L,L,sample.int(65L,ceiling(65L/L),replace=TRUE)),integer(65L))
  counts <- vapply(seq_len(B),function(b)tabulate(ids[,b],nbins=65L),integer(65L))
  stopifnot(all(colSums(counts)==65L))
  fwrite(data.table(Replicate=seq_len(B),as.data.table(t(ids))),file.path(out,paste0('quantile_year_indices_L',L,'.csv.gz')))
  one <- list()
  for(key in names(qdata)) {
    g <- qdata[[key]];model <- strsplit(key,'_',fixed=TRUE)[[1]][1];element <- strsplit(key,'_',fixed=TRUE)[[1]][2]
    ints <- slopes <- matrix(NA_real_,B,4L);nu <- matrix(FALSE,B,4L)
    for(b in seq_len(B)) {
      f <- weighted_four(g,counts[,b]);ints[b,] <- f$coefficients[1,];slopes[b,] <- f$coefficients[2,];nu[b,] <- f$nonunique
      if(b<=10L)for(j in seq_along(TAUS)) {
        w <- g$Frequency*counts[match(g$Year,years),b];take <- w>0
        x <- cbind(1,(g$Year[take]-2000)/10)*w[take];y <- g$TemperatureF[take]*w[take]
        fn <- quantreg::rq.fit.fnb(x,y,tau=TAUS[j],eps=1e-8)
        delta <- abs(check_loss(y-x%*%f$coefficients[,j],TAUS[j])-check_loss(y-x%*%fn$coefficients,TAUS[j]))
        stopifnot(delta<1e-3)
        qsolver[[length(qsolver)+1L]] <- data.table(BlockLength=L,Replicate=b,Model=model,Element=element,
          Tau=TAUS[j],ObjectiveDifference=delta,MaximumCoefficientDifference=max(abs(fn$coefficients-f$coefficients[,j])))
      }
    }
    stopifnot(all(is.finite(ints)),all(is.finite(slopes)))
    first <- weighted_four(g,counts[,1]);stopifnot(max(abs(first$coefficients[2,]-slopes[1,]))<1e-8)
    qdiag[[length(qdiag)+1L]] <- data.table(BlockLength=L,Model=model,Element=element,Tau=TAUS,
      Replicates=B,NonuniqueWarnings=colSums(nu),Failures=0L)
    one[[key]] <- data.table(BlockLength=L,Model=model,Element=element,Replicate=rep(seq_len(B),each=4L),
      Tau=rep(TAUS,B),Intercept=as.vector(t(ints)),Slope=as.vector(t(slopes)),Nonunique=as.vector(t(nu)))
  }
  qdraws[[as.character(L)]] <- rbindlist(one)
  fwrite(qdraws[[as.character(L)]],file.path(out,paste0('quantile_bootstrap_coefficients_L',L,'.csv.gz')))
  set.seed(qsettings$Seed[s])
  stopifnot(identical(ids[,1],circular_indices(65L,L,sample.int(65L,ceiling(65L/L),replace=TRUE))))
}
qdraws <- rbindlist(qdraws);qdiag <- rbindlist(qdiag)
fwrite(qdiag,file.path(out,'quantile_bootstrap_diagnostics.csv'))
fwrite(qsettings,file.path(out,'quantile_bootstrap_settings.csv'))
fwrite(rbindlist(qsolver),file.path(out,'quantile_resample_objective_checks.csv'))
quantile_trends <- qdraws[,.(Replicates=.N,Lower=unname(quantile(Slope,.025,type=7)),
  Upper=unname(quantile(Slope,.975,type=7)),BonferroniLower=unname(quantile(Slope,.05/8,type=7)),
  BonferroniUpper=unname(quantile(Slope,1-.05/8,type=7)),BootstrapMedian=median(Slope)),by=.(BlockLength,Model,Element,Tau)]
quantile_trends <- merge(qpoints[Variant=='Primary'],quantile_trends,by=c('Model','Element','Tau'))
fwrite(quantile_trends,file.path(out,'summer_quantile_trends.csv'))
fwrite(quantile_trends[BlockLength==4L],file.path(out,'main_summer_quantile_trends.csv'))
pair_median <- merge(qdraws[Tau>.5],qdraws[Tau==.5,.(BlockLength,Model,Element,Replicate,MedianSlope=Slope)],
  by=c('BlockLength','Model','Element','Replicate'))
pair_median[,Difference:=Slope-MedianSlope]
q_median_contrasts <- pair_median[,.(Lower=unname(quantile(Difference,.025)),Upper=unname(quantile(Difference,.975)),
  BonferroniLower=unname(quantile(Difference,.05/6)),BonferroniUpper=unname(quantile(Difference,1-.05/6))),
  by=.(BlockLength,Model,Element,Tau)]
point_m <- merge(qpoints[Variant=='Primary'&Tau>.5],qpoints[Variant=='Primary'&Tau==.5,
  .(Model,Element,MedianEstimate=Estimate)],by=c('Model','Element'))
point_m[,Difference:=Estimate-MedianEstimate]
q_median_contrasts <- merge(q_median_contrasts,point_m[,.(Model,Element,Tau,Estimate=Difference)],by=c('Model','Element','Tau'))
fwrite(q_median_contrasts,file.path(out,'upper_minus_median_quantile_contrasts.csv'))
qinfluence <- rbindlist(lapply(years,function(year)rbindlist(lapply(names(qdata),function(key) {
  counts <- rep(1L,65);counts[match(year,years)] <- 0L;f <- weighted_four(qdata[[key]],counts)
  split <- strsplit(key,'_',fixed=TRUE)[[1]]
  data.table(OmittedYear=year,Model=split[1],Element=split[2],Tau=TAUS,Estimate=f$coefficients[2,],Nonunique=f$nonunique)
}))))
fwrite(qinfluence,file.path(out,'quantile_leave_one_summer_out.csv'))
q_influence_summary <- qinfluence[,.(MinimumSlope=min(Estimate),MaximumSlope=max(Estimate),
  OmissionGivingMinimum=OmittedYear[which.min(Estimate)],OmissionGivingMaximum=OmittedYear[which.max(Estimate)]),by=.(Model,Element,Tau)]
fwrite(q_influence_summary,file.path(out,'quantile_influence_summary.csv'))
qcross <- rbindlist(lapply(QMODELS,function(model)rbindlist(lapply(QELEMENTS,function(element) {
  a <- qcurve_sensitivity[Variant=='Primary'&Model==model&Element==element]
  rbindlist(lapply(seq_len(3),function(j) {
    lo <- a[Tau==TAUS[j]][order(Year)];hi <- a[Tau==TAUS[j+1]][order(Year)]
    data.table(Model=model,Element=element,Year=years,LowerTau=TAUS[j],UpperTau=TAUS[j+1],
      UpperMinusLower=hi$Fitted-lo$Fitted)[UpperMinusLower< -1e-7]
  }))
}))))
fwrite(qcross,file.path(out,'quantile_line_crossings.csv'))
