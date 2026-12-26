#!/usr/bin/env Rscript
library(data.table);library(ggplot2)
arg<-grep('^--file=',commandArgs(),value=TRUE);repo<-dirname(dirname(normalizePath(sub('^--file=','',arg))))
out<-file.path(repo,'local-data/climate-summary/2026-12-26/assets');dir.create(out,recursive=TRUE,showWarnings=FALSE)
theme_set(theme_minimal(base_size=13)+theme(panel.grid.minor=element_blank(),plot.title=element_text(face='bold'),plot.caption=element_text(hjust=0,size=10)))
ptype<-if(capabilities('aqua'))'quartz' else getOption('bitmapType')
saveplot<-function(name,p,w,h)ggsave(file.path(out,name),p,width=w,height=h,dpi=210,bg='white',device=grDevices::png,type=ptype)
f<-fread(file.path(repo,'local-data/climate-summary/2026-12-26/key_findings.csv'))
labels<-c('Winter mean daily minimum','Winter mean daily maximum','Winter mean','Hourly winter mean','Summer mean daily minimum','Summer mean daily maximum')
a<-f[Finding %in% labels];a[,Label:=factor(Finding,levels=rev(labels),labels=rev(c('Winter: average daily low','Winter: average daily high','Winter: daily midpoint mean','Winter: mean of 24 clock hours','Summer: average daily low','Summer: average daily high')))];a[,Season:=ifelse(grepl('Summer',Finding),'Summer','Winter')]
p<-ggplot(a,aes(Estimate,Label,color=Season))+geom_vline(xintercept=0,linetype=2,color='gray60')+geom_errorbar(aes(xmin=Lower,xmax=Upper),width=.16,orientation='y',linewidth=.7)+geom_point(size=2.8)+scale_color_manual(values=c(Winter='#236879',Summer='#b25d3c'),guide='none')+labs(x='Temperature trend (degrees F per decade)',y=NULL)+scale_x_continuous(limits=c(0,1.3),breaks=seq(0,1.25,.25))
saveplot('seasonal_warming_evidence.png',p,9,3.4)
# These monthly values summarize observed seasonality, not trends.
h<-file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15')
d<-fread(file.path(h,'dewpoint-climatology-v1/monthly_dewpoint_summary.csv'))[,.(Month,Value=MeanF,Panel='Mean dew point (degrees F)')]
t<-fread(file.path(h,'calendar-thunder-v1/monthly_thunder_frequencies.csv'))[Variant=='primary'&Period=='AllRecord'&Definition=='Current',.(Month,Value=DayPercent,Panel='Days with a thunderstorm code (%)')]
a<-rbind(d,t);a[,Panel:=factor(Panel,levels=c('Mean dew point (degrees F)','Days with a thunderstorm code (%)'))]
p<-ggplot(a,aes(Month,Value))+geom_line(color='#236879',linewidth=.8)+geom_point(color='#236879',size=2)+facet_wrap(~Panel,ncol=2,scales='free_y')+scale_x_continuous(breaks=c(1,3,5,7,9,11),labels=month.abb[c(1,3,5,7,9,11)])+labs(x=NULL,y=NULL)+theme(strip.text=element_text(face='bold',size=11))
saveplot('dewpoint_and_thunder_seasonality.png',p,9,2.7)
a<-fread(file.path(h,'wind-calendar-epochs-v1/seasonal_descriptive_differences.csv'))[Season=='Summer'&Variant%in%c('PrimaryMatchedFixedHour20','FixedHourMatchedPrimary')]
stopifnot(nrow(a)==2)
a[,Sampling:=factor(Variant,levels=c('PrimaryMatchedFixedHour20','FixedHourMatchedPrimary'),labels=c('All reports on matched days','One report per fixed hour'))]
a<-melt(a,id.vars='Sampling',measure.vars=c('1962-1991','1997-2026'),variable.name='Period',value.name='MPH')
p<-ggplot(a,aes(Sampling,MPH,fill=Period))+geom_col(position=position_dodge(width=.7),width=.6)+geom_text(aes(label=sprintf('%.2f',MPH)),position=position_dodge(width=.7),vjust=-.5,size=4)+scale_fill_manual(values=c('#236879','#b25d3c'),name=NULL)+scale_y_continuous(limits=c(0,17),expand=expansion(mult=c(0,.02)))+labs(x=NULL,y='Mean daily maximum (mph)')+theme(legend.position='bottom',panel.grid.major.x=element_blank(),axis.title.y=element_text(size=11))
saveplot('wind_sampling_comparison.png',p,9,2.8)
a<-fread(file.path(repo,'local-data/global-temperature/berkeley-2026-12-23/monthly-correlation-v1/monthly_correlations_and_probabilities.csv'))
p<-ggplot(a,aes(Month,R))+geom_hline(yintercept=0,linetype=2,color='gray55')+geom_linerange(aes(ymin=RLower,ymax=RUpper),color='#236879',linewidth=.7)+geom_line(color='#236879',linewidth=.7)+geom_point(aes(color='After removing linear trends'),size=2.5)+geom_line(aes(y=RawR),color='#b25d3c',linetype=3)+geom_point(aes(y=RawR,color='Before removing trends'),shape=1,size=2.5)+scale_color_manual(values=c('After removing linear trends'='#236879','Before removing trends'='#b25d3c'),name=NULL)+scale_x_continuous(breaks=1:12,labels=month.abb)+scale_y_continuous(limits=c(-.6,.8),breaks=seq(-.5,.75,.25))+labs(x=NULL,y='Airport/global temperature correlation')+theme(legend.position='bottom',axis.title.y=element_text(size=11),legend.text=element_text(size=11))
saveplot('global_temperature_correlations.png',p,9,3.6)
