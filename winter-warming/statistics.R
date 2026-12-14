# Statistical functions for the separate frozen winter analysis.
hac_meat <- function(score,years,lag) {
  stopifnot(!anyDuplicated(years),all(diff(years)>0))
  meat <- crossprod(score)
  for(k in seq_len(lag)) {
    previous <- match(years-k,years); take <- which(!is.na(previous))
    cross <- crossprod(score[take,,drop=FALSE],score[previous[take],,drop=FALSE])
    meat <- meat+(1-k/(lag+1))*(cross+t(cross))
  }
  meat*nrow(score)/(nrow(score)-ncol(score))
}
fit_temperature <- function(year,y) {
  X <- cbind(Intercept=1,Decade=(year-2000)/10)
  m <- lm.fit(X,y)
  stopifnot(m$rank==2L,all(is.finite(m$coefficients)))
  # Independent formula-interface check.
  independent <- lm(y~I((year-2000)/10))
  stopifnot(max(abs(coef(independent)-m$coefficients))<1e-10)
  list(par=m$coefficients,bread=solve(crossprod(X)),
    score=X*m$residuals,mu=as.vector(X%*%m$coefficients),res=m$residuals,
    model_cov=vcov(independent),years=year,y=y,model='OLS',theta=NA_real_,
    gradient=NA_real_,verification=max(abs(coef(independent)-m$coefficients)))
}
nb_score <- function(par,X,y,offset) {
  eta <- as.vector(X%*%par[1:2])+offset; mu <- exp(eta); theta <- exp(par[3])
  ll <- lgamma(y+theta)-lgamma(theta)-lgamma(y+1)+theta*(log(theta)-log(theta+mu))+
    y*(eta-log(theta+mu))
  se <- theta*(y-mu)/(theta+mu)
  st <- digamma(y+theta)-digamma(theta)+log(theta/(theta+mu))+1-(theta+y)/(theta+mu)
  list(ll=ll,score=cbind(X*se,theta*st),mu=mu)
}
fit_count <- function(year,y,exposure,standard) {
  X <- cbind(Intercept=1,Decade=(year-2000)/10)
  z <- data.frame(y=y,t=X[,2],offset=log(exposure/standard))
  warning_text <- character()
  mass <- withCallingHandlers(tryCatch(MASS::glm.nb(y~t+offset(offset),data=z,
    control=glm.control(maxit=100)),error=function(e)NULL),warning=function(w) {
      warning_text <<- c(warning_text,conditionMessage(w));invokeRestart('muffleWarning')
    })
  if(is.null(mass))stop('Negative-binomial fit failed; investigate rather than silently changing the count model.')
  use_poisson <- !is.finite(mass$theta)||mass$theta>1e6
  if(use_poisson) {
    m <- glm(y~t+offset(offset),family=poisson(),data=z)
    mu <- fitted(m); H <- crossprod(X*sqrt(mu)); bread <- solve(H)
    return(list(par=unname(coef(m)),bread=bread,score=X*(y-mu),mu=mu,
      res=(y-mu)/sqrt(mu),model_cov=bread,years=year,y=y,model='Poisson limit',
      theta=Inf,gradient=max(abs(colSums(X*(y-mu)))),verification=0,
      warnings=paste(unique(warning_text),collapse='; ')))
  }
  init <- c(unname(coef(mass)),log(mass$theta))
  fn <- function(p)-sum(nb_score(p,X,y,z$offset)$ll)
  gr <- function(p)-colSums(nb_score(p,X,y,z$offset)$score)
  opt <- optim(init,fn,gr,method='BFGS',control=list(reltol=1e-12,maxit=1000))
  H <- optimHess(opt$par,fn,gr); H <- (H+t(H))/2
  stopifnot(max(abs(gr(opt$par)))<1e-4,min(eigen(H,symmetric=TRUE)$values)>0,
    max(abs(opt$par[1:2]-coef(mass)))<1e-5,
    abs(-fn(opt$par)-as.numeric(logLik(mass)))<1e-6)
  bread <- solve(H); ls <- nb_score(opt$par,X,y,z$offset)
  list(par=opt$par,bread=bread,score=ls$score,mu=ls$mu,
    res=(y-ls$mu)/sqrt(ls$mu+ls$mu^2/exp(opt$par[3])),model_cov=bread,
    years=year,y=y,model='NB2',theta=exp(opt$par[3]),gradient=max(abs(gr(opt$par))),
    verification=max(abs(opt$par[1:2]-coef(mass))),warnings=paste(unique(warning_text),collapse='; '))
}
summarize_fit <- function(f,lag) {
  cov <- f$bread%*%hac_meat(f$score,f$years,lag)%*%f$bread
  b <- unname(f$par[2]); se <- sqrt(cov[2,2]); istemp <- f$model=='OLS'
  crit <- if(istemp)qt(.975,length(f$years)-2) else qnorm(.975)
  p <- if(istemp)2*pt(-abs(b/se),length(f$years)-2) else 2*pnorm(-abs(b/se))
  trans <- if(istemp)identity else function(x)100*expm1(x)
  x <- cbind(1,(c(min(f$years),max(f$years))-2000)/10)
  ends <- as.vector(x%*%f$par[1:2]);if(!istemp)ends <- exp(ends)
  old <- match(f$years-1,f$years); take <- which(!is.na(old))
  row <- data.frame(N=length(f$years),FirstYear=min(f$years),LastYear=max(f$years),
    Model=f$model,Estimate=trans(b),Lower=trans(b-crit*se),Upper=trans(b+crit*se),
    LogSlope=if(istemp)NA_real_ else b,SlopeSE=se,P=p,HolmP=NA_real_,
    Units=if(istemp)'F/decade' else 'percent/decade',FittedFirst=ends[1],FittedLast=ends[2],
    ModelLower=trans(b-crit*sqrt(f$model_cov[2,2])),
    ModelUpper=trans(b+crit*sqrt(f$model_cov[2,2])),Theta=f$theta,
    ResidualLag1=if(length(take)>2)cor(f$res[take],f$res[old[take]]) else NA_real_,
    Gradient=f$gradient,IndependentDifference=f$verification)
  years <- seq(min(f$years),max(f$years)); X <- cbind(1,(years-2000)/10)
  eta <- as.vector(X%*%f$par[1:2]); ss <- sqrt(rowSums((X%*%cov[1:2,1:2])*X))
  tf <- if(istemp)identity else exp
  list(row=row,curve=data.frame(EndingYear=years,Mean=tf(eta),Lower=tf(eta-crit*ss),Upper=tf(eta+crit*ss)))
}
# Numerical checks: calendar-lag spacing, score scaling and t-based intervals.
test_statistics <- function() {
  set.seed(19612026)
  yr <- 1962:2026;y <- .4*(yr-2000)/10+rnorm(length(yr))
  f <- fit_temperature(yr,y)
  # Explicit independent lag-pair loop agrees with matrix construction.
  U <- f$score; direct <- crossprod(U)
  for(k in 1:4)for(i in seq_along(yr)) {
    j <- which(yr==yr[i]-k)
    if(length(j))direct <- direct+(1-k/5)*(tcrossprod(U[i,],U[j,])+tcrossprod(U[j,],U[i,]))
  }
  direct <- direct*length(yr)/(length(yr)-2)
  stopifnot(max(abs(direct-hac_meat(U,yr,4)))<1e-9)
  keep <- yr!=1980
  gap <- hac_meat(U[keep,],yr[keep],4)
  compressed <- hac_meat(U[keep,],seq_len(sum(keep)),4)
  stopifnot(max(abs(gap-compressed))>1e-5)
}
