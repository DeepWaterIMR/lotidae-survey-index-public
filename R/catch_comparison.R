# catch_comparison.R — compare three catch series for ling and tusk in ICES subareas 1 and 2:
#   1. ICES Stock Assessment Graphs (SAG, icesSAG): landings of the 2025 assessment;
#   2. the 2025 ICES advice sheets (data/source/ICES_advice/), Table 7: official catch by area
#      (tusk also by country, so the Norwegian share is available);
#   3. Norwegian sales notes aggregated by ICES area (data/output/<sp>/landings-by-area.rds,
#      docs/benchmark/presentations/R/landings_by_area.R).
#
# Usage (project root; internet for SAG):  Rscript R/catch_comparison.R
# Writes data/output/catch-comparison.rds (long table) and ai/review/catch-comparison.png.

stocks <- c(ling = "lin.27.1-2", tusk = "usk.27.1-2")
advice_files <- c(ling = "lin.27.1-2_advice_2025.pdf", tusk = "usk.27.1-2_advice_2025.pdf")

# 1. ICES SAG ----------------------------------------------------------------------------
sag <- purrr::imap(stocks, function(stock, species) {
  key <- icesSAG::findAssessmentKey(stock, year = 2025)
  icesSAG::getSummaryTable(key) |>
    dplyr::transmute(species, year = .data$Year, area = "1 and 2", source = "ICES SAG",
                     tonnes = dplyr::coalesce(as.numeric(.data$catches), as.numeric(.data$landings)))
}) |>
  dplyr::bind_rows()

# 2. Advice sheets, Table 7 ----------------------------------------------------------------
# Words of one page as numbers: "8 362" is split into two words by the PDF, so a three-digit
# word right after a number (gap of at most 4 points) is joined to it.
page_numbers <- function(words) {
  words <- words[order(words$y, words$x), ]
  words$right <- words$x + words$width
  keep <- rep(TRUE, nrow(words))
  for (i in seq_len(nrow(words))[-1]) {
    j <- max(which(keep[seq_len(i - 1)]))
    if (grepl("^[0-9]{3}$", words$text[i]) && grepl("^[0-9]+$", words$text[j]) &&
        abs(words$y[i] - words$y[j]) < 2 && words$x[i] - words$right[j] <= 4) {
      words$text[j] <- paste0(words$text[j], words$text[i])
      words$right[j] <- words$right[i]
      keep[i] <- FALSE
    }
  }
  words <- words[keep, ]
  words$text <- sub("\\*$", "", words$text)
  words
}

# Rows of Table 7: a year (1980-2030) at the left margin followed by numbers on the same line.
table7_rows <- function(file) {
  pages <- pdftools::pdf_data(file)
  start <- which(vapply(pages, function(p) any(p$text == "Table" & c(p$text[-1], "") == "7"), logical(1)))[1]
  purrr::map(pages[start:(start + 1)], function(p) {
    w <- page_numbers(as.data.frame(p))
    t7 <- if (any(w$text == "Table" & c(w$text[-1], "") == "7")) min(w$y[w$text == "Table" & c(w$text[-1], "") == "7"]) else 0
    t8 <- w$y[w$text == "Table" & c(w$text[-1], "") == "8"]
    end <- if (length(t8)) min(t8) else Inf
    yrs <- w[grepl("^(19[89][0-9]|20[0-3][0-9])$", w$text) & w$x < 130 & w$y > t7 & w$y < end, ]
    yrs <- yrs[as.integer(yrs$text) < 2025, ]  # the advice year appears only in running text
    purrr::map(seq_len(nrow(yrs)), function(i) {
      r <- w[abs(w$y - yrs$y[i]) < 2 & w$x > yrs$right[i] & grepl("^[0-9]+$", w$text), ]
      data.frame(year = as.integer(yrs$text[i]), value = as.numeric(r$text), right = r$right,
                 page = p$y[1])
    }) |>
      dplyr::bind_rows() |>
      dplyr::mutate(header = list(w[w$y < min(yrs$y) & w$y > t7, ]))
  })
}

# Ling: four right-aligned columns (Subarea 1, 2.a, 2.b, Total), found per page by clustering
# the right edges of the numbers.
parse_ling <- function(file) {
  table7_rows(file) |>
    purrr::map(function(rows) {
      edges <- sort(unique(round(rows$right)))
      cl <- stats::cutree(stats::hclust(stats::dist(edges)), h = 10)
      centres <- sort(tapply(edges, cl, mean))
      stopifnot(length(centres) == 4)
      rows$area <- c("1", "2.a", "2.b", "Total")[vapply(rows$right, function(r) which.min(abs(centres - r)), 1L)]
      rows
    }) |>
    dplyr::bind_rows() |>
    dplyr::transmute(year, area, nation = "All", tonnes = value)
}

# Tusk: columns by country within each area; numbers are matched to the nearest header word
# (right edges agree within a few points). Only the Norwegian and total columns are kept.
parse_tusk <- function(file) {
  rows <- table7_rows(file)[[1]]
  h <- rows$header[[1]]
  h$right <- h$x + h$width
  h <- h[h$text %in% c("Norway", "Russian", "Faroes", "Iceland", "Ireland", "France", "Germany",
                       "Greenland", "Scotland", "W", "Total"), ]
  # Areas by header x position: Subarea 1 up to the first "Total", 2.a to the second, 2.b to the
  # third; the last "Total" is the overall total.
  tot <- sort(h$right[h$text == "Total"])
  h$area <- cut(h$right, c(-Inf, tot[1] + 3, tot[2] + 3, tot[3] + 3, Inf), labels = c("1", "2.a", "2.b", "Total"))
  h$nation <- ifelse(h$text == "Total", "All", h$text)
  i <- vapply(rows$right, function(r) which.min(abs(h$right - r)), 1L)
  stopifnot(all(abs(h$right[i] - rows$right) < 12))
  rows |>
    dplyr::mutate(area = as.character(h$area[i]), nation = h$nation[i]) |>
    dplyr::filter(nation %in% c("Norway", "All")) |>
    dplyr::transmute(year, area, nation, tonnes = value)
}

