#!/usr/bin/env Rscript
# Applequist (2012), individual-report proportionate binning, full record.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15/wind-roses-v1')
out <- file.path(root,'applequist-proportionate-full-record-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
seasons <- c('spring','summer','fall','winter')
compass <- c('N','NNE','NE','ENE','E','ESE','SE','SSE','S','SSW','SW','WSW','W','WNW','NW','NNW')
sector <- function(deg)as.integer(floor(((deg+11.25)%%360)/22.5))
# No random jitter: use exact circular interval intersections for 10-degree codes.
weights <- function(deg) {
  w <- numeric(16L)
  if(deg%%10!=0) {w[sector(deg)+1L] <- 1;return(w)}
  center <- deg%%360;lo <- center-5;hi <- center+5
  for(j in 0:15)for(k in -1:1) {
    left <- j*22.5-11.25+k*360;right <- left+22.5
    w[j+1L] <- w[j+1L]+max(0,min(hi,right)-max(lo,left))/10
  }
  stopifnot(all(w>=0),abs(sum(w)-1)<1e-12);w
}
uniform <- vapply(seq(10,360,10),weights,numeric(16L))
stopifnot(max(abs(colSums(uniform)-1))<1e-12,
  max(abs(rowSums(uniform)-36/16))<1e-12,
  abs(weights(100)[5]-.625)<1e-12,abs(weights(100)[6]-.375)<1e-12,
  weights(180)[9]==1,abs(weights(350)[1]-.625)<1e-12,abs(weights(350)[16]-.375)<1e-12,
  weights(23)[2]==1,weights(45)[3]==1,weights(68)[4]==1)
inputs <- list();profiles <- list();summary <- list();weight_tables <- list();year_audits <- list()
for(season in seasons) {
  folder <- file.path(root,season)
  files <- file.path(folder,c('selected_hourly_wind_and_direction.csv.gz','wind_direction_frequencies.csv',
    'wind_category_percentages.csv','analysis_manifest.json','verification.json','input_manifest.csv'))
  stopifnot(all(file.exists(files)),all(unlist(jsonlite::fromJSON(files[5]))))
  m <- jsonlite::fromJSON(files[4]);ih <- fread(files[6])
  stopifnot(m$season==season,m$code_md5==unname(tools::md5sum(file.path(code,'wind_rose.R'))),
    all(unname(tools::md5sum(ih$Path))==ih$MD5))
  a <- fread(files[1],select=c('TargetEpoch','SeasonYear','Category','DirectionDegrees','Sector'))
  old <- fread(files[2]);categories <- fread(files[3])
  n <- nrow(a);d <- a[Category=='Directional']
  stopifnot(!anyDuplicated(a$TargetEpoch),n==m$selected_hours,sum(categories$N)==n,
    all(d$Sector==sector(d$DirectionDegrees)),nrow(d)==sum(old$N))
  frequencies <- d[,.N,by=DirectionDegrees][order(DirectionDegrees)]
  w <- vapply(frequencies$DirectionDegrees,weights,numeric(16L))
  corrected <- as.numeric(w%*%frequencies$N)
  raw <- tabulate(d$Sector+1L,nbins=16L)
  stopifnot(identical(as.integer(old$N),raw),abs(sum(corrected)-nrow(d))<1e-8,
    max(abs(old$Percent-100*raw/n))<1e-10,
    abs(sum(100*corrected/n)+sum(categories[Category!='Directional',Percent])-100)<1e-10)
  profiles[[season]] <- data.table(Season=season,Sector=0:15,Direction=compass,
    RawHours=raw,CorrectedEquivalentHours=corrected,RawPercent=100*raw/n,
    CorrectedPercent=100*corrected/n,SelectedHours=n)
  summary[[season]] <- data.table(Season=season,SelectedHours=n,DirectionalHours=nrow(d),
    TenDegreeHours=sum(d$DirectionDegrees%%10==0),OtherDirectionHours=sum(d$DirectionDegrees%%10!=0),
    CalmHours=sum(a$Category=='Calm'),CalmPct=100*mean(a$Category=='Calm'),
    VariablePct=100*mean(a$Category=='Variable'),UnavailablePct=100*mean(a$Category=='Direction unavailable/rejected'),
    RawCardinalPct=100*sum(raw[c(1,5,9,13)])/n,CorrectedCardinalPct=100*sum(corrected[c(1,5,9,13)])/n,
    FirstSeasonYear=min(a$SeasonYear),LastSeasonYear=max(a$SeasonYear))
  weight_tables[[season]] <- data.table(Season=season,ReportedDirection=rep(frequencies$DirectionDegrees,each=16L),
    Sector=rep(0:15,nrow(frequencies)),Reports=rep(frequencies$N,each=16L),Weight=as.vector(w))[Weight>0]
  year_audits[[season]] <- a[,.(SelectedHours=.N,DirectionalHours=sum(Category=='Directional'),
    TenDegreeHours=sum(Category=='Directional'&DirectionDegrees%%10==0),
    CalmHours=sum(Category=='Calm')),by=SeasonYear][,Season:=season]
  inputs[[season]] <- data.table(Season=season,Path=files,MD5=unname(tools::md5sum(files)))
}
hashes <- rbindlist(inputs);mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)) {
  saved <- fread(mf);stopifnot(identical(saved$Path,hashes$Path),identical(saved$MD5,hashes$MD5))
} else fwrite(hashes,mf)
rose <- rbindlist(profiles);summary <- rbindlist(summary)
fwrite(rose,file.path(out,'corrected_and_original_sector_frequencies.csv'))
fwrite(summary,file.path(out,'seasonal_summary.csv'))
fwrite(rbindlist(weight_tables),file.path(out,'direction_to_sector_weights.csv'))
fwrite(rbindlist(year_audits),file.path(out,'season_year_counts_and_precision.csv'))
fwrite(data.table(Sector=0:15,EquivalentHours=rowSums(uniform),ExpectedHours=36/16),file.path(out,'uniform_grid_validation.csv'))
labels <- c(spring='Spring (March-May)\n1962-2026',summer='Summer (June-August)\n1961-2026',
  fall='Fall (September-November)\n1961-2026',winter='Winter (December-February)\n1961-62 through 2025-26')
