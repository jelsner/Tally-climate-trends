#!/usr/bin/env Rscript
library(MASS)
args <- commandArgs(trailingOnly=FALSE)
script <- sub("^--file=", "", args[grep("^--file=",args)])
root <- dirname(normalizePath(script))
a <- read.csv(file.path(root,"data/annual_counts.csv"))
set.seed(20192026)
validation <- list(); probs <- list(); k <- 1
for(e in c("TMAX_100","TMIN_77")) {
 for(en in c(2018,2025,2026)) {
  d <- subset(a,year<=en)
  f <- glm.nb(d[[e]] ~ I((year-2000)/20), data=d)
  se <- sqrt(vcov(f)[2,2])/20
  validation[[k]] <- data.frame(endpoint=e,end=en,beta=coef(f)[2]/20,se_MASS=se,theta=f$theta,loglik=as.numeric(logLik(f)),
   original_code_moe=100*expm1(se),fisher_lo95=100*expm1(coef(f)[2]/20-1.96*se),fisher_hi95=100*expm1(coef(f)[2]/20+1.96*se))
  mu <- exp(predict(f,newdata=data.frame(year=en)))
  probs[[k]] <- data.frame(endpoint=e,end=en,mean=mu,p_any_fitted_theta=1-pnbinom(0,mu=mu,size=f$theta),p_any_size1=1-pnbinom(0,mu=mu,size=1))
  k <- k+1
 }
}
write.csv(do.call(rbind,validation),file.path(root,"results/independent_MASS_verification.csv"),row.names=FALSE)
write.csv(do.call(rbind,probs),file.path(root,"results/exceedance_probability_audit.csv"),row.names=FALSE)

# Paired year-block bootstrap preserves association between daytime and nighttime counts.
contrasts <- list(); k <- 1
for(en in c(2018,2026)) {
 d <- subset(a,year<=en); n <- nrow(d)
 for(rep in 1:2000) {
  starts <- sample.int(n,ceiling(n/4),replace=TRUE)
  ix <- as.vector(sapply(starts,function(s) ((s-1+0:3)%%n)+1))[1:n]
  z <- d[ix,]
  b <- try(suppressWarnings(sapply(c("TMAX_100","TMIN_77"),function(e) coef(glm.nb(z[[e]]~I((year-2000)/20),data=z,control=glm.control(maxit=100)))[2]/20)),silent=TRUE)
  if(!inherits(b,"try-error") && all(is.finite(b))) {
   contrasts[[k]] <- data.frame(end=en,replicate=rep,day_beta=b[1],night_beta=b[2],night_minus_day=b[2]-b[1]);k<-k+1
  }
 }
}
write.csv(do.call(rbind,contrasts),file.path(root,"results/paired_block4_trend_bootstrap.csv"),row.names=FALSE)

h <- read.csv(file.path(root,"data/historical_count_draws.csv"))
out <- list(); k <- 1
for(el in c("TMAX","TMIN")) {
 endpoint <- if(el=="TMAX") "TMAX_100" else "TMIN_77"
 for(en in c(2018,2025,2026)) {
  modern <- data.frame(year=a$year[a$year<=en],count=a[[endpoint]][a$year<=en])
  for(rep in 0:499) {
   z <- rbind(h[h$element==el & h$replicate==rep,c("year","count")],modern)
   f <- glm.nb(count~I((year-2000)/20),data=z)
   b <- coef(f)[2]/20;se <- sqrt(vcov(f)[2,2])/20
   out[[k]] <- data.frame(element=el,end=en,replicate=rep,trend_pct=100*expm1(b),beta=b,se=se,
                          early_events=sum(z$count[z$year<1940]));k<-k+1
  }
 }
}
hist <- do.call(rbind,out)
write.csv(hist,file.path(root,"results/historical_trend_draws.csv"),row.names=FALSE)
cat("Independent MASS verification, paired block bootstrap, and historical fits complete.\n")