advice <- dplyr::bind_rows(
  parse_ling(here::here("data/source/ICES_advice", advice_files[["ling"]])) |> dplyr::mutate(species = "ling"),
  parse_tusk(here::here("data/source/ICES_advice", advice_files[["tusk"]])) |> dplyr::mutate(species = "tusk")
) |>
  dplyr::mutate(source = "ICES advice 2025", area = dplyr::if_else(area == "Total", "1 and 2", area))

# Check: the areas add up to the total in every year.
chk <- advice |>
  dplyr::filter(nation == "All") |>
  dplyr::group_by(species, year) |>
  dplyr::summarise(parts = sum(tonnes[area != "1 and 2"]), total = sum(tonnes[area == "1 and 2"]), .groups = "drop") |>
  dplyr::filter(abs(parts - total) > 1)
# Differences of a few tonnes are in the advice sheet itself (reported, not corrected).
if (nrow(chk)) {
  message("Advice Table 7: areas do not add up to the total in these years:")
  print(as.data.frame(chk))
}

# 3. Norwegian sales notes ------------------------------------------------------------------
sales <- purrr::map(names(stocks), function(species) {
  readRDS(here::here("data/output", species, "landings-by-area.rds")) |>
    dplyr::filter(ices_subarea %in% c("1", "2")) |>
    dplyr::mutate(area = dplyr::if_else(ices_subarea == "1", "1", ices_division)) |>
    dplyr::group_by(species, year, area) |>
    dplyr::summarise(tonnes = sum(tonnes), .groups = "drop")
}) |>
  dplyr::bind_rows()
sales <- dplyr::bind_rows(
  sales,
  sales |> dplyr::group_by(species, year) |> dplyr::summarise(tonnes = sum(tonnes), area = "1 and 2", .groups = "drop")
) |>
  dplyr::mutate(source = "Norwegian sales notes", nation = "Norway")

out <- dplyr::bind_rows(
  sag |> dplyr::mutate(nation = "All"),
  advice,
  sales
) |>
  dplyr::select(species, source, nation, area, year, tonnes) |>
  dplyr::arrange(species, source, nation, area, year)
saveRDS(out, here::here("data/output/catch-comparison.rds"))

# Comparison table, subareas 1 and 2 together ------------------------------------------------
wide <- out |>
  dplyr::filter(area == "1 and 2" | (species == "tusk" & nation == "Norway" & source == "ICES advice 2025")) |>
  dplyr::mutate(series = dplyr::case_when(
    source == "ICES SAG" ~ "sag",
    source == "ICES advice 2025" & nation == "All" ~ "advice",
    source == "ICES advice 2025" & nation == "Norway" ~ "advice_nor",
    TRUE ~ "sales_nor"
  )) |>
  dplyr::group_by(species, year, series) |>
  dplyr::summarise(tonnes = sum(tonnes), .groups = "drop") |>
  tidyr::pivot_wider(names_from = series, values_from = tonnes) |>
  dplyr::mutate(sales_vs_sag = sales_nor / sag - 1, sales_vs_advice_nor = sales_nor / advice_nor - 1)
print(as.data.frame(wide |> dplyr::filter(year >= 2005)), digits = 4)

# Figure ---------------------------------------------------------------------------------------
fig <- out |>
  dplyr::filter(year >= 2000, !(source == "ICES SAG" & area != "1 and 2")) |>
  dplyr::mutate(series = paste0(source, dplyr::if_else(nation == "Norway" & source != "Norwegian sales notes", " (Norway)", "")),
                area = factor(area, c("1 and 2", "2.a", "2.b", "1")))
p <- ggplot2::ggplot(fig, ggplot2::aes(year, tonnes / 1000, colour = series, linetype = series)) +
  ggplot2::geom_line(linewidth = 0.7) +
  ggplot2::facet_grid(area ~ species, scales = "free_y", labeller = ggplot2::labeller(area = function(a) paste("Area", a))) +
  ggplot2::scale_colour_manual(values = c("ICES SAG" = "black", "ICES advice 2025" = "#0072B2",
                                          "ICES advice 2025 (Norway)" = "#56B4E9", "Norwegian sales notes" = "#D55E00")) +
  ggplot2::scale_linetype_manual(values = c("ICES SAG" = "solid", "ICES advice 2025" = "dashed",
                                            "ICES advice 2025 (Norway)" = "dashed", "Norwegian sales notes" = "solid")) +
  ggplot2::labs(x = "Year", y = "Catch (1000 t)", colour = NULL, linetype = NULL) +
  ggplot2::theme_bw(base_size = 11) +
  ggplot2::theme(legend.position = "bottom")
dir.create(here::here("ai/review"), showWarnings = FALSE)
ggplot2::ggsave(here::here("ai/review/catch-comparison.png"), p, width = 9, height = 9, dpi = 150)
cat("CATCH COMPARISON DONE\n")
