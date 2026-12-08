---
name: fishable-length
description: Fishable-length thresholds for the SPiCT fishable-biomass index (ling 67 cm, tusk 39 cm at 25 % of mode; earlier 73/43 at 50 %) and how they were derived.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-05
---

# Fishable-length thresholds

- **Ling: 67 cm. Tusk: 39 cm** (since 2026-11-16). Set as `OVER_CM` in `config.yaml → SPECIES_SETTINGS`; rule share in `FISHABLE_PROP: 0.25`.
- Rule: length where the 5-cm running mean of the pooled length frequency first reaches 25 % of its mode on the ascending limb. At 50 % (first version, 2026-11-05) the thresholds were ling 73, tusk 43 cm.
- 2026-11-16 user decision: lower to 25 % so the fishable index covers more of the lengths the fishery catches and ling gets more positive hauls (first ling fishable fit collapsed for lack of data). At 25 %: 94 % of ling and 96 % of tusk reference-fleet fish are at or above the threshold.
- Data: Norwegian reference fleet (Referanseflåten-Hav/Kyst), gear category Hooks, ICES areas 27.1.* and 27.2.*, 2001–2026, read from the IMR Biotic database on the laptop 2026-11-05 (DB updated 2026-10-29). Not saved (confidential).
- Summary (aggregates only, database of 2026-10-29): ling n = 137 983, mode 85 cm, 10th percentile 70 cm, median 86 cm; tusk n = 269 768, mode 54 cm, 10th percentile 42 cm, median 52 cm. The background render of 2026-11-25 (2001–2025) gives ling 136 911 fish, mode 85 cm, and tusk 266 799 fish, mode 51 cm, with the same thresholds (67, 39 cm). The 50 % rule (73, 43 cm) is the threshold sensitivity (`SENSITIVITY_OVER_CM`). 10th percentile and median stable across 2000–2007, 2008–2015, 2016–2026.
- Tusk L50 maturity 48–58 cm (Andrade et al. 2026), so the tusk threshold is below maturity.

**Why:** user asked for thresholds from longline lengths. **How to apply:** recompute only with the same rule; rerun if reference-fleet data change substantially.

## Gillnet check (2026-12-07)

- Question: add gillnet lengths, since most ling is now caught by gillnets? Reference-fleet ling measured by gear 2001–2025: Hooks 136 911, Gillnets 66 564 (67 % of measured ling in 2016–2025). Gillnets catch larger ling: mode 93 cm, 25 % threshold 78 cm (hooks 85, 67). Tusk gillnets: 23 122 fish, threshold 45 cm.
- 67 cm already includes 95.5 % of gillnet ling (39 cm: 99.6 % of gillnet tusk), so longlines, the least size-selective gear, set the lower bound.
- Catch-weighted mixture (gear distributions normalised, gillnet weight w): ling 70 / 72 / 74 cm at w = 0.5 / 0.67 / 0.8 (2001–2025); tusk 41 / 42 / 43. Ling at w ≈ 0.67 is close to the 73 cm sensitivity already run.
- Decision 2026-12-07 (user): keep the longline thresholds; gillnet comparison added to the stock background (section "Gillnet catches", `FISHABLE_CHECK_GEAR`, `fishable_length_mixture()`). Gillnet catch share from sales notes still unchecked.
