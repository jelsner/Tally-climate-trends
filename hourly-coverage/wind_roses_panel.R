#!/usr/bin/env Rscript
# Assemble the seasonal frequency tables on one common 2 x 2 radial scale.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15/wind-roses-v1')
out <- file.path(root,'four-season-panel-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
seasons <- c('spring','summer','fall','winter')
files <- c('wind_direction_frequencies.csv','wind_category_percentages.csv',
  'hourly_coverage_by_season_year.csv','analysis_manifest.json','verification.json','input_manifest.csv')
roses <- list();summaries <- list();inputs <- list()
for(season in seasons) {
  folder <- file.path(root,season)
  if(!all(file.exists(file.path(folder,files)))) {
    result <- system2('Rscript',c(shQuote(file.path(code,'wind_rose.R')),paste0('--season=',season)),stdout=TRUE,stderr=TRUE)
    if(!is.null(attr(result,'status')))stop(paste(result,collapse='\n'))
  }
  stopifnot(all(file.exists(file.path(folder,files))),
    all(unlist(jsonlite::fromJSON(file.path(folder,'verification.json')))))
  m <- jsonlite::fromJSON(file.path(folder,'analysis_manifest.json'))
  ih <- fread(file.path(folder,'input_manifest.csv'))
  stopifnot(m$season==season,m$code_md5==unname(tools::md5sum(file.path(code,'wind_rose.R'))),
    all(unname(tools::md5sum(ih$Path))==ih$MD5))
  r <- fread(file.path(folder,'wind_direction_frequencies.csv'))
  c <- fread(file.path(folder,'wind_category_percentages.csv'))
  coverage <- fread(file.path(folder,'hourly_coverage_by_season_year.csv'))
  stopifnot(nrow(r)==16L,identical(r$Sector,0:15),sum(c$N)==m$selected_hours,
    sum(coverage$SelectedHours)==m$selected_hours,sum(coverage$ExpectedHours)==m$expected_hours,
    abs(sum(c$Percent)-100)<1e-10,
    max(abs(r$Percent-100*r$N/m$selected_hours))<1e-10,
    sum(r$N)==sum(c[Category=='Directional',N]))
  roses[[season]] <- r[,Season:=season]
  summaries[[season]] <- data.table(Season=season,SelectedHours=m$selected_hours,ExpectedHours=m$expected_hours,
    CoveragePct=100*m$selected_hours/m$expected_hours,CalmPct=m$calm_percent,
    VariablePct=m$variable_percent,UnavailableDirectionPct=m$unavailable_direction_percent,
    FirstSeasonYear=m$first_season_year,LastSeasonYear=m$last_season_year)
  inputs[[season]] <- data.table(Season=season,File=files,Path=file.path(folder,files),
    MD5=unname(tools::md5sum(file.path(folder,files))))
}
rose <- rbindlist(roses);summary <- rbindlist(summaries);hashes <- rbindlist(inputs)
mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)) {
  saved <- fread(mf);stopifnot(identical(saved$Path,hashes$Path),identical(saved$MD5,hashes$MD5))
} else fwrite(hashes,mf)
panel_labels <- c(spring='Spring (March-May)\n1962-2026',summer='Summer (June-August)\n1961-2026',
  fall='Fall (September-November)\n1961-2026',winter='Winter (December-February)\n1961-62 through 2025-26')