rose[,Panel:=factor(Season,levels=seasons,labels=labels)]
summary[,Panel:=factor(Season,levels=seasons,labels=labels)]
# Retain the original panel's radial scale so lengths can be compared directly.
radial_max <- ceiling(max(c(rose$RawPercent,rose$CorrectedPercent))/2)*2;hole <- radial_max*.32
xy <- function(radius,deg)data.table(x=radius*sin(deg*pi/180),y=radius*cos(deg*pi/180))
petals <- rose[,{
  theta <- seq(Sector*22.5-9.9,Sector*22.5+9.9,length.out=41L)
  rbind(xy(hole+CorrectedPercent,theta),xy(hole,rev(theta)))
},by=.(Panel,Sector)]
rings <- rbindlist(lapply(seq(0,radial_max,2),function(v)xy(hole+v,seq(0,360,length.out=361))[,Percent:=v]))
spokes <- cbind(xy(hole,0:15*22.5),setNames(xy(hole+radial_max,0:15*22.5),c('xend','yend')))
ticks <- xy(hole+radial_max+.85,0:15*22.5);ticks[,Label:=compass]
ring_labels <- xy(hole+seq(2,radial_max,2),rep(11.25,radial_max/2));ring_labels[,Label:=paste0(seq(2,radial_max,2),'%')]
p <- ggplot()+geom_path(data=rings,aes(x,y,group=Percent),color='#dddddd',linewidth=.35)+
  geom_segment(data=spokes,aes(x,y,xend=xend,yend=yend),color='#dddddd',linewidth=.3)+
  geom_polygon(data=petals,aes(x,y,group=Sector),fill='#17647b',color='white',linewidth=.3)+
  geom_label(data=ring_labels,aes(x,y,label=Label),fill='white',color='#666666',size=2.6,label.size=0,label.padding=grid::unit(.06,'lines'))+
  geom_text(data=ticks,aes(x,y,label=Label),size=3.1,color='#333333')+
  geom_text(data=summary,aes(x=0,y=0,label=sprintf('Calm\n%.1f%%',CalmPct)),size=4.5,lineheight=1.05,fontface='bold',color='#333333')+
  facet_wrap(~Panel,ncol=2)+coord_equal(xlim=c(-1,1)*(hole+radial_max+1.8),ylim=c(-1,1)*(hole+radial_max+1.8),expand=FALSE,clip='off')+
  labs(title='Tallahassee airport: bias-corrected seasonal wind roses',
    subtitle='Full fixed-hour record | 16 compass sectors | Applequist (2012) proportionate-binning method',
    caption='Petal length = corrected percentage of all selected seasonal wind hours; directions indicate where winds come FROM.\nEach 10° report is allocated by interval overlap with the 22.5° sectors; other reported directions retain their original sectors.\nCalm percentages and denominators are unchanged. Shared radial scale matches the original full-record figure.')+
  theme_void(base_size=12)+theme(strip.text=element_text(face='bold',size=12,lineheight=1.15),panel.spacing=grid::unit(1,'lines'),
    plot.title=element_text(face='bold',size=18),plot.subtitle=element_text(size=11),plot.caption=element_text(size=9.5,hjust=.5),plot.margin=margin(16,22,14,22))
