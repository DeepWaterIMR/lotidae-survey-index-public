# test-species-parity.R — the ling and tusk documents must be identical apart from the species.
#
# Run from the project root before rendering or committing:
#   Rscript ai/tests/test-species-parity.R          # check
#   Rscript ai/tests/test-species-parity.R write    # rewrite each tusk document from its ling twin
# The only allowed differences are the species name in the title and table-of-contents title
# ("Ling — " / "Tusk — "), the `index_species` value and the `SPECIES_NAME` fallback. Everything
# else that differs between the species belongs in config.yaml (decision 2026-11-06: keep the
# documents identical apart from index_species and the title).

`%||%` <- function(a, b) if (is.null(a) || is.na(a)) b else a

# "\u2014" is the em dash of the titles; escaped so the script runs in any locale.
to_tusk <- function(x) {
  x <- gsub("Ling \u2014 ", "Tusk \u2014 ", x, fixed = TRUE, useBytes = TRUE)
  x <- gsub('index_species <- "ling"', 'index_species <- "tusk"', x, fixed = TRUE, useBytes = TRUE)
  gsub('%||% "Ling"', '%||% "Tusk"', x, fixed = TRUE, useBytes = TRUE)
}

write <- identical(commandArgs(trailingOnly = TRUE)[1], "write")
ling <- list.files("docs", pattern = "^ling-.*\\.qmd$", recursive = TRUE, full.names = TRUE)
status <- vapply(ling, function(f) {
  twin <- file.path(sub("/ling$", "/tusk", dirname(f)), sub("^ling-", "tusk-", basename(f)))
  expected <- to_tusk(readLines(f, warn = FALSE, encoding = "UTF-8"))
  if (write) {
    writeLines(expected, twin, useBytes = TRUE)
    return("WRITTEN")
  }
  if (!file.exists(twin)) return(paste("FAIL (missing", twin, ")"))
  actual <- readLines(twin, warn = FALSE, encoding = "UTF-8")
  # Compare bytes, so the result does not depend on the session locale.
  same <- function(a, b) identical(charToRaw(a), charToRaw(b))
  n <- min(length(actual), length(expected))
  differ <- !mapply(same, actual[seq_len(n)], expected[seq_len(n)])
  if (length(actual) == length(expected) && !any(differ)) return("PASS")
  first <- which(differ)[1]
  paste0("FAIL (", twin, " differs from line ", first %||% min(length(actual), length(expected)) + 1, ")")
}, character(1))
for (i in seq_along(status)) cat(sprintf("%-6s %s\n", sub(" .*", "", status[i]), ling[i]),
                                 if (grepl("^FAIL", status[i])) paste0("       ", status[i], "\n"))
if (any(grepl("^FAIL", status))) quit(status = 1)
