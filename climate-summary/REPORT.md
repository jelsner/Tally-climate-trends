# Tallahassee's climate: changes and relationships

**A synthesis of the project's reports and reproducible analyses**

Prepared December 26, 2026 for James B. Elsner. Observational reference: Tallahassee airport, NOAA USW00093805. This report summarizes saved analyses; it does not refresh observations or refit the underlying climate models. Bracketed numbers identify the project sources in the final two pages.

## The main findings

The clearest result is warming in the airport record after the March 1961 relocation. Both summer and winter temperatures have increased, very hot nights have become more frequent over the longer airport record, and freezing lows and cold daytime highs have become less frequent since 1962. Daily-extrema and hourly winter analyses give similar warming estimates despite different definitions and coverage rules. [1-6]

Annual precipitation declined over 1962-2025. That conclusion is period-dependent: a longer station history and the recent 1997-forward period have substantially weaker, inconclusive mean trends. Modeled moisture deficit also increased in its separate historical analysis. These results describe airport-based indicators rather than uniform conditions throughout Tallahassee. [9-12]

| Indicator | Main estimated change | Analysis period |
|---|---|---|
| Winter-average temperature | +0.67 degrees F per decade | Winters ending 1962-2026 |
| Summer average daily low / high | +0.59 / +0.37 degrees F per decade | Summers 1962-2026 |
| Annual freezing lows / cold highs | -10.4% / -12.5% in expected counts per decade | 1962-2025 |
| Annual precipitation | -2.68 inches per decade | 63 complete years, 1962-2025 |
| Annual mean modeled moisture deficit | +2.63 mm per decade | 69 eligible years, 1945-2024 |

Several attractive interpretations remain unresolved. Larger estimated nighttime warming does not establish a statistically distinguishable day-night trend difference. Calendar peak dates do not show a resolved seasonal timing shift. Apparent changes in reported wind maxima are highly sensitive to sampling. Snow reports, dew point and thunder climatologies do not establish long-term changes in those phenomena. [3-8,13-19]

Relationships with the wider climate system are season-specific. After removing trends, the clearest airport/global temperature correlation is in July. A western U.S. region tends to have opposite temperature anomalies, while no comparably convincing year-round land precipitation counterpart emerges. These are concurrent associations, with substantial local weather variability remaining. [22-24]

<!-- pagebreak -->

# 1. What the record can tell us

## A consistent location, with an important historical boundary

The airport is the common observational reference. NOAA station history documents moves in 1940, 1946 and on March 29, 1961. Most recent comparisons begin with 1962, the first complete calendar year after the last of those moves. Winter comparisons begin with December 1961-February 1962. Later changes in equipment, exposure and reporting remain; the analyses do not homogenize the station record or resolve neighborhood differences. [1-4,9]

The April 1996 ASOS transition matters for hourly timestamps and observing practices. A November 2021 coordinate update is documented as a bulk sensor-location update and is not independently established as a physical station move. The returned historical equipment metadata also contain gaps. [1,3,25]

## Different analyses have different endpoints

| Analysis | Saved observational coverage and treatment |
|---|---|
| Preserved heat extension | Daily temperatures through October 18, 2026; 2026 annual hot-event counts assume no additional threshold events afterward. |
| Summer and winter temperature | Complete summer 2026 and winter 2025-26 are available. They require no full-year completion assumption. |
| Daily precipitation | December 2026 snapshot; complete annual totals end in 2025. Incomplete 2004 is excluded. |
| Hourly analyses | Frozen archive ends December 9, 2026. Missing archive-tail hours remain missing. |
| Soil-moisture comparison | Valid paired observations end September 2024 and contain substantial gaps. |
| Global comparisons | December 2026 source snapshots; primary matched comparisons use 1962-2025. |

Early and later temperature cohorts are 1962-1991 versus 1997-2026, using winter-ending years for winter and calendar years for summer, spring and fall. The annual-rainfall block comparison instead uses 1962-1991 versus 1996-2025; only 29 years in the later block are complete. These are descriptive study periods, not interchangeable official climate normals. [3,6-9]

