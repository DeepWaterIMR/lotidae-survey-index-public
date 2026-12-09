---
name: reviewer-size-fishable-2026-12
description: Reviewer follow-up after the tusk talk (2026-12-08) — size over time for both species; tusk fishable rise 2024–25 traced to the coastal survey moving stations to Nov–Dec plus the month effect.
metadata:
  type: project
---

WKBMSYSPiCT5 reviewers asked on 2026-12-08 (after the tusk talk) for (1) condition, mean length and size distribution per year, tusk and ling, and (2) what drives the 2024–25 rise of the tusk fishable index (distribution shift? single hauls?).

Answered in the decks `docs/benchmark/presentations/tusk-reviewer/` (new) and `ling-tow-length/` (size section added; retitled "Reviewer questions on the ling survey index", filename kept).

- Size helpers: `R/size_functions.R` (raised length distribution, mean length with haul bootstrap, relative condition = year effect in log W ~ log L + year). User chose relative condition over Fulton's K (b ≠ 3: tusk 3.17, ling 3.08). No weights: ling 2008, 2010–2013; tusk 2010, 2011, 2013.
- Driver figures: `docs/benchmark/presentations/R/fishable_driver_inputs.R`.
- Leave-one-out refits of the 2024–25 cruises (≥ 2 % of a year's fishable density) and top-5 hauls per year: `R/report/run_fishable_drivers.R` → report caches `fishable-drivers-{cruise,haul}.rds`.
- Key finding (data check 2026-12-08): the fishable share of the index is stable (~82 %), and the top-5-haul shares are as in other years, but the observed mean fishable density by region does not rise like the model index (Coast S falls). In 2024–25 the coastal survey (one vessel) fished about half its hauls in November–December; the stations around Lofoten–Vesterålen moved from October to November, the southern ones to December. The fmonth effect (index predicted for October) puts a November catch at ~0.72 of an October catch, so these catches are scaled up. The month contrast was estimated when November stations were in the south: confounded with area.
- Test: `R/report/run_month_refits.R` refits total and fishable without fmonth → cache `fishable-drivers-month.rds`. Result (2026-12-08, current final model): without fmonth the 2024–25 rise over 2019–23 is 21 % instead of 35 % (fishable) and 20 % instead of 36 % (total), so ~36 % of the fishable rise (log scale) is the month correction; AIC still favours fmonth (ΔAIC +32 fishable, +72 total; the total no-month refit fails a sanity check). Leave-one-out: rise 30–50 % without any one cruise, 34–36 % without any top haul; all refits pass sanity. Refits took 3.5–5.5 h each at load ~90. Open: how to model month (drop, by survey/region, smooth of day of year) in the selection rerun. Both scripts are untracked on Eucleia; remove them before the next git pull there.

**Why:** the month effect, not tusk, may carry part of the 2024–25 rise; this matters for the final model choice.
**How to apply:** take the month-effect question into the model selection rerun (options: drop fmonth, month by survey/region, smooth of day of year). Eucleia: the scripts were copied there untracked (no git pull during the selection reruns); remove `R/report/run_fishable_drivers.R` and `run_month_refits.R` there before the next `git pull`. See [[tusk-open-issues]], [[index-trend-not-level]], [[presentations]].

## Update 2026-12-09: coastal refits and spatial pattern

- Cache `data/output/tusk/report/fishable-drivers-coastal.rds` (from `R/report/run_coastal_refits.R`, run on Eucleia): rise 2024–25 over 2019–23 is fishable 36 % without the coastal survey (all_ok FALSE), 47 % without the coastal Nov–Dec hauls of 2024–25 (all_ok TRUE), total 44 % without those hauls (all_ok FALSE). Final model: fishable 35 %, total 36 %; no-month refit 21 %. So the month correction does not create the rise; the conclusion of the tusk reviewer deck now says so.
- Why the regional shares of the tusk index barely change: in the final IID model the spatiotemporal SDs are tiny (total: sigma_E 0.26 encounter, ~0 positive, against sigma_O 2.7; SD of epsilon over cells ~0.08 per year), so every region follows the shared year effect (regional rises 20–38 %). The smoothed AR1 model (no year effect, rho ~0.99) has AIC 159 lower and puts the rise off Lofoten–Vesterålen and Finnmark (Coast N +30 %, Coast S +6 %, total +18 %). Slide 7 of the tusk reviewer deck now shows this two-model change map (user decision 2026-12-09). A spatially varying recent-period effect was offered as a stronger test.
- Ling distance-smooth sensitivity fixed in `report_lib.R`: when s(distance) is already in the final model the test now drops it (`smooth_in_final`, `aic_smooth`); ling: AIC with minus without = -5.9, shape 3.6 %.
- Ling no-offset refits (2026-12-09, variants `no-offset-power` / `no-offset-smooth` in `run_report_sensitivity()`; offset = log(width x median distance), distance as a fixed effect): catch ∝ distance^b with b = 0.67 (95 % CI 0.46–0.89; encounter 0.65, positive 0.02), AIC 5.8 below the final model (offset + s(distance)); s(log distance) collapsed to the same line; index shape 1.5 % from the final model. Shown on the ling reviewer deck's expected-catch slide. A power-law catch model is a simpler candidate for the ling final model if the group wants it.
