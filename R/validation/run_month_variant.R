# Fit, cross-validate or assemble one month-effect variant of the final model (see
# R/validation/month_variants.R).
#   Rscript R/validation/run_month_variant.R <species> <total|fishable> <variant> <fit|cv> [n_workers]
#   Rscript R/validation/run_month_variant.R <species> assemble
a <- commandArgs(trailingOnly = TRUE)
source(here::here("R", "validation", "month_variants.R"))
if (identical(a[2], "assemble")) {
  assemble_month_variants(a[1])
} else {
  run_month_variant(a[1], a[2], a[3], a[4], n_workers = if (length(a) > 4) as.integer(a[5]) else 10L)
}
cat("MONTH VARIANT DONE\n")