## Measurement and inference conventions

Daily high/low midpoints differ from means of 24 hourly temperatures. Daily minima are proxies for nighttime conditions; they are not separately measured sunset-to-sunrise minima. The hourly series uses fixed EST, without daylight-saving shifts, and one eligible report within 15 minutes of each nominal hour. It selects on timing and metadata rather than temperature magnitude. Its coverage is 99.35% of expected hours, but completeness safeguards still exclude some seasons. [4,25,26]

Intervals in this synthesis are approximate 95% intervals under each saved model. Most mean trends use dependence-aware covariance; quantile and correlation analyses use block resampling. Pointwise intervals do not automatically account for every comparison. Multiple-testing decisions and paired contrasts are retained where the original analysis specified them. No new exclusions were chosen for this synthesis.

<!-- pagebreak -->

# 2. Seasonal temperatures have risen

## Winter warming is supported by two temperature definitions

Across 65 complete December-February winters ending 1962-2026, the daily high/low midpoint mean warms by **0.67 degrees F per decade**, with a 95% interval of **0.27 to 1.06**. Average daily lows warm by 0.75 and highs by 0.58 degrees F per decade. The main warming conclusion survives provider-QC-only, unrounded-temperature and November-March comparisons. [3]

The hourly analysis gives **0.66 degrees F per decade** (0.32 to 1.00), using 52 winters that pass the prespecified completeness rules. Hourly and daily results share a station and overlapping observations, so their agreement is methodological corroboration rather than independent regional confirmation. [4]

![Seasonal warming estimates](../local-data/climate-summary/2026-12-26/assets/seasonal_warming_evidence.png)

*Figure 1. Saved temperature slopes and pointwise 95% intervals. Daily winter and summer estimates use 65 seasons; the hourly winter estimate uses 52 eligible winters. Units are degrees F per decade. Sources [3,4,6].*

## Summer warming includes both lows and highs

Across 65 complete June-August summers, 1962-2026, average daily lows increase by **0.59 degrees F per decade** (0.39 to 0.79) and highs by **0.37** (0.22 to 0.52). Every retained summer has all 92 paired daily extrema. [6]

| Temperature measure | Earlier 30-season mean | Later 30-season mean |
|---|---:|---:|
| Winter daily midpoint | 52.33 F | 54.53 F |
| Summer daily midpoint | 80.70 F | 82.48 F |
| Summer average daily low | 70.38 F | 72.69 F |
| Summer average daily high | 91.02 F | 92.27 F |

The winter block difference is about **2.2 degrees F**; the summer midpoint difference is about **1.8 degrees F**. These block differences are descriptive and are not additional independent significance tests. [3,6]

The full winter station history is less simply summarized: the 1940-41 through 2025-26 midpoint slope is only 0.13 degrees F per decade, with an interval spanning zero. Earlier warm winters, colder middle decades and station changes make the post-1961 boundary consequential. This does not negate the post-move warming or establish that the full record had no change. [3]

<!-- pagebreak -->

# 3. Heat, cold and the timing of seasons

## Hot events increased; post-1961 cold events declined

| Event definition | Period | Change in expected count | Dependence-aware 95% interval |
|---|---|---:|---:|
| Hot day: daily high >=100 F | 1940-2026 | +1.97% per year | +0.18% to +3.79% |
| Hot night: daily low >=77 F | 1940-2026 | +4.63% per year | +3.13% to +6.15% |
| Freezing low: daily low <=32 F | 1962-2025 | -10.36% per decade | -16.02% to -4.32% |
| Cold high: daily high <50 F | 1962-2025 | -12.54% per decade | -19.79% to -4.63% |

These are multiplicative changes in expected event frequency, not changes in temperature or percentage-point changes in daily probability. Heat and cold rows have different time units and periods. The heat update preserves early partial years and its explicit 2026 completion assumption; excluding 2026 changes its slopes very little. Complete-year 1945-2025 heat analyses preserve the positive long-term direction. [1,2,11]

