---
name: first-fit-diagnostics
description: Base structures chosen after the 1995 variant run of the first fits (month term per species, AR1 without spatial field, IID with year).
metadata:
  type: decision
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-16
---

## Base structures after the 1995 variant run (2026-11-16, user decision)
- 24 variants at 30 km mesh, data from 1995 (`logs/fit_variants.R` on Eucleia; summary `data/output/variant-summary.rds`).
- IID products keep the year factor (lower AIC in every pair; ling fishable with year: σE → 0, to revisit in validate).
- Month: ling none (positives Apr–Jul: 14, 7, 0, 2 → s(month) collapses to linear, factor month non-PD); tusk factor month (passes sanity, best AIC). `MONTH_TERM` per species in config.yaml.
- Smoothed AR1: spatial field off (`SMOOTHED_SPATIAL: "off"`); ω → 0 with ρ ≈ 0.99, AIC unchanged. RW worse (ΔAIC ≈ 19 ling, 193 tusk).
