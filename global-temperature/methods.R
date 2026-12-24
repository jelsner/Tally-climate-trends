# Correlations across years for a single calendar month, conditional on time.
control_matrix <- function(year,mode='linear') {
  t <- (year-2000)/10
  switch(mode,linear=cbind(1,t),quadratic=cbind(1,t,t^2),
    spline4=cbind(1,splines::ns(year,df=4,Boundary.knots=c(1962,2025))),
    linear_asos_step=cbind(1,t,as.numeric(year>=1997)),stop('Unknown trend control.'))
}
residual_pair <- function(year,local,global,mode='linear') {
  X <- control_matrix(year,mode)
  f <- lm.fit(X,cbind(Local=local,Global=global))
  stopifnot(f$rank==ncol(X))
  list(local=f$residuals[,1],global=f$residuals[,2],X=X,coefficients=f$coefficients)
}
association <- function(year,local,global,mode='linear',hac=TRUE) {
  keep <- is.finite(local)&is.finite(global)
  year <- year[keep];local <- local[keep];global <- global[keep]
  stopifnot(length(year)>=25L)
  f <- residual_pair(year,local,global,mode)
  l <- f$local;g <- f$global;plus <- g>0
  above <- l>0
  result <- c(N=length(year),FirstYear=min(year),LastYear=max(year),RawR=cor(local,global),
    R=cor(l,g),SpearmanR=cor(l,g,method='spearman'),GlobalAboveN=sum(plus),
    BothAboveN=sum(plus&above),LocalAboveN=sum(above),PAboveGivenGlobalAbove=mean(above[plus]),
    PAboveGivenGlobalBelow=mean(above[!plus]),BaselineAbove=mean(above),
    ProbabilityDifference=mean(above[plus])-mean(above[!plus]))
  if(hac){
    stopifnot(!anyDuplicated(year),all(diff(year)>0))
    X <- cbind(f$X,Global=global);model <- lm.fit(X,local)
    bread <- solve(crossprod(X));score <- X*model$residuals
    cov <- bread%*%hac_meat(score,year,3L)%*%bread
    j <- ncol(X);b <- unname(model$coefficients[j]);se <- sqrt(cov[j,j]);df <- length(year)-ncol(X)
    # Frisch-Waugh-Lovell identity independently verifies the partial coefficient.
    stopifnot(abs(b-sum(l*g)/sum(g*g))<1e-9,
      max(abs(crossprod(f$X,cbind(l,g))))<1e-8)
    result <- c(result,SlopeCperC=unname(b),SlopeSEHAC=se,
      PHAC=2*pt(-abs(b/se),df),ResidualLocalSDC=sd(l),ResidualGlobalSDC=sd(g))
  }
  result
}
block_indices <- function(n,length,starts) {
  unlist(lapply(starts,function(s)((s-1L+seq.int(0L,length-1L))%%n)+1L),use.names=FALSE)[seq_len(n)]
}