An 1892-forward reconstruction also gives positive hot-event trends (about 2.2% per year for days and 4.1% for nights). Its short 1940-1942 downtown/airport calibration has few threshold events and incomplete records; the direct airport record provides stronger evidence. [1]

For winter alone, expected freezing-day counts decrease by about 8.1% per decade and cold-high counts by 11.7%. The later 30-winter block averages 21.43 freezing days and 3.97 cold-high days, versus 28.70 and 6.07 earlier. Full-history annual cold-event trends are much less decisive. [2,3]

## Larger estimates do not establish faster nighttime warming

Winter and summer daily-low slopes are larger than their corresponding high-temperature slopes, but the paired differences include zero. In winter hourly data, 8 p.m. has the largest estimated slope (+0.75 F/decade) and 4 p.m. the smallest (+0.60). None of the 276 hour-pair comparisons passes the planned adjustment. The evidence supports warming across the day, without identifying a uniquely fastest-warming hour. [3-6]

High-temperature quantile estimates also rise. Summer daily-high slopes range from about 0.35 to 0.50 F/decade across the requested percentiles; paired upper-minus-median intervals include zero. The analyses do not establish faster warming of the upper tail. Frozen-model validation favors a nighttime trend over a full-period constant rate, with weaker evidence against a recent-climate benchmark; it does not establish acceleration or precise annual forecast skill. [1,6]

## Changes in calendar timing are not resolved

| Broad seasonal cycle, 31-day smoothing | Later-minus-earlier peak-date estimate | Approximate 95% shift window |
|---|---:|---:|
| Coldest average winter high | +4 days | -18 to +19 days |
| Coldest average winter low | -9 days | -23 to +25 days |
| Hottest average summer high | +14 days | -27 to +41 days |
| Hottest average summer low | +7 days | -11 to +21 days |

All four intervals include zero shift. Raw and smoothed dates differ. Spring/fall curves are descriptive epoch comparisons, without trend or extreme-date tests. [6-8]

<!-- pagebreak -->

# 4. Annual precipitation declined over the post-move record

Annual rainfall totals from **63 complete years in 1962-2025** decline by **2.68 inches per decade**, with a 95% interval of **1.47 to 3.90 inches of decline**. Starting after the documented 1965 gauge transition still gives a decline of 2.40 inches per decade (1.12 to 3.67). Provider-only and alternative dependence treatments preserve the negative post-move trend. [9]

The early 1962-1991 block averages **66.57 inches per year**, compared with **56.99 inches** for the 29 complete years in 1996-2025. Annual variability remains large: the post-move standard deviation is 12.59 inches. A temporal trend summarizes the record and does not predict an individual year's rainfall closely. [9]

## The trend depends on the period

The longer eligible record, 1943-2025, has a smaller slope of **-0.58 inches per decade**, with an interval from -2.06 to +0.90. The recent 1997-2025 sample gives **-0.24 inches per decade**, with an interval from -2.63 to +2.15. Consequently, the project supports a post-1961 decline without establishing a continued decline at that rate in recent decades or a uniform trend throughout the entire station history. [9]

## Median and upper annual totals

| Annual-total percentile | Trend, inches per decade | Approximate pointwise 95% interval |
|---|---:|---:|
| Median | -1.69 | -3.94 to -0.25 |
| 75th | -2.93 | -4.96 to -1.45 |
| 90th | -4.79 | -7.49 to -0.16 |
| 95th | -6.02 | -7.63 to +0.20 |

These quantiles describe annual totals conditional on year. Each fit uses all 63 years; none is a regression confined to the wettest subset. They do not measure changes in short-duration rainfall intensity. [10]

Upper-percentile slopes are more negative in point estimate, but **all paired upper-minus-median slope intervals include zero**. The 95th-percentile estimate is especially sensitive to 1964, and its main interval already includes zero. Approximate adjustment for the four slope comparisons retains negative intervals for the median and 75th percentile, while the 90th and 95th intervals span zero. Median inference also varies with the bootstrap block length. A disproportionately rapid decline in the wettest years is not established. [10]

