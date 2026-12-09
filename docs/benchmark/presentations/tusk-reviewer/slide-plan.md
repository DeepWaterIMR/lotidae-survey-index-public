# Slide plan — tusk: size over time and the 2024–2025 fishable rise

## Presentation brief

- Audience: WKBMSYSPiCT5 data-meeting participants and the reviewers who asked the questions after the tusk talk.
- Duration: about 9 min talking in a 10–15 min slot, leaving time for discussion.
- Meeting or event: WKBMSYSPiCT5 data meeting, 9 December 2026.
- Purpose or decision: answer the two reviewer questions on tusk: (1) condition, mean length and size distribution per year; (2) what drives the 2024–2025 rise of the fishable index (a distribution shift, single hauls?).
- One-sentence story: Tusk size and condition show no trend, and the 2024–2025 rise of the fishable index follows the total index, depends on no single cruise or haul, and holds without the coastal survey.
- HTML output filename: `tusk-size-fishable-wkbmsyspict5-2026-12-09.html`
- Data rule: size figures are computed from the compiled tusk data and length data (`data/output/tusk/`) with `R/size_functions.R`; the driver figures from the report caches (`post-fishable-iid`, `post-total-iid`, `post-total-ar1`, `prediction-grid`, `loso`) and the model data of the report context, through `../R/model_deck_inputs.R` (report stamp check) and `../R/fishable_driver_inputs.R`; the leave-one-out refits from the caches `fishable-drivers-cruise` and `fishable-drivers-haul` (`R/report/run_fishable_drivers.R`, final model of 2026-12-08), the month refits from `fishable-drivers-month` (`R/report/run_month_refits.R`) and the coastal refits from `fishable-drivers-coastal` (`R/report/run_coastal_refits.R`). The render stops when a cache is missing. No numbers are typed.
- Approved with the plan of 2026-12-08 (relative condition, refits with the current final model). Slides 10–11 added the same day after the data check pointed to the survey timing. Revised 2026-12-09 after the reviewers' comments: slide 07 compares the final model with the AR1 model instead of anomaly maps, and slide 12 (without the coastal survey) was added.

## Proposed slides

| ID | Time | Message title | Primary evidence or explanation | Layout | Draft visible text | Speaker notes | Status |
|---|---:|---|---|---|---|---|---|
| 01 | 0:20 | Reviewer questions on the tusk survey index | Length distribution heatmap (slide 03 figure) | `Title slide` | Title, subtitle, author, IMR, date | The two questions from the tusk talk. | rendered |
| 02 | 0:30 | The questions ask whether tusk got bigger and what raised the fishable index | Two question cards | `Conclusion cards` | Size over time · fishable rise 2024–25 | Fishable = share of catch weight ≥ `OVER_CM` per haul. | rendered |
| 03 | 1:00 | Since `r y0`, `r a`–`r b` % of the measured tusk are of fishable size | Year × 5-cm length bin heatmap of raised shares, fishable threshold dashed | `Full figure` | — | Raised by the subsample factor; years with < 10 fish dropped; mix of series changes. | rendered |
| 04 | 1:00 | Mean length has stayed within `r lo`–`r hi` cm since `r y0` | Mean length ± 95 % haul-bootstrap CI, all series and CoastalS | `Full figure` | — | Slope per decade (computed); CoastalS alone shows the same, so not the series mix. | rendered |
| 05 | 1:00 | Weight at length varies by at most `r x` % between years | Relative condition (year effect in log W ~ log L + year) ± CI, thin years open | `Full figure` | — | b (computed); Fulton's K not used because b ≠ 3; years without weights listed. | rendered |
| 06 | 1:00 | The fishable index rose `r f` % with the total index (`r t` %) | Fishable and total index with CIs, fishable share below; 2024–25 shaded | `Full figure` | Fishable share `r s_base` → `r s_recent` | Rise = mean 2024–25 over mean 2019–23. The share is stable, so the rise is more tusk, not bigger tusk. | rendered |
| 07 | 2:30 | Final model: rise everywhere; AR1 fields: mostly `r region` | Tabs, each with a caption: (a) change by model: total density per cell, 2024–25 over 2019–23, final model (year effect, IID fields) and smoothed index (AR1 fields, no year effect), cells with 99 % of the tusk, log colour scale −50 % to +100 %; (b) relative change: final fishable model coloured around the index rise (white = the index rise); (c) fishable index by region from the final model; (d) observed mean fishable catch per haul by region | `Figure tabs` | — | The final model's IID fields have a small SD, so every area follows the shared year effect and the rise looks even; the AR1 fields, with ρ ≈ 1, let regional trends diverge and put the rise mostly in the north (computed region shares). Observed means are independent of the model. | rendered |
| 08 | 1:30 | The five largest hauls hold `r a` and `r b` % of the 2024–25 fishable density, as before | Tabs: cruise shares by year (series colours); top-1 and top-5 haul shares | `Figure tabs` | — | Coastal survey one vessel in 2024–25; Helmer Hanssen 2025 "Other" cruise share (computed). | rendered |
| 09 | 1:30 | Without any single cruise or haul the index still rises by `r min`–`r max` % | Tabs: rise of the index without each left-out cruise · haul, against the final rise | `Figure tabs` | — | Selection: 2024–25 cruises with ≥ 2 % of a year's fishable density, top-5 hauls per year; same mesh; sanity flags shown. | rendered |
| 10 | 1:30 | In 2024–2025 the coastal survey fished `r a`–`r b` % of its hauls in November–December | Tabs: coastal hauls by month and year; map of hauls by month, base vs recent; month effect relative to October (total, fishable) | `Figure tabs` | Base share; November scaling factor | Added 2026-12-08: the observed means by region rise less than the model; the coastal survey moved stations to Nov–Dec and the month effect scales them up. | rendered |
| 11 | 1:30 | Without the month effect the fishable rise is `r x` %, not `r y` % | Total and fishable index, final vs refit without fmonth, each / mean | `Full figure` | Total-index rise without month; ΔAIC | Cache `fishable-drivers-month` (`R/report/run_month_refits.R`). Options for the final model go to the selection rerun. | rendered |
| 12 | 1:30 | Without the coastal survey the fishable index still rises `r x` % | Rise of the total and fishable index, 2019–23 to 2024–25: final model and refits without the coastal survey, without its Nov–Dec hauls, without the month effect | `Full figure` | Without coastal Nov–Dec hauls: fishable `r a`, total `r b` · without the survey: total `r c` | Added 2026-12-09. Same mesh, fields, family and terms; without the survey all its hauls of all years are left out (LOSO of the report). | rendered |
| 13 | 1:00 | Size is stable; the rise holds (or is smaller) without the coastal survey | Cards + links to the data and report documents; credit line | `Conclusion cards` | Size · condition · rise · survey timing (rise without the coastal survey and without its Nov–Dec hauls) | Title switches on whether the rise without the coastal survey is at least 75 % of the final rise. | rendered |

Total ≈ 15:00.

## Approval

- [x] Audience, duration, purpose, story, and filename are agreed (plan of 2026-12-08).
