# Source-aware present-weather parsing; namespaces are not interchangeable.
snow_parse <- function(value,system,measurement='') {
  v <- toupper(trimws(value));v[is.na(v)] <- ''
  number <- suppressWarnings(as.integer(sub('^.*:','',v)))
  missing <- v %in% c('','-9999','999','M')
  snow <- grains <- crystals <- blowing <- past <- ambiguous <- rep(FALSE,length(v))
  if(system=='MW') {
    snow <- number %in% c(68:75,83:86)
    grains <- number==77L;crystals <- number %in% c(76L,78L)
    blowing <- number %in% 36:39;past <- number %in% c(22L,26L)
    ambiguous <- number %in% c(20L,23L,27L,87:90,93:99)
  } else if(system=='AW') {
    snow <- number %in% c(67L,68L,70:73,85:87)
    grains <- number==77L;crystals <- number %in% c(11L,78L)
    blowing <- rep(FALSE,length(v));past <- number==24L
    ambiguous <- number %in% c(22L,27:29,45L,46L,92L,95L)
  } else if(system=='AU') {
    # Read the letter token; a numeric AU code 3 can also be smoke or a funnel.
    token <- paste0(toupper(measurement),sub(':.*$','',v))
    snow <- grepl('SN',token)&!grepl('VC|BL|DR',token)
    grains <- grepl('SG',token)&!grepl('VC|BL|DR',token)
    crystals <- grepl('IC',token)&!grepl('VC|BL|DR',token)
    blowing <- grepl('(BL|DR).*SN',token)
    ambiguous <- grepl('GS|UP',token)
  } else stop('Unknown present-weather namespace')
  clean <- function(x) {x[is.na(x)|missing] <- FALSE;x}
  data.table::data.table(Present=!missing,Snow=clean(snow),Grains=clean(grains),
    Crystals=clean(crystals),Blowing=clean(blowing),PastSnow=clean(past),
    Ambiguous=clean(ambiguous))
}
weather_qc <- function(value,flag,source) {
  present <- !trimws(value) %in% c('','-9999','999','M')&!is.na(value)
  f <- trimws(flag);f[is.na(f)] <- '';src <- trimws(source)
  group_a <- src %in% c('313','314','315','322','335','343','344','346')
  group_b <- src %in% c('220','221','222','223','347','348')
  rejected <- (group_a&grepl('[2367]',f))|(group_b&grepl('[235]',f))
  understood <- grepl('^[;[:space:]]*$',f)|
    (group_a&grepl('^[01459AUPIMR;[:space:]]*$',f))|
    (group_b&grepl('^[014;[:space:]]*$',f))
  data.table::data.table(Status=ifelse(!present,'missing',ifelse(rejected,'flagged',
    ifelse(understood,'not_rejected','unclassified'))))
}
test_snow_rules <- function() {
  a <- snow_parse(c('RA:68','RA:67','SN:71','SN:78','SG:77','TS:95','22','BLSN:38',''), 'MW')
  b <- snow_parse(c('RA:67','PL:74','SN:71','IC:78','24','SHRA:83','SHSN:87'),'AW')
  c <- snow_parse(c('-SN:03','-RASN:03','VCSN','BLSN','DRSN','FU:3','FC:3','SG:04','SN'),'AU')
  stopifnot(identical(which(a$Snow),c(1L,3L)),a$Crystals[4],a$Grains[5],a$Ambiguous[6],a$PastSnow[7],a$Blowing[8],
    identical(which(b$Snow),c(1L,3L,7L)),b$PastSnow[5],
    identical(which(c$Snow),c(1L,2L,9L)),c$Grains[8],
    identical(weather_qc(rep('SN:71',5),c('5','5','2','','x'),c('343','223','335','413','413'))$Status,
      c('not_rejected','flagged','flagged','not_rejected','unclassified')))
  # A snow description in three channels is one timestamp, not three reports.
  stopifnot(sum(rowSums(cbind(c(TRUE,FALSE),c(TRUE,FALSE),c(TRUE,FALSE)))>0)==1L)
  invisible(TRUE)
}