## Completeness is essential

Daily amounts are summed once, in their native integer precision, and then converted to inches. Hourly multi-hour accumulations are not added together. Missing or flagged daily amounts remain unsupported. The year 2004 is excluded for three unavailable daily amounts; 2026 has no complete annual total. The existing NOAA LCD trace observation completes August 18, 2025 in the supplemented primary series; provider-only sensitivities omit that year. [9,21]

<!-- pagebreak -->

# 5. Modeled dryness and measured soil-moisture memory

## Mean modeled moisture deficit increased

Across 69 eligible years spanning 1945-2024, annual mean KBDI-equivalent moisture deficit increases by **2.63 mm per decade** (95% interval 0.58 to 4.67). Larger KBDI values represent drier modeled conditions. This is a mean deficit stock, not annual water loss, rainfall accumulation, groundwater decline or a municipal water-supply measure. [11]

The index snapshot retains its original weather-gap exclusions and a minimum 365-day restart/spin-up rule. Its 2025 annual mean is ineligible. The later rainfall module's documented trace supplement was not propagated into that earlier frozen index run. Thus complete 2025 rainfall and an unavailable 2025 KBDI annual mean reflect different preserved processing histories. [9,11]

The monthly deficit analysis gives its clearest adjusted result in May. May corresponds to about 31 mm more mean modeled deficit per global degree C, with an interval of 11 to 51 mm under the fixed-denominator convention and adjusted p=0.031. Other months have weaker adjusted evidence. [11]

## Nearby soil observations support a role for persistence

At Wakulla #1 SCAN, about 12 km southwest of the airport, deeper soil moisture tends to agree more strongly with KBDI's expected negative relationship. On 6,046 identical dates, seasonally adjusted correlations are about **-0.14 at 5 cm** and **-0.40 at 102 cm**. They are not perfectly monotonic with depth. [12]

A separate common-date averaging test uses 3,978 dates. At 5 cm, replacing the instantaneous observation with a 28-day trailing mean changes the correlation from **-0.195 to -0.373**. The gain toward the expected negative association is 0.178, with a whole-year bootstrap interval of 0.108 to 0.243. Smoothing already persistent deep measurements does not consistently improve agreement. This supports temporal memory as one contributor, without diagnosing depth as the cause. [12]

The measurements contain gaps and unresolved sensor/calibration issues, and the sites can receive different rainfall. These observations do not show that KBDI measures moisture at a particular depth or validate the full historical deficit trend.

## Historical changes relative to global warming

| Local indicator | Historical co-trend per global degree C |
|---|---:|
| Annual hot-day count | About 2.8 additional days per year |
| Annual hot-night count | About 7.7 additional nights per year |
| Annual mean modeled deficit | About 17.5 mm more deficit |

The normalization uses the 1945-2025 global linear warming rate; KBDI eligibility ends in 2024. These ratios divide local time slopes by a global time slope. Their reported intervals condition on the observed global slope and omit its uncertainty. They describe historical co-movement, without attributing all local change to global warming or estimating the response to the next degree of warming. [11]

<!-- pagebreak -->

# 6. Humidity, thunder and snow: seasonal context

These analyses describe the seasonal climate and recorded weather occurrence. They do not establish trends in humidity or thunderstorm frequency, and the snow-report trend is inconclusive. [13-15]

![Seasonal humidity and thunder profiles](../local-data/climate-summary/2026-12-26/assets/dewpoint_and_thunder_seasonality.png)

*Figure 2. Full-record monthly dew point means and frequencies of qualifying days with a current-thunderstorm code. These are climatologies, not fitted trends. Sources [13,14].*

## Summer humidity is persistent; winter humidity is more variable

Mean dew point rises from **41.4 F in January** to **72.4 F in July and 72.5 F in August**. The hourly 10th-90th percentile range is about 21-62 F in January, compared with 69-76 F in July. The warm-season record has persistently high dew points, while winter spans a much broader range of air masses. [13]