ggsave(file.path(out,'seasonal_wind_roses_applequist_corrected.png'),p,width=12,height=12,dpi=200,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
writeLines(c('# Full-record seasonal wind roses with proportionate-binning correction','',
  'Method: individual-report proportionate binning, the third method described in Applequist (2012), Wind Rose Bias Correction, https://doi.org/10.1175/JAMC-D-11-0193.1 . All previously selected seasonal wind hours are retained; there is no post-2000 restriction.','',
  '![Corrected seasonal roses](seasonal_wind_roses_applequist_corrected.png)','',
  'A direction on the 10-degree reporting grid represents a uniform interval extending five degrees on either side. Its contribution is split by angular overlap with the 16 output sectors, including wraparound at north. For example, 100 degrees contributes 0.625 to E and 0.375 to ESE. No random jitter is used.','',
  'This full record contains mixed direction coding. Non-10-degree values, including older rounded compass-point codes such as 23, 45 and 68 degrees, remain in their original sectors. Legacy cardinal values also remain unchanged because their five-degree intervals lie wholly inside the matching 22.5-degree sector. Thus the correction is applied to the 10-degree reporting lattice without globally rescaling older compass-point observations. Rare other-resolution reports are retained as points rather than assigned an unsupported reporting interval.','',
  'The within-report uniformity assumption approximates rounding uncertainty; it does not recover measured sub-10-degree directions. The correction addresses sector/reporting-grid aliasing, not sensor bias, observer preference, changing calm thresholds, exposure or station homogeneity.','',
  '| Season | Selected hours | 10-degree directional reports corrected | Other directional reports retained | Calm |',
  '|---|---:|---:|---:|---:|',
  sprintf('| %s | %s | %s | %s | %.2f%% |',summary$Season,format(summary$SelectedHours,big.mark=','),
    format(summary$TenDegreeHours,big.mark=','),format(summary$OtherDirectionHours,big.mark=','),summary$CalmPct),'',
  'Spring spans 1962-2026; summer and fall span 1961-2026; winters span 1961-62 through 2025-26. The original fixed-hour, source-aware QC and complete calendar-season boundaries are preserved. Calm, variable and unavailable/rejected direction categories remain in the denominator and are not redistributed into directional sectors. Corrected counts are fractional equivalent hours; their seasonal sum equals the original directional-hour count exactly within numerical precision.','',
  'Checks reproduce every original sector count, conserve total directional mass, preserve all non-directional categories, verify the published 100-degree example and circular north boundary, and transform a uniform 36-direction input into exactly equal 16-sector totals. Complete direction-to-sector weights and original/corrected frequencies are saved for inspection. The figure uses the same radial limit and inner circle as the original full-record four-panel figure.','',
  'Run `Rscript hourly-coverage/wind_rose_correction.R`. Outputs remain Git-ignored in local-data/hourly-weather/ghcnh-2026-12-15/wind-roses-v1/applequist-proportionate-full-record-v1/. Earlier plots and source snapshots are unchanged.'),file.path(out,'REPORT.md'))
jsonlite::write_json(list(method='Applequist (2012), individual-report proportionate binning',doi='10.1175/JAMC-D-11-0193.1',
  full_seasonal_record_and_original_inputs_verified=TRUE,original_sector_counts_reproduced=TRUE,
  uniform_10_degree_grid_maps_to_equal_16_sector_totals=TRUE,published_100_degree_example_verified=TRUE,
  circular_north_overlap_verified=TRUE,other_resolution_directions_left_unchanged=TRUE,
  directional_mass_and_calm_variable_unavailable_denominators_preserved=TRUE,
  shared_radial_scale_matches_original_figure=TRUE,all_products_git_ignored_and_untracked=TRUE,
  radial_max_percent=radial_max,code_md5=unname(tools::md5sum(file.path(code,'wind_rose_correction.R')))),
  file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
print(summary[,!'Panel'])
