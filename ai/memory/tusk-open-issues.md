# Tusk index: open issues to flag (decided 2026-11-25)

The user reviewed the tusk report (tusk-6-report) and wants two issues flagged for the tusk indices. Both are to be studied when the benchmark presentations are made. Nothing is removed from the data for now.

1. **CoastalS cruise G.O.Sars 1998016** (70 hauls, 42 with tusk, Oct–Nov 1998). Influence 0.49, leverage 5.2. It appears to create the 1998 spike in the total biomass index. It may still be correct data, simply a cruise that caught a lot of tusk. Flag it as a potential issue; do not remove it.
2. **EcoS influence on the tusk index.** Leaving out EcoS gives influence 0.46 and a mean absolute change of 87%, although EcoS has only 13% of the hauls. The mechanism is not understood. Study it together with the rest of the leave-one-survey-out analysis, including EggaN, whose leave-out refit fails the sanity checks, and EggaS, whose influence is −0.35.

The user judged the other influence results for cruises and hauls unproblematic. That includes Johan Hjort 2006213 in 2006, which the spike check also flags. The user accepted the other open items for now: the ling retrospective peel 4 failure and the redfish regions not yet being in the template.

**Why:** these are the two points a benchmark reviewer is most likely to question for tusk.

**How to apply:** mention both in the tusk report and summary text and in the presentations. Before the full rerun of all models, investigate EcoS: where it samples compared with the other series, its catches, and how the year factor and the spatial field change without it.

## EcoS investigation (2026-11-25)

Refit of the tusk total biomass (IID) model without EcoS on Eucleia (same specification and mesh; passes sanity; scripts and logs in `logs/investigate/` and the fit in `data/output/tusk/investigate/` on Eucleia).

- **The influence is a level shift through the reference month.** The prediction grid uses month 8 (August, the most sampled month by hauls), and EcoS holds 1 451 of the August hauls and 250 of the 379 August positives; the other August hauls are BSS (1995–2002), EggaN (slope, 2 % positive) and Other. Without EcoS the August effect (sum of both components, log scale) drops from 0.41 to −0.20, which alone multiplies the index by 0.54. With the month effect held fixed the 2020 index changes by only 0.96. Hence the ratio of about 0.5–0.65 in every year, including 1995–2002 before EcoS started.
- **Trend effect is small.** The year factors without EcoS rise by 0.35 (log) on average in 1995–2002 and by 0.23 in 2003–2025, so EcoS makes the recent part of the series about 11 % higher relative to the early part. 2007 depends most on EcoS (year factor change 0.01 instead of about 0.2).
- Spatial fields change little where the biomass is (Norwegian coast −0.25 to −0.30 on the log scale, compensated by the year factors); range, sigma_O, sigma_E and the depth smooth hardly change.
- **Consequences.** For SPiCT a constant level shift is absorbed by the catchability, so EcoS hardly matters for the assessment. But the absolute level of the tusk index depends on the reference month, which is set by the most sampled month (August, mostly EcoS in the Barents Sea) while about 86 % of the predicted biomass is on the Norwegian coast, sampled by CoastalS in October–November. The month factor is confounded with the survey series, so it acts as a survey catchability term. The leave-out influence mixes level and trend; a trend-only measure (indices divided by their means) would separate them. The EggaS influence (ratio about 1.35 in every year, including years before EggaS) is probably the same kind of shared-parameter effect; not investigated.
- **Decided (user, 2026-11-25):** the trend matters, not the level ([[index-trend-not-level]]). REFERENCE_MONTH is October (CoastalS) for both species; the index timing follows it; the leave-one-survey-out section reports a level ratio and a trend change. Add the finding to the report text (done through the trend measure) and to the benchmark presentations.