The dew point climatology uses 571,997 accepted hourly values, approximately 99.3% of expected slots. Calendar-day and monthly means balance the 24 clock hours. Checks of small dew-point/air-temperature inconsistencies and partial boundary years have negligible effects on the smoothed annual curve. No early/later humidity trend was fitted. [13]

## Thunder reports peak in midsummer

The largest pooled 31-day window is **July 12-August 11**, centered descriptively on July 27. Within that window, current-thunderstorm codes appear in about **5.8% of selected hours** and on **58.7% of qualifying days**. Monthly day frequencies are about 44% in June, 57% in July and 49% in August. [14]

Qualifying days require at least 20 selected hours, including four in each six-hour quarter. Codes are deduplicated across weather channels. Blank fields do not certify thunder-free conditions, and brief events between observations may be missed. Peak-window centers are descriptive; differences between early and later centers were not tested as timing changes. These observations are not counts of thunderclaps or lightning strikes. [14]

## Snow-bearing reports are rare, and do not reveal a clear trend

Among 64 complete calendar years, 1962-2025, **46 years had no retained snow-code detection** and 18 had at least one. The selected sample contains 61 temperature-consistent snow-bearing hours. The exploratory recorded-count trend is **+1.9% per decade**, with a wide interval from -20.6% to +30.7%. [15]

These are transmitted weather codes, not an independently confirmed snowfall catalogue or amounts in inches. Coding changes, questionable automatic reports and missed brief events limit interpretation. Zero detections are not proof that no snow occurred. The warming temperature record alone does not establish a declining trend in observed snow-report counts. [15]

<!-- pagebreak -->

# 7. Wind: reporting practice can resemble climate change

## Fixed-hour comparisons substantially change the apparent result

In summer, using all accepted reports on matched dates gives average reported daily maximum sustained winds of **13.43 mph in 1962-1991** and **14.62 mph in 1997-2026**. The apparent increase is about **1.19 mph**. [17]

On those matched dates, selecting one report per fixed hour instead gives **12.94 versus 12.91 mph**, a difference of only **-0.035 mph**. This is strong evidence that the apparent increase depends on the sampling/reporting method. It is not an established increase in wind climate. The analysis did not determine which meteorological processes generated the additional off-hour reports. [17]

![Wind maxima under different sampling](../local-data/climate-summary/2026-12-26/assets/wind_sampling_comparison.png)

*Figure 3. Summer averages of sampled daily maximum sustained winds. Both methods use matched qualifying days. These are reported maxima, not continuous daily peak measurements. Source [17].*

The pooled calendar curves remain useful descriptive summaries. Gusts, however, are available for a much smaller, selectively reported set of days. Their curve represents maxima on reported-gust days; missing gust reports are not assigned zero or substituted with sustained wind. This prevents a misleading all-day gust climatology. [16]

## Cardinal-direction preferences partly reflect binning

Most modern directions are reported in 10-degree increments. Placing them in 16 sectors of 22.5 degrees gives cardinal sectors three reporting values and other sectors two. A uniform direction lattice then creates a spurious 33% cardinal-sector excess. The preference persists in the post-2000 data, so it cannot simply be assigned to an older instrument or observer. [19]

Applequist proportionate binning distributes each rounded direction across sectors by angular overlap and removes this particular grid mismatch. It preserves calm/variable categories and all directional mass. It does not recover unmeasured fine directions or remove exposure, calm-threshold or instrument differences. [18]

| Season | Spring | Summer | Fall | Winter |
|---|---:|---:|---:|---:|
| Calm hours | 22.6% | 27.2% | 25.0% | 24.3% |

The corrected seasonal roses describe the observed directional climatology. They do not establish a trend in wind direction or calm frequency. [18,19]

<!-- pagebreak -->

# 8. Local and global warmth do not coincide uniformly

Trend normalization asks how long-run local and global changes compare. A different analysis asks whether months that are warmer than their trend expectation globally are also warmer than expected in Tallahassee. That analysis uses 64 matched years, 1962-2025, and removes separate calendar-month linear trends from both series. [22]

