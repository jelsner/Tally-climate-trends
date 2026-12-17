#!/usr/bin/env Rscript
# Audit source rounding and compare modern 16-sector and aligned 30-degree roses.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15/wind-roses-v1')
out <- file.path(root,'direction-resolution-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
seasons <- c('spring','summer','fall','winter')
observations <- list();inputs <- list()
for(season in seasons) {
  folder <- file.path(root,season)
  files <- file.path(folder,c('selected_hourly_wind_and_direction.csv.gz','analysis_manifest.json','verification.json','input_manifest.csv'))
  stopifnot(all(file.exists(files)),all(unlist(jsonlite::fromJSON(files[3]))))
  m <- jsonlite::fromJSON(files[2]);ih <- fread(files[4])
  stopifnot(m$code_md5==unname(tools::md5sum(file.path(code,'wind_rose.R'))),
    all(unname(tools::md5sum(ih$Path))==ih$MD5))
  a <- fread(files[1],select=c('TargetEpoch','ActualUTC','NominalDate','Year','SeasonYear','Category',
    'DirectionDegrees','Sector','wind_direction_Source_Code','wind_direction_Report_Type'),
    colClasses=list(character=c('NominalDate','ActualUTC')))
  a[,Season:=season];observations[[season]] <- a
  inputs[[season]] <- data.table(Season=season,Path=files,MD5=unname(tools::md5sum(files)))
}
hashes <- rbindlist(inputs);mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)) {
  old <- fread(mf);stopifnot(identical(old$Path,hashes$Path),identical(old$MD5,hashes$MD5))
} else fwrite(hashes,mf)
a <- rbindlist(observations)
stopifnot(!anyDuplicated(a$TargetEpoch))
d <- a[Category=='Directional'];d[,Era:=fifelse(Year>=2000L,'2000 onward','Before 2000')]
audit <- d[,.(DirectionalHours=.N,TenDegreeHours=sum(DirectionDegrees%%10==0),
  TenDegreePct=100*mean(DirectionDegrees%%10==0),
  ExactCardinalPct=100*mean(DirectionDegrees%%90==0)),by=.(Era,Season)]
fwrite(audit,file.path(out,'direction_resolution_by_era_and_season.csv'))
fwrite(d[,.(Hours=.N,TenDegreePct=100*mean(DirectionDegrees%%10==0),
  ExactCardinalPct=100*mean(DirectionDegrees%%90==0)),by=.(Year,Season)],file.path(out,'direction_resolution_by_year.csv'))
fwrite(d[DirectionDegrees%%10!=0],file.path(out,'non_ten_degree_reports.csv'))
# A uniform lattice isolates the geometric artifact without assuming real winds are uniform.
mapping <- data.table(Direction=seq(10,360,by=10))
for(nsector in c(16L,12L)) {
  width <- 360/nsector
  test <- mapping[,.(Codes=.N),by=.(Sector=as.integer(floor(((Direction+width/2)%%360)/width)))]
  setorder(test,Sector)
  test[,`:=`(Sectors=nsector,WidthDegrees=width,UniformReportedPct=100*Codes/36,
    IdealUniformPct=100/nsector,BiasPercent=100*((Codes/36)/(1/nsector)-1))]
  if(nsector==16L)stopifnot(all(test[Sector %in% c(0L,4L,8L,12L),Codes]==3L),all(test[!Sector %in% c(0L,4L,8L,12L),Codes]==2L))
  if(nsector==12L)stopifnot(all(test$Codes==3L),max(abs(test$BiasPercent))<1e-10)
  fwrite(test,file.path(out,paste0('uniform_direction_mapping_',nsector,'_sectors.csv')))
}
# Complete modern seasons: all MAM/JJA/SON 2000-2026; DJF 2000-01 through 2025-26.
modern <- a[(Season!='winter'&SeasonYear>=2000L)|(Season=='winter'&SeasonYear>=2001L)]
stopifnot(all(modern$Year>=2000L))
categories <- modern[,.N,by=.(Season,Category)]
categories[,Percent:=100*N/sum(N),by=Season]
summary <- modern[,.(SelectedHours=.N,DirectionalHours=sum(Category=='Directional'),
  TenDegreePct=100*mean(DirectionDegrees[Category=='Directional']%%10==0),
  CalmPct=100*mean(Category=='Calm'),VariablePct=100*mean(Category=='Variable'),
  UnavailablePct=100*mean(Category=='Direction unavailable/rejected')),
  by=Season]