rose[,Panel:=factor(Season,levels=seasons,labels=panel_labels)]
summary[,Panel:=factor(Season,levels=seasons,labels=panel_labels)]
radial_max <- ceiling(max(rose$Percent)/2)*2
hole <- radial_max*.32
polar_xy <- function(radius,degrees)data.table(x=radius*sin(degrees*pi/180),y=radius*cos(degrees*pi/180))
petals <- rose[,{
  angle <- seq(Sector*22.5-9.9,Sector*22.5+9.9,length.out=41L)
  rbind(polar_xy(hole+Percent,angle),polar_xy(hole,rev(angle)))
},by=.(Panel,Sector)]
rings <- rbindlist(lapply(seq(0,radial_max,2),function(v)polar_xy(hole+v,seq(0,360,length.out=361L))[,Percent:=v]))
spokes <- cbind(polar_xy(hole,0:15*22.5),setNames(polar_xy(hole+radial_max,0:15*22.5),c('xend','yend')))
labels <- polar_xy(hole+radial_max+.85,0:15*22.5)
labels[,Direction:=c('N','NNE','NE','ENE','E','ESE','SE','SSE','S','SSW','SW','WSW','W','WNW','NW','NNW')]
ring_labels <- polar_xy(hole+seq(2,radial_max,2),rep(11.25,radial_max/2))
ring_labels[,Label:=paste0(seq(2,radial_max,2),'%')]
p <- ggplot()+
  geom_path(data=rings,aes(x,y,group=Percent),color='#dddddd',linewidth=.35)+
  geom_segment(data=spokes,aes(x,y,xend=xend,yend=yend),color='#dddddd',linewidth=.3)+
  geom_polygon(data=petals,aes(x,y,group=Sector),fill='#17647b',color='white',linewidth=.3)+
  geom_label(data=ring_labels,aes(x,y,label=Label),fill='white',color='#666666',size=2.6,
    label.size=0,label.padding=grid::unit(.06,'lines'))+
  geom_text(data=labels,aes(x,y,label=Direction),size=3.1,color='#333333')+
  geom_text(data=summary,aes(x=0,y=0,label=sprintf('Calm\n%.1f%%',CalmPct)),
    size=4.5,lineheight=1.05,fontface='bold',color='#333333')+
  facet_wrap(~Panel,ncol=2,drop=FALSE)+
  coord_equal(xlim=c(-1,1)*(hole+radial_max+1.8),ylim=c(-1,1)*(hole+radial_max+1.8),expand=FALSE,clip='off')+
  labs(title='Tallahassee airport: seasonal wind direction',
    subtitle='One observation per fixed hour | Shared percentage scale | Winds come FROM the labelled direction',
    caption='Petal length gives the percentage of all selected seasonal wind hours; zero is at the inner circle.\nCalm = reported zero speed. Variable and unavailable directions remain in the denominator but are not assigned to petals.\nAll available hours within completed seasons are pooled. Explicit specials are excluded; missing hours are not filled.')+
  theme_void(base_size=12)+theme(strip.text=element_text(face='bold',size=12,lineheight=1.15),
    panel.spacing=grid::unit(1.0,'lines'),plot.title=element_text(face='bold',size=19),
    plot.subtitle=element_text(size=11),plot.caption=element_text(size=9.5,hjust=.5),
    plot.margin=margin(16,22,14,22))
ggsave(file.path(out,'seasonal_wind_roses.png'),p,width=12,height=12,dpi=200,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
fwrite(rose,file.path(out,'seasonal_wind_direction_frequencies.csv'))
fwrite(summary[,!'Panel'],file.path(out,'seasonal_wind_summary.csv'))
jsonlite::write_json(list(layout='2 x 2: spring, summer, fall, winter',radial_max_percent=radial_max,
  radial_inner_circle_offset=hole,seasonal_input_counts_and_denominators_verified=TRUE,
  same_sector_definitions_and_direction_orientation=TRUE,shared_radial_scale_for_all_panels=TRUE,
  calm_percentages_reproduce_individual_season_outputs=TRUE,no_missing_hours_or_directions_filled=TRUE,
  output_git_ignored_and_untracked=TRUE,code_md5=unname(tools::md5sum(file.path(code,'wind_roses_panel.R')))),
  file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(c('# Four-season wind roses','',
  'The 2 x 2 figure shows spring, summer, fall and winter in reading order, using the same 16 sectors, shared radial percentage scale and the calm fraction in each center. All counts and classifications reproduce the separately audited seasonal outputs.','',
  '![Four-season wind roses](seasonal_wind_roses.png)','',
  '| Season | Selected hours | Coverage | Calm | Variable | Direction unavailable/rejected |',
  '|---|---:|---:|---:|---:|---:|',
  sprintf('| %s | %s | %.2f%% | %.2f%% | %.2f%% | %.2f%% |',summary$Season,
    format(summary$SelectedHours,big.mark=','),summary$CoveragePct,summary$CalmPct,
    summary$VariablePct,summary$UnavailableDirectionPct),'',
  'Directions indicate where the wind comes from, relative to true north. Petal length encodes percentage of all selected wind hours in that season, starting at the inner circle. Calm means reported sustained speed equals zero. Variable and unavailable/rejected directions are retained in the denominator, with no assignment to a compass sector. Directional percentages plus calm/variable/unavailable percentages sum to 100%.','',
  'Spring uses completed March-May seasons in 1962-2026; summer and fall use 1961-2026. Winter combines December with the following January-February and covers 1961-62 through 2025-26. The partial initial spring/winter and unfinished winter 2026-27 are outside the denominator. All available selected hours within those calendar seasons are included, without daily or whole-season completeness exclusions.','',
  'Hourly selection, source-aware speed/direction quality screening, provenance, 10-degree reporting precision/heaping and observing-history limitations remain those documented in the individual seasonal reports. Pooling these airport observations does not homogenize instrument, calm-threshold, source or exposure changes.','',
  'Run `Rscript hourly-coverage/wind_roses_panel.R`. It generates missing seasonal inputs using wind_rose.R, verifies existing inputs and assembles the shared-scale figure. All products remain Git-ignored in local-data/hourly-weather/ghcnh-2026-12-15/wind-roses-v1/four-season-panel-v1/. The earlier summer prototype remains unchanged.'),
  file.path(out,'REPORT.md'))
print(summary[,!'Panel']);cat('Shared radial maximum:',radial_max,'%\n')