![Global and local monthly temperature correlations](../local-data/climate-summary/2026-12-26/assets/global_temperature_correlations.png)

*Figure 4. Airport/global correlations across years for each calendar month. Bars are pointwise 95% paired four-year-block bootstrap intervals after detrending. The global source is Berkeley Earth's current land-ocean series, identified as a beta release. Source [22].*

## July gives the clearest remaining association

July's detrended correlation is **0.40**, with a 95% block interval of **0.19 to 0.57**. August is **0.33** (0.08 to 0.54). Most other months are weak. January's full-period negative estimate (-0.28) is approximately zero in the modern 1997-2025 subset. Only July passes the primary 5% test after adjusting the twelve monthly tests. [22]

July's positive association remains with nonlinear time controls, provider-QC-only and hourly local temperatures. Its exact magnitude depends on the global product: NASA GISTEMP gives about **0.29**, compared with Berkeley's 0.40. Shared observing inputs and the global reconstruction's preliminary status remain relevant. [22]

## Conditional probabilities are less precise than a single percentage suggests

Tallahassee was above its fitted expectation in **18 of 29 globally above-expectation Julys**, or **62%**, compared with 48% of all Julys. The conditional proportion's approximate interval is **47-85%**. Positive residuals mean departures above the fitted month/year expectation, not departures above a fixed historical normal. This is a concurrent descriptive association, rather than demonstrated forecast skill. [22]

For annual mean temperatures, the raw local/global correlation is **0.72** and the detrended correlation only **0.26** (interval about -0.07 to +0.50). Shared long-term warming explains much of the raw association, while local weather variability remains substantial. The annual result is a supporting comparison, separate from the twelve monthly tests. [22]

<!-- pagebreak -->

# 9. Opposing anomalies and notable seasons

## A statistical counterpart is conditional on season and sample

The spatial searches seek the most negative detrended correlation with Tallahassee. The idea has a precedent in teleconnectivity and climate-dipole analysis. Unlike a geographic antipode, a statistical counterpart can move with season, timescale, sample or dataset, and may be weak or nonunique. [23,24]

| Search | Strongest year-round candidate | Selected pooled correlation |
|---|---|---:|
| Temperature: 2,314 eligible Berkeley 5-degree cells | Western Oregon / northern California | -0.36 |
| Precipitation: 3,574 eligible GPCC 2.5-degree land cells | Western Venezuela | -0.14 |

Both searches pool standardized calendar-month departures; these are not correlations of annual means or annual totals. Searching many locations can exaggerate the selected minimum. Split-period discovery/validation and search-wide shift diagnostics therefore matter more than the full-map winner alone. [23,24]

The western temperature cell remains negatively correlated in both halves, but the globally preferred location changes. Winter and fall favor the western U.S., summer favors the interior West, and January favors Alaska. The temperature correlation at the nearest cell to Tallahassee's geographic antipode in the Indian Ocean is only about **0.02** year-round. The western contrast is compatible with a PNA-type pattern; the project did not fit a circulation attribution. [23]

No clear stable year-round land precipitation antipode emerges. Its minimum is no more negative than about 14% of the whole-year shift reference maps. A more promising specific relationship occurs in **June in the Upper Mississippi Valley**: full-period r=-0.51; the early-period selected cell gives -0.57 and remains -0.46 in the later half. This warrants a focused check rather than a universal-counterpart claim. GPCC does not evaluate ocean counterparts. [24]

## Record rankings illustrate the range of weather

| Recorded comparison | Season/year | Value |
|---|---|---:|
| Warmest hourly summer, JJA | 2024 | 83.49 F |
| Coolest hourly summer, JJA | 1961 | 77.62 F |
| Warmest hourly winter, DJF | 2016-17 | 59.63 F |
| Coolest available-hour winter, DJF | 1977-78* | 46.51 F |
| Driest complete year, 1961-forward rankings | 2011 | 34.82 inches |
| Wettest complete year, 1961-forward rankings | 1964 | 104.20 inches |

