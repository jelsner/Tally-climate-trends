# Render saved winter clock-hour trends and a descriptive report.
library(ggplot2)
clock_label <- function(h)sprintf('%d %s',ifelse(h%%12==0,12,h%%12),ifelse(h<12,'a.m.','p.m.'))
p <- ggplot(main,aes(Hour,Estimate))+
  geom_hline(yintercept=0,color='#aaaaaa')+
  geom_ribbon(aes(ymin=Lower,ymax=Upper),fill='#b9d7e4',alpha=.55)+
  geom_line(color='#135c78',linewidth=.8)+geom_point(color='#135c78',size=2)+
  scale_x_continuous(breaks=seq(0,23,3),labels=clock_label(seq(0,23,3)),limits=c(0,23))+
  labs(title='Which winter clock hours are warming fastest?',
    subtitle=sprintf('Tallahassee airport | December-February | same %d eligible winters, ending %d-%d',
      unique(main$N),unique(main$FirstYear),unique(main$LastYear)),
    x='Nominal hour, fixed EST (UTC-5)',y='Temperature trend (°F per decade)',
    caption='Shading: pointwise 95% confidence intervals (actual-year HAC, lag 4).\nHour rankings are descriptive; paired differences account for correlation and multiple comparisons.')+
  theme_minimal(base_size=12)+theme(panel.grid.minor=element_blank())
