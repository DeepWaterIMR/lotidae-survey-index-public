# Slide plan — ling: reviewer questions (tow length; size over time)

## Presentation brief

- Audience: WKBMSYSPiCT5 data-meeting participants and the reviewers who asked the questions.
- Duration: about 8 min talking in a 10–15 min slot, leaving time for discussion.
- Meeting or event: WKBMSYSPiCT5 data meeting, 9 December 2026.
- Purpose or decision: answer the four reviewer questions (tow speed, coastal-survey tow duration over time, how to test the effect of tow duration, 0.5 instead of 0.3 nmi minimum distance) and state what changes in the model selection.
- One-sentence story: Tow speed is stable; the expected catch grows less than in proportion to tow distance (distance^0.67), mainly in the encounter, but modelling this changes the ling index trend less than other data choices.
- HTML output filename: `ling-tow-length-wkbmsyspict5-2026-12-09.html`
- Data rule: tow speed and duration figures are redrawn from the compiled ling data (`data/output/ling/`); the distance effect, sensitivity indices and shape differences come from the report caches `sens-distance-smooth`, `sens-min-distance-0.5`, `sens-no-offset-power`, `sens-no-offset-smooth` and the other `sens-*` in `data/output/ling/report/`, and the sensitivity table of the rendered report (document 6),, read through `../R/deck_inputs.R` and `../R/model_deck_inputs.R` with the report stamp check. No numbers are typed.

## Proposed slides

| ID | Time | Message title | Primary evidence or explanation | Layout | Draft visible text | Speaker notes | Status |
|---|---:|---|---|---|---|---|---|
| 01 | 0:20 | Tow length and the ling survey index | Coastal-survey tow duration by year (slide 04 figure) | `Title slide` / `.title-slide` | Title, subtitle, author, IMR, date | Answers to the reviewers' questions. | rendered |
| 02 | 0:40 | The questions concern tow length and the size of ling over time | Question cards, each with a one-line answer | `Conclusion cards` / `.conclusion-cards` | Tow speed · coastal tow duration · testing duration · 0.5 nmi limit · size | The concern: catch not proportional to tow length + changing share of short tows → spurious trend. | rendered |
| 03 | 1:00 | Tow speed is stable at about `r speed_med` knots, so distance follows duration | Tow-speed histogram by gear type, with the plausible-range limits | `Text + figure` / `.text-figure` | Target speed 3 knots; median `r speed_med` kn; 90 % at `r speed_q` kn; `r n_flag` hauls flagged | Speed = distance / duration; flagged hauls keep their distance, duration set to missing. | rendered |
| 04 | 1:30 | Most coastal tows were short until `r last_majority`; median `r median_after` min since | Tow duration by year for the cruise series (coastal survey highlighted) | `Full figure` / `.full-figure` | — | Share ≤ 20 min by year (computed); winter survey moved to 15 min in 2011, ecosystem survey 15 min since 2005. | rendered |
| 05 | 1:00 | Tow length was tested on top of the swept-area offset | Two-step explanation: offset → test 1 smooth of distance, test 2 drop tows < 0.5 nmi | `Process flow` / `.process-flow` | Swept area from distance · s(distance) added to the fixed effects by the model selection (test refits without it) · tows < 0.5 nmi removed · compare index trend | Distance, not duration: the offset uses distance, distance is never missing, log distance and log duration r = 0.96 (computed). | rendered |
| 06 | 1:30 | Long tows encounter ling less often than the offset assumes | Distance effect of s(distance) relative to a median tow: combined, encounter, positive, with 95 % CIs | `Full figure` / `.full-figure` | (now a fixed effect) | ΔAIC with minus without the smooth; encounter slope negative with CI below zero; positive part flat to 2.5 nmi; few tows beyond. | rendered |
| 07 | 1:30 | Doubling the tow from `r dist_med` nmi raises the expected catch ×`r dbl` | Expected catch against tow distance, relative to a median tow: final model (offset × s(distance)) with 95 % CI, catch ∝ distance^b from the model without distance in the offset with CI, proportional line (offset alone); rug of tows | `Full figure` / `.full-figure` | Final model ×`r lwr`–`r upr` (95 % CI) · no distance offset: b = `r b` (`r ci`) · proportional: b = 1 | Added 2026-12-09 at the reviewers' request. Width-only offset log(width × median distance) keeps the index a density. b split into encounter and positive parts; ΔAIC against the final model; s(log distance) collapses to the power law. | rendered |
| 08 | 1:30 | The tow-length refits differ in shape from the index by only `r tow_range` % | Tabs: (a) model structures: offset, distance term and tow limit of the final and the four comparison models; (b) refitted indices of three comparison models against the final index; (c) shape difference of all sensitivity refits (report table), the tow-length tests highlighted; (d) new against previous final model (`report-before-sync-*`) | `Figure tabs` / `.figure-tabs` | Shape difference · without s(distance) `r a` · ≥ 0.5 nmi `r b` · no distance offset `r c` | Model structures tab added 2026-12-09; comparison models named by what they change ("Offset, no s(distance)", "Offset, hauls ≥ 0.5 nmi", "No distance offset, log(distance) term", "No distance offset, s(log distance)"). Only the trend is used by SPiCT. | rendered |
| 09 | 1:00 | Since `r size_from`, `r a`–`r b` % of the measured ling are of fishable size | Year × 5-cm length bin heatmap of raised shares, fishable threshold dashed | `Full figure` / `.full-figure` | — | Added 2026-12-08 after the tusk talk (reviewers asked for size over time for both species). Few measured ling per year. | rendered |
| 10 | 1:00 | Mean length has stayed within `r lo`–`r hi` cm since `r size_from` | Mean length ± 95 % haul-bootstrap CI, all series and the series with most ling | `Full figure` / `.full-figure` | — | Trend per decade (computed). | rendered |
| 11 | 1:00 | Weight at length has varied by at most `r x` % from the average | Relative condition (year effect in log W ~ log L + year) ± CI, thin years open | `Full figure` / `.full-figure` | — | b computed; Fulton's K not used; thin years and years without weights listed. | rendered |
| 12 | 1:00 | The 0.3 nmi limit stays; s(distance) added to the fixed effects | Conclusion cards + links to the data and report documents | `Conclusion cards` / `.conclusion-cards` | Tows · tow length (catch ∝ distance^b, CI; index shape within x %) · 0.5 nmi limit · final model (fixed effects; shape change from the previous model) · size | Titles and cards switch on `smooth_in_final` of the tow-distance test. Credit line. | rendered |

Total ≈ 13:00. Title changed 2026-12-08 to "Reviewer questions on the ling survey index" (subtitle "Tow length, and the size of ling over time"); the filename is kept so the published link still works. The questions and conclusion slides carry a size card.

## Approval

- [x] Audience, duration, purpose, story, and filename are agreed.
- [x] Each content slide has one declarative message title without a closing full stop.
- [x] Each content slide has one primary source of evidence or explanation.
- [x] Layouts are named using the learning-hub catalogue.
- [x] The plan was approved before the presentation was built; later slides were added on the user's request (2026-12-08 and 2026-12-09).