*The 1977-78 winter fails the strict completeness rule: its descriptive available-hour rank is provisional. Rankings use actual hourly means or daily precipitation totals as labelled, not daily-extrema midpoints. Missing seasons can affect ranks; a closely spaced rank is not a significance test. Precipitation rankings exclude incomplete 2004 and 2026. [20,21]*

<!-- pagebreak -->

# Sources and reproducibility: part A

The numbered sources below are the saved project reports and their supported runners. The synthesis also inventories supporting pipeline reports and analysis scripts. The report, evidence table and source hashes were assembled without rerunning original climate models or retrieving new weather observations.

**Path key:** H = `local-data/hourly-weather/ghcnh-2026-12-15/`; D = `local-data/daily-weather/ghcnd-2026-12-15/`. Other paths are relative to the project root. Full paths and SHA256 hashes are in the accompanying source catalog and reviewed-project inventory.

**[1] Extreme heat and historical extension.** `extension-2026/REPORT.md`. Runner: `extension-2026/run_analysis.py`. Retains original-data repairs, the explicit 2026 completion assumption, historical calibration uncertainty and frozen temporal validation. The published starting point is Elsner & Elsner (2019), DOI 10.1002/joc.6308; the extension itself has not undergone peer review.

**[2] Annual freezing lows and cold highs.** `cold-extremes/results/REPORT.md`. Runner: `cold-extremes/run_analysis.R`. Counts complete calendar years and separates post-move, full-history and recent-period results.

**[3] Daily winter warming.** `winter-warming/results/REPORT.md`. Runner: `winter-warming/run_analysis.R`. Primary season, coverage, flags, station history and planned supporting comparisons.

**[4] Hourly winter means.** `H/winter-means-v1/REPORT.md`. Runner: `hourly-coverage/winter_means.R`. Completeness rules, fixed-clock weighting and matched daily/hourly comparisons.

**[5] Winter warming by hour.** `H/winter-hour-trends-v1/REPORT.md`. Runner: `hourly-coverage/winter_hour_trends.R`. Same winters at all hours and adjusted paired hour contrasts.

**[6] Summer warming, high-temperature quantiles and hottest dates.** `local-data/summer-temperature/summer-1962-2026-high-quantiles-v1/REPORT.md`. Runner: `summer-temperature/run_analysis.R`. This final high-only quantile scope takes precedence over the earlier exploratory release.

**[7] Coldest calendar dates.** `local-data/temperature-calendar-minima/winter-periods-v1/REPORT.md`. Runner: `winter-warming/calendar_minima.R`. Raw and smoothed minima, source checks and whole-winter uncertainty.

**[8] Spring/fall calendar curves.** `local-data/temperature-calendar-seasons/spring-fall-epochs-v1/REPORT.md`. Runner: `seasonal-calendar/plot_spring_fall.R`. Recent fall smoothing stops November 27 because later December padding is incomplete.

**[9] Annual precipitation.** `D/annual-rainfall-v1/REPORT.md`. Runner: `annual-rainfall/run_analysis.R`. Daily flags, trace supplement, annual completeness, station/gauge eras and actual-year trend covariance.

**[10] Annual precipitation quantiles.** `D/annual-quantiles-v1/REPORT.md`. Runner: `annual-rainfall/run_quantile_analysis.R`. Shared calendar-block resampling, paired slope contrasts and upper-tail influence checks.

**[11] Local indicators per global degree of warming.** `warming-normalization/results/REPORT.md`. Runner: `warming-normalization/run_analysis.R`. Ratios of time trends and fixed-denominator intervals. The older KBDI covariance implementation uses retained-year lag positions when years are missing, a difference from later actual-calendar-year analyses.

**[12] Soil-moisture memory.** `soil-moisture-memory/results/REPORT.md`. Runner: `soil-moisture-memory/run_analysis.R`. Matched-date depth/window comparisons, seasonal adjustments, gaps and calendar-year resampling.

<!-- pagebreak -->

# Sources and reproducibility: part B

