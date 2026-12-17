# NOAA GHCNh MW/AW/AU namespaces are not interchangeable.
thunder_parse <- function(value,system,measurement='') {
  v <- toupper(trimws(value));v[is.na(v)] <- ''
  m <- toupper(trimws(measurement));m[is.na(m)] <- ''
  present <- !v %in% c('','-9999','999','M')
  number <- suppressWarnings(as.integer(sub('^.*:','',v)))
  current <- vicinity <- past <- lightning <- rep(FALSE,length(v))
  if(system=='MW') {
    current <- number %in% c(17L,95:99);past <- number %in% c(29L,91:94)
    lightning <- number==13L
  } else if(system=='AW') {
    current <- number %in% 90:96;past <- number==26L;lightning <- number==12L
  } else if(system=='AU') {
    token <- paste0(m,sub(':.*$','',v))
    vicinity <- grepl('TS',token)&(grepl('VC',token)|m=='4')
    current <- grepl('TS',token)&!vicinity
    lightning <- grepl('LTG',token)&!current&!vicinity
  } else stop('Unknown weather namespace')
  clean <- function(x) {x[is.na(x)|!present] <- FALSE;x}
  data.table::data.table(Present=present,Current=clean(current),Vicinity=clean(vicinity),
    Past=clean(past),Lightning=clean(lightning))
}
test_thunder_rules <- function() {
  m <- thunder_parse(c('TS:17','TS:95','96','99','29','RA:91','94','13','09',''),'MW')
  a <- thunder_parse(c('TS:90','TS:91','96','99','26','12','17'),'AW')
  u <- thunder_parse(c('TS','+TSRA:02','VCTS','VCTSRA:02','LTG','RA:02','TS',''),
    'AU',c('','','','','','','4','TS'))
  stopifnot(identical(which(m$Current),1:4),identical(which(m$Past),5:7),m$Lightning[8],
    identical(which(a$Current),1:3),a$Past[5],a$Lightning[6],
    identical(which(u$Current),1:2),identical(which(u$Vicinity),c(3L,4L,7L)),u$Lightning[5],
    !u$Current[8],sum(rowSums(cbind(m$Current,m$Current,m$Current))>0)==4L)
  invisible(TRUE)
}
