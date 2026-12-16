# Common-calendar winter minima and whole-winter resampling.
WINDOWS <- c(1L,15L,31L,45L)
METHOD_LABELS <- c('Raw calendar-day mean','15-day centered mean','31-day centered mean','45-day centered mean')
WINDOW_LABEL <- setNames(METHOD_LABELS,WINDOWS)
calendar_curve <- function(mean_matrix,positions,width) {
  if(is.null(dim(mean_matrix)))mean_matrix <- matrix(mean_matrix,ncol=1)
  if(width==1L)return(mean_matrix[positions,,drop=FALSE])
  half <- (width-1L)/2L
  stopifnot(width%%2L==1L,min(positions)-half>=1L,max(positions)+half<=nrow(mean_matrix))
  cs <- rbind(0,apply(mean_matrix,2,cumsum))
  (cs[positions+half+1L,,drop=FALSE]-cs[positions-half,,drop=FALSE])/width
}
minima <- function(curves) {
  if(is.null(dim(curves)))curves <- matrix(curves,ncol=1)
  first <- apply(curves,2,function(y)which(y<=min(y)+1e-10)[1])
  value <- apply(curves,2,min)
  list(index=as.integer(first),value=value)
}
winter_indices <- function(n,block_length,starts) {
  stopifnot(length(starts)*block_length>=n)
  as.integer(c((outer(0:(block_length-1L),starts-1L,'+')%%n)+1L))[seq_len(n)]
}
calendar_label <- function(date)paste(month.name[as.integer(format(date,'%m'))],as.integer(format(date,'%d')))
test_calendar_methods <- function() {
  x <- matrix(1:151,ncol=1);p <- 31:120
  for(width in WINDOWS) {
    y <- calendar_curve(x,p,width)
    reference <- if(width==1L)x[p,1] else as.numeric(stats::filter(x[,1],rep(1/width,width),sides=2))[p]
    stopifnot(max(abs(y[,1]-reference))<1e-10)
  }
  stopifnot(minima(matrix(c(3,1,1,2),ncol=1))$index==2L,
    identical(winter_indices(6L,3L,c(5L,2L)),c(5L,6L,1L,2L,3L,4L)))
  dates <- as.Date('2000-12-01')+0:89
  # January 2 is two common-calendar days after December 31, not a large
  # negative day-of-year difference caused by the year boundary.
  stopifnot(which(format(dates,'%m-%d')=='01-02')-which(format(dates,'%m-%d')=='12-31')==2L)
  invisible(TRUE)
}