**[13] Dew point climatology.** `H/dewpoint-climatology-v1/REPORT.md`. Runner: `hourly-coverage/dewpoint_climatology.R`. Independently screened dew points at selected hours; monthly and calendar means balance all clock hours.

**[14] Thunder calendar climatology.** `H/calendar-thunder-v1/REPORT.md`. Runner: `hourly-coverage/calendar_thunder.R`. Weather-code namespaces, current versus vicinity/past reports and hourly/daily observation denominators.

**[15] Snow-coded reports.** `H/snow-reports-v1/REPORT.md`. Runner: `hourly-coverage/snow_reports.R`. Code/temperature conflicts, report-coverage eligibility and rare-count uncertainty.

**[16] Wind and reported gust calendar curves.** `H/wind-calendar-v1/REPORT.md`. Runner: `hourly-coverage/wind_calendar.R`. Daily coverage and the conditional nature of the reported-gust sample.

**[17] Wind epochs and sampling.** `H/wind-calendar-epochs-v1/REPORT.md`. Runner: `hourly-coverage/wind_calendar_epochs.R`. Same-date all-report and fixed-hour comparisons, without a homogenized wind trend claim.

**[18] Corrected seasonal wind roses.** `H/wind-roses-v1/applequist-proportionate-full-record-v1/REPORT.md`. Runner: `hourly-coverage/wind_rose_correction.R`. The individual seasons and original four-panel report are preserved as supporting products. Correction follows Applequist (2012), DOI 10.1175/JAMC-D-11-0193.1.

**[19] Wind-direction rounding.** `H/wind-roses-v1/direction-resolution-v1/REPORT.md`. Runner: `hourly-coverage/wind_direction_resolution.R`. Reporting-lattice audit and modern-period bin-width checks.

**[20] Hourly season rankings.** `H/season-rankings-v1/REPORT.md`. Runner: `hourly-coverage/seasonal_temperature_rankings.R`. Available-hour rankings are distinguished from strict eligible-season lists.

**[21] Driest and wettest years.** `D/annual-rankings-v1/REPORT.md`. Runner: `annual-rainfall/rank_years.R`. Requires complete daily totals; flags 1961 for spanning the airport move.

**[22] Local/global monthly temperature.** `local-data/global-temperature/berkeley-2026-12-23/monthly-correlation-v1/REPORT.md`. Runner: `global-temperature/run_analysis.R`. Separate trends, paired block uncertainty, twelve-test adjustment and NASA/hourly/nonlinear sensitivities.

**[23] Temperature anomaly counterparts.** `local-data/global-temperature/antipode-2026-12-23/analysis-v1/REPORT.md`. Runner: `global-temperature/temperature_antipode.R`. Berkeley Earth 5-degree beta field, eligible-cell checks, pooled monthly correlations, split validation and teleconnectivity references.

**[24] Precipitation anomaly counterparts.** `local-data/global-precipitation/gpcc-2026-12-23/antipode-v1/REPORT.md`. Runner: `global-precipitation/run_analysis.R`. GPCC Monthly V2025 land data, publisher checksums, station-support/skewness sensitivities and search-aware checks. Dataset DOI: 10.5676/DWD_GPCC/MONTHLY_V2025_250.

**[25] Hourly coverage audit.** `H/audit/REPORT.md`. Runner: `hourly-coverage/run_audit.R`. Timestamp conventions, variable coverage, source flags and the incomplete archive tail.

**[26] One observation per fixed hour.** `H/selection-v1/REPORT.md`. Runner: `hourly-coverage/select_hourly.R`. Explicit special reports excluded, deterministic tie rules and selection sensitivities. Legacy SAO reports can still mix routine and special observations.

## What accompanies this synthesis

The saved `key_findings.csv` extracts headline estimates directly from their result tables. `source_catalog.csv` links numbered references to full report/runner paths and hashes. `reviewed_project_inventory.csv` inventories current reports, analysis scripts and key numerical tables, including supporting reports beyond the numbered summaries. `evidence_checks.json` records the numerical and file checks used for this synthesis. Existing analyses and source observations remain unchanged.
