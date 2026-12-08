# Slide plan — ling: background, survey selection and data

## Presentation brief

- Audience: WKBMSYSPiCT5 data-meeting participants (assessment scientists, reviewers); most know survey indices but not this project.
- Duration: 30-min slot, about 25 min talking (flexible).
- Meeting or event: WKBMSYSPiCT5 data meeting, 7–11 December 2026.
- Purpose or decision: show what the survey data are, how they were selected and filtered, and why; flag that lin.27.1-2 is not a closed population.
- One-sentence story: The IMR bottom-trawl surveys give a usable total biomass basis for ling in subareas 1 and 2, but they sample part of a population that extends into the North Sea.
- HTML output filename: `ling-survey-data-wkbmsyspict5-2026-12-07.html`
- Data rule: every number, figure and result title is computed at render time from `config.yaml` and `data/output/ling/` through `../R/deck_inputs.R`; nothing is typed in from the HTML documents. Exceptions: the ICES advice facts (cited, from the background document) and the 2025 regional figures (static images, labelled).

## Proposed slides

Revised 2026-12-03 after the author's review: author block under the subtitle; slide 2 explains the current rfb assessment; regional-trends tab removed; survey selection, positions and timing in one edge-figure walkthrough; haul filter and dataset merged; fishable slides together at the end.

| ID | Time | Message title | Primary evidence or explanation | Layout | Status |
|---|---:|---|---|---|---|
| 01 | 0:30 | Ling survey data | Survey-selection Fig. 1 map | `.title-slide` | revised |
| 02 | 2:00 | Ling 1–2 is assessed with the rfb rule from longline CPUE | r, f, b, m and the advice calculation (ICES 2025 advice) | `.metric-grid` (4 cards) | revised |
| 03 | 4:00 | Ling 1–2 is part of a population that extends into the North Sea | Tabs: Fig. 1, Norwegian landings by area, 2025 regional share | `.figure-tabs` | revised |
| 04 | 4:00 | Surveys enter the index when they catch ling | Catch by series → positions (click 1) → timing (click 2) | `.edge-figure` + fragments | revised |
| 05 | 2:00 | Gears differ and are standardised by their effective width | Width table + gear figure | `.table-figure` | kept |
| 06 | 2:00 | Filters leave N hauls, x % with ling | Filter steps with counts; positives, fishable, response | `.process-flow` | merged |
| 07 | 2:00 | The survey mix changes over time, which a simple mean cannot handle | Positive hauls and catch by year and series | `.wide-figure` | kept |
| 08 | 2:00 | Ling are caught along the coast and the shelf edge | Density map | `.full-figure` | kept |
| 09 | 2:00 | Fishable ling are ≥ 67 cm, from the longline length distribution | Length densities of fish numbers, longline vs survey | `.text-figure` | revised |
| 10 | 1:30 | x % of the hauls with ling contain fishable ling | Fishable share by source and year | `.text-figure` | kept |
| 11 | 1:00 | The surveys give a total biomass basis for part of the ling population | Conclusions + document links | `.conclusion-cards` | kept |

Total ≈ 23 min.

## Approval

- [ ] Audience, duration, purpose, story, and filename are agreed.
- [ ] Each content slide has one declarative message title without a closing full stop.
- [ ] Each content slide has one primary source of evidence or explanation.
- [ ] Layouts are named using the learning-hub catalogue.
- [ ] The plan is explicitly approved before the presentation is built or rendered.