fwrite(summary,file.path(out,'since_2000_summary.csv'))
fwrite(categories,file.path(out,'since_2000_category_frequencies.csv'))
profiles <- list()
for(nsector in c(16L,12L))for(season in seasons) {
  width <- 360/nsector
  z <- modern[Season==season&Category=='Directional']
  counts <- z[,.(Hours=.N),by=.(Sector=as.integer(floor(((DirectionDegrees+width/2)%%360)/width)))]
  r <- merge(data.table(Sector=0:(nsector-1L)),counts,by='Sector',all.x=TRUE,sort=TRUE)
  r[is.na(Hours),Hours:=0L]
  n <- summary[Season==season,SelectedHours]
  r[,`:=`(Percent=100*Hours/n,Sectors=nsector,WidthDegrees=width,Season=season)]
  stopifnot(sum(r$Hours)==nrow(z),abs(sum(r$Percent)+sum(categories[Season==season&Category!='Directional',Percent])-100)<1e-10)
  profiles[[length(profiles)+1L]] <- r
}
profiles <- rbindlist(profiles);fwrite(profiles,file.path(out,'since_2000_rose_frequencies.csv'))
labels <- c(spring='Spring (March-May)\n2000-2026',summer='Summer (June-August)\n2000-2026',
  fall='Fall (September-November)\n2000-2026',winter='Winter (December-February)\n2000-01 through 2025-26')
