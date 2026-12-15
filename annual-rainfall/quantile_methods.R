# Quantile fitting and calendar-block resampling, kept separate from OLS code.
TAUS <- c(.50,.75,.90,.95)
rq_checked <- function(X,y,tau) {
  nonunique <- FALSE
  f <- withCallingHandlers(quantreg::rq.fit.br(X,y,tau=tau,ci=FALSE),warning=function(w) {
    if(grepl('nonunique',conditionMessage(w),ignore.case=TRUE)) {
      nonunique <<- TRUE;invokeRestart('muffleWarning')
    } else stop('Unexpected quantile solver warning: ',conditionMessage(w))
  })
  b <- unname(f$coefficients)
  stopifnot(length(b)==ncol(X),all(is.finite(b)))
  list(coefficients=b,nonunique=nonunique)
}
rq_four <- function(X,y) {
  f <- lapply(TAUS,function(tau)rq_checked(X,y,tau))
  list(coefficients=vapply(f,`[[`,numeric(2),'coefficients'),
    nonunique=vapply(f,`[[`,logical(1),'nonunique'))
}
check_loss <- function(residual,tau)sum(residual*(tau-(residual<0)))
enumerated_losses <- function(x,y,taus=TAUS) {
  stopifnot(!anyDuplicated(x))
  ij <- combn(seq_along(x),2L)
  b <- (y[ij[2,]]-y[ij[1,]])/(x[ij[2,]]-x[ij[1,]])
  a <- y[ij[1,]]-b*x[ij[1,]]
  residual <- outer(y,a,'-')-outer(x,b,'*')
  vapply(taus,function(tau)min(colSums(residual*(tau-(residual<0)))),numeric(1))
}
circular_indices <- function(n,block_length,starts) {
  stopifnot(length(starts)*block_length>=n,all(starts %in% seq_len(n)))
  as.integer(c((outer(0:(block_length-1L),starts-1L,'+')%%n)+1L))[seq_len(n)]
}
test_quantile_methods <- function() {
  x <- -3:3;X <- cbind(1,x);y <- 10+2*x
  f <- rq_four(X,y)
  stopifnot(max(abs(f$coefficients-rbind(rep(10,4),rep(2,4))))<1e-8,
    max(abs(enumerated_losses(x,y)))<1e-8,
    identical(circular_indices(6L,4L,c(5L,2L)),c(5L,6L,1L,2L,2L,3L)))
  # The missing-year slot is kept in the resampling grid, not skipped by blocks.
  year <- 2001:2006;amount <- c(1,2,3,NA,5,6)
  ids <- circular_indices(6L,2L,c(3L,5L,1L))
  stopifnot(identical(year[ids[1:2]],c(2003L,2004L)),
    sum(is.finite(amount[ids]))==5L)
  invisible(TRUE)
}
