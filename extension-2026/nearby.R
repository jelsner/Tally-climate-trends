library(MASS)
args<-commandArgs(trailingOnly=FALSE)
root<-dirname(normalizePath(sub('^--file=','',args[grep('^--file=',args)])))
n<-read.csv(file.path(root,'data/nearby_annual_counts.csv'))
a<-read.csv(file.path(root,'data/annual_counts.csv'))
out<-list();k<-1
for(st in unique(n$station)) for(el in c('TMAX','TMIN')) {
 d<-subset(n,station==st & element==el & complete=='True' & year>=1940)
 if(nrow(d)<30) next
 endpoint<-if(el=='TMAX') 'TMAX_100' else 'TMIN_77'
 for(location in c('neighbor','airport_matched_years')) {
  y<-if(location=='neighbor') d$count_observed else a[[endpoint]][match(d$year,a$year)]
  f<-glm.nb(y~I((year-2000)/20),data=d)
  b<-coef(f)[2]/20;se<-sqrt(vcov(f)[2,2])/20
  out[[k]]<-data.frame(station=st,name=d$name[1],element=el,series=location,n=nrow(d),start=min(d$year),end=max(d$year),
    trend_pct=100*expm1(b),lo95=100*expm1(b-1.96*se),hi95=100*expm1(b+1.96*se));k<-k+1
 }
}
if(length(out)>0) {
 write.csv(do.call(rbind,out),file.path(root,'results/nearby_station_check.csv'),row.names=FALSE)
} else {
 write.csv(data.frame(note='No candidate had 30 fully observed calendar years for a threshold endpoint.'),file.path(root,'results/nearby_station_check.csv'),row.names=FALSE)
}