profiles[,Panel:=factor(Season,levels=seasons,labels=labels)]
summary[,Panel:=factor(Season,levels=seasons,labels=labels)]
radial_max <- ceiling(max(profiles$Percent)/2)*2;hole <- radial_max*.32
xy <- function(radius,deg)data.table(x=radius*sin(deg*pi/180),y=radius*cos(deg*pi/180))
rings <- rbindlist(lapply(seq(0,radial_max,2),function(v)xy(hole+v,seq(0,360,length.out=361))[,Percent:=v]))
ring_labels <- xy(hole+seq(2,radial_max,2),rep(11.25,radial_max/2));ring_labels[,Label:=paste0(seq(2,radial_max,2),'%')]
for(nsector in c(16L,12L)) {
  width <- 360/nsector;r <- profiles[Sectors==nsector]
  petals <- r[,{
    angle <- seq(Sector*width-width*.44,Sector*width+width*.44,length.out=41L)
    rbind(xy(hole+Percent,angle),xy(hole,rev(angle)))
  },by=.(Panel,Sector)]
  centers <- 0:(nsector-1L)*width
  spokes <- cbind(xy(hole,centers),setNames(xy(hole+radial_max,centers),c('xend','yend')))
  compass <- xy(hole+radial_max+.85,centers)
  compass[,Label:=if(nsector==16L)c('N','NNE','NE','ENE','E','ESE','SE','SSE','S','SSW','SW','WSW','W','WNW','NW','NNW') else
    c('N','030°','060°','E','120°','150°','S','210°','240°','W','300°','330°')]
  p <- ggplot()+geom_path(data=rings,aes(x,y,group=Percent),color='#dddddd',linewidth=.35)+
    geom_segment(data=spokes,aes(x,y,xend=xend,yend=yend),color='#dddddd',linewidth=.3)+
    geom_polygon(data=petals,aes(x,y,group=Sector),fill='#17647b',color='white',linewidth=.3)+
    geom_label(data=ring_labels,aes(x,y,label=Label),fill='white',color='#666666',size=2.6,label.size=0,label.padding=grid::unit(.06,'lines'))+
    geom_text(data=compass,aes(x,y,label=Label),size=3.1,color='#333333')+
    geom_text(data=summary,aes(x=0,y=0,label=sprintf('Calm\n%.1f%%',CalmPct)),size=4.5,lineheight=1.05,fontface='bold',color='#333333')+
    facet_wrap(~Panel,ncol=2)+coord_equal(xlim=c(-1,1)*(hole+radial_max+1.8),ylim=c(-1,1)*(hole+radial_max+1.8),expand=FALSE,clip='off')+
    labs(title=if(nsector==12L)'Tallahassee wind direction since 2000: aligned 30° sectors' else 'Tallahassee wind direction since 2000: original 22.5° sectors',
      subtitle=if(nsector==12L)'Three 10° reporting values per sector | One observation per fixed hour | Shared radial scale' else
        'Unequal allocation of 10° reporting values remains visible after 2000 | Shared radial scale',
      caption=paste0('Petal length = percentage of all selected seasonal wind hours; zero is at the inner circle. Winds come FROM the labelled direction.\n',
        'Calm = reported zero speed. Variable/unavailable directions remain in the denominator but are not plotted.\n',
        if(nsector==12L)'Coarser bins align with the reporting grid; no angular jitter, fractional redistribution or direction correction is applied.' else
          'Diagnostic: cardinal sectors capture three 10° reporting values; other sectors capture two. Compare with the aligned 30° figure.'))+
    theme_void(base_size=12)+theme(strip.text=element_text(face='bold',size=12,lineheight=1.15),panel.spacing=grid::unit(1,'lines'),
      plot.title=element_text(face='bold',size=18),plot.subtitle=element_text(size=10.5),plot.caption=element_text(size=9,hjust=.5),plot.margin=margin(16,22,14,22))
  ggsave(file.path(out,paste0('seasonal_wind_roses_since_2000_',if(nsector==12L)'30deg' else '16sector','.png')),
    p,width=12,height=12,dpi=200,bg='white',device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
}
all_summary <- d[,.(Hours=.N,TenDegreePct=100*mean(DirectionDegrees%%10==0)),by=Era]
fwrite(all_summary,file.path(out,'overall_direction_resolution.csv'))
writeLines(c('# Wind direction reporting resolution and cardinal-sector aliasing','',
  'The original 16-sector roses assign 10-degree reported directions to 22.5-degree bins. Cardinal bins capture three reported values, while other bins capture two. A uniform 36-value direction lattice yields a +33.33% cardinal-bin bias and -11.11% other-bin bias relative to equal continuous 22.5-degree sectors. This is a binning artifact, distinct from a preferentially oriented sensor or observer.','',
  sprintf('%s: %.5f%% of %s accepted directional hours are exact multiples of 10 degrees.',all_summary$Era,all_summary$TenDegreePct,
    format(all_summary$Hours,big.mark=',')),'',
  'Both figures use the modern fixed-hour sample: completed spring, summer and fall seasons in 2000-2026 and winters 2000-01 through 2025-26. Earlier plots are preserved unchanged. The 16-sector figure demonstrates that the cardinal-sector enhancement persists in the modern sample. The 12-sector, 30-degree figure gives every sector three 10-degree reporting values, avoiding this particular mismatch. Rare finer-resolution directions are binned at their reported values and are not removed or jittered.','',
  '![Modern original bins](seasonal_wind_roses_since_2000_16sector.png)','',
  '![Modern aligned bins](seasonal_wind_roses_since_2000_30deg.png)','',
  'The bin widths differ (22.5 versus 30 degrees), so percentages per petal have different angular support; these are not identical estimands. The common radial scale, identical hourly samples, unchanged calm fractions and retained denominators make the binning effect inspectable without inventing finer wind directions. Real seasonal directional preferences can remain after the binning artifact is removed.','',
  'Older observations include directions such as 23, 45 and 68 degrees, consistent with legacy compass-point coding. Changing resolution and real wind-climate differences prevent attributing old-versus-modern exact-cardinal counts solely to observer preference. These diagnostics do not establish or rule out sensor/exposure effects.','',
  'Primary sources: NOAA ASOS Wind Sensor documentation, https://www.weather.gov/asos/WindSensor.html ; Droppo and Napier (2008), https://www.pnnl.gov/publications/wind-direction-bias-generating-wind-roses-and-conducting-sector-based-air-dispersion ; Applequist (2012), Wind Rose Bias Correction, https://doi.org/10.1175/JAMC-D-11-0193.1 .','',
  'Reproduce with `Rscript hourly-coverage/wind_direction_resolution.R`. Counts, annual/source-resolution audits, rare non-10-degree records, uniform-lattice diagnostics, figures and provenance remain Git-ignored in local-data/hourly-weather/ghcnh-2026-12-15/wind-roses-v1/direction-resolution-v1/.'),file.path(out,'REPORT.md'))
jsonlite::write_json(list(verified_seasonal_sources_and_counts=TRUE,modern_sample_uses_only_calendar_years_2000_forward=TRUE,
  original_calm_and_directional_denominators_preserved=TRUE,uniform_lattice_cardinal_bias_demonstrated=TRUE,
  aligned_30_degree_lattice_equal_support_verified=TRUE,no_direction_jitter_or_imputation=TRUE,
  previous_figures_preserved=TRUE,all_outputs_git_ignored=TRUE,
  code_md5=unname(tools::md5sum(file.path(code,'wind_direction_resolution.R')))),file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
print(all_summary);print(summary[,!'Panel'])