ggsave(file.path(out,'winter_warming_by_hour.png'),p,width=10,height=5.6,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

fast <- ranked$Hour[1];slow <- tail(ranked$Hour,1);runner <- ranked$Hour[2]
contrast_for <- function(h1,h2) {
  if(h1<h2)return(copy(contrasts[Hour1==h1&Hour2==h2]))
  r <- copy(contrasts[Hour1==h2&Hour2==h1])
  r[,`:=`(Estimate=-Estimate,Lower=-Upper,Upper=-Lower,
    BonferroniLower=-BonferroniUpper,BonferroniUpper=-BonferroniLower,
    ModelLower=-ModelUpper,ModelUpper=-ModelLower,FittedFirst=-FittedFirst,
    FittedLast=-FittedLast,Hour1=h1,Hour2=h2)]
  r
}
extremes <- contrast_for(fast,slow);adjacent_rank <- contrast_for(fast,runner)
form_interval <- function(r)sprintf('%+.3f [%+.3f, %+.3f]',r$Estimate,r$Lower,r$Upper)
primary_comparisons <- rbindlist(lapply(setdiff(0:23,fast),function(h) {
  r <- contrast_for(fast,h);r[,`:=`(FasterHour=fast,ComparedHour=h)];r
}))
fwrite(primary_comparisons,file.path(out,'fastest_hour_comparisons.csv'))
report <- c('# Winter warming by clock hour','',
  sprintf('The largest estimated warming is at **%s fixed EST**, **%+.3f°F per decade** (pointwise 95%% interval %+.3f to %+.3f). The smallest is at **%s**, **%+.3f°F per decade**. This answers the winter follow-up, not an all-season question.',
    clock_label(fast),ranked$Estimate[1],ranked$Lower[1],ranked$Upper[1],clock_label(slow),tail(ranked$Estimate,1)),'',
  sprintf('All 24 hours use the same %d winters ending %d-%d. Candidates are winters 1961-62 through 2025-26. The latest winter fails the inherited primary month-hour coverage safeguard; the unfinished winter 2026-27 is outside the candidate set.',
    unique(main$N),unique(main$FirstYear),unique(main$LastYear)),'',
  '![Winter warming by clock hour](winter_warming_by_hour.png)','',
  '## Ranked estimates','',
  'These are rankings of fitted slopes. Nearby ranks need not be distinguishable. Intervals below are pointwise, not simultaneous.','',
  '| Rank | Hour (fixed EST) | °F per decade [95% CI] |','|---:|---|---:|',
  vapply(seq_len(nrow(ranked)),function(i)sprintf('| %d | %s | %s |',ranked$Rank[i],clock_label(ranked$Hour[i]),form_interval(ranked[i])),character(1)),'',
  '## Are differences between hours resolved?','',
  'For each of all 276 hour pairs, regress the within-winter temperature difference on winter year, preserving covariance between the hours. Apply a two-sided Holm correction across the entire pair family, including the comparisons selected after ranking. Bonferroni simultaneous intervals for the same 276 contrasts are also saved. These adjustments are conditional on the inherited HAC inference approximation.','',
  sprintf('The estimated fastest-minus-slowest contrast is %s°F per decade, with Holm-adjusted p = %.4f. Its simultaneous Bonferroni interval is [%+.3f, %+.3f].',
    form_interval(extremes),extremes$HolmP,extremes$BonferroniLower,extremes$BonferroniUpper),'',
  sprintf('The fastest-minus-second-ranked contrast (%s minus %s) is %s°F per decade, Holm-adjusted p = %.4f. A rank-one estimate alone is not evidence of a uniquely fastest hour.',
    clock_label(fast),clock_label(runner),form_interval(adjacent_rank),adjacent_rank$HolmP),'',
  sprintf('%d of 276 pairwise comparisons have Holm-adjusted p < 0.05. Of the 23 comparisons involving the estimated fastest hour, %d pass that threshold.',
    sum(contrasts$HolmP<.05),sum(primary_comparisons$HolmP<.05)),'',
  '## Sensitivity','',
  '| Selection | Completeness | Season | Winters | Largest estimated slope | Smallest estimated slope |',
  '|---|---|---|---:|---|---|',
  sprintf('| %s | %s | %s | %d | %s: %+.3f | %s: %+.3f |',leaders$Variant,leaders$Rule,leaders$Season,
    leaders$Winters,clock_label(leaders$FastestHour),leaders$FastestSlope,clock_label(leaders$SlowestHour),leaders$SlowestSlope),'',
  'Slopes in the sensitivity table are degrees F per decade. Strict/relaxed completeness and the broader season change the winter sample. All hours within each row still share identical winters. The separate trend table saves covariance lags 1, 4 and 8; these change uncertainty, not the OLS slope ranking.','',
  '## Definitions and limits','',
  'Primary completeness is inherited unchanged: at least 99% of winter hours, 98% within every month, 90% in every month/hour cell, and no gap longer than six hours. Each winter-hour mean weights its observed monthly cell means by calendar days. No missing temperature is filled. Observed days must represent missing days in the same month/hour cell.','',
  'Clock hours are fixed EST, without daylight-saving changes. Selected original observations may be up to 15 minutes from the target hour (10 minutes in that sensitivity). Midnight is nominal 00:00 EST; clock hours do not mean daily minima/maxima. These are December-February results, with November-March as sensitivity. Annual or summer rankings require their own seasonally balanced coverage analysis.','',
  'Trend fits reuse the prior OLS method: °F per decade against winter ending year, actual-calendar-year Bartlett/Newey-West lag-four covariance, n/(n−2) scaling and t(n−2) intervals. Missing winters are not compressed into adjacent years. Reported rankings are exploratory. Intervals for each single-hour slope are pointwise; 24-hour Bonferroni bounds and Holm p-values for those slopes are saved separately from the 276 pairwise comparison family.','',
  'All analyzed winters follow the March 1961 relocation. Later station exposure, ASOS, reporting-time, precision and source changes remain possible influences. Clock balancing and high coverage do not homogenize the record, attribute the cause of warming, or establish trends across every Tallahassee neighborhood.','',
  '## Reproduction and files','',
  'Run `Rscript hourly-coverage/winter_hour_trends.R` after the saved winter-means analysis exists. The design is hourly-coverage/WINTER_HOUR_TRENDS_DESIGN.md. Prior source hashes and checks are verified, and this analysis freezes hashes for its inputs. The earlier seasonal/day/night means and mean slope are recovered by averaging the 24-hour estimates. Every paired slope equals the difference between its corresponding two slopes. All outputs remain under Git-ignored local-data/hourly-weather/ghcnh-2026-12-15/winter-hour-trends-v1/.','',
  '- [Primary ranked hours](primary_djf_ranked_hours.csv)',
  '- [All hour/season/rule estimates and covariance lags](hourly_trend_estimates.csv)',
  '- [Winter/hour means and eligibility](winter_hour_means.csv)',
  '- [All 276 pairwise contrasts](all_276_hour_pair_contrasts.csv)',
  '- [Comparisons with the estimated fastest hour](fastest_hour_comparisons.csv)',
  '- [Sensitivity leaders](sensitivity_leaders.csv)',
  '- [Input hashes](input_manifest.csv)',
  '- [Verification](verification.json) and [analysis manifest](analysis_manifest.json)')
writeLines(report,file.path(out,'REPORT.md'))
