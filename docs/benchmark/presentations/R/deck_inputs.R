# deck_inputs.R — shared inputs of the benchmark presentations (docs/benchmark/presentations/).
#
# Source from a deck's presentation.qmd after setting `index_species` ("ling" or "tusk").
# The decks hold no hand-typed results. They read
#   - config.yaml (through R/0_setup.R): model specification, thresholds, recommendation;
#   - the compiled data in data/output/<species>/ (data decks);
#   - the figures of the rendered HTML documents in docs/benchmark/, by their figure label.
# A changed model or data set therefore reaches the slides when the documents are rerun and
# the deck is rerendered. Rendering stops when a document or a figure label is missing.

if (!exists("index_species", inherits = TRUE)) stop("Set `index_species` before sourcing deck_inputs.R.")

deck_root <- here::here()
source(file.path(deck_root, "R", "0_setup.R"))
source(file.path(deck_root, "R", "plot_helpers.R"))

docs_dir <- file.path(deck_root, "docs", "benchmark")
site_url <- "https://deepwater.pages.imr.no/public/lotidae-benchmark/benchmark/"

# Rendered documents ---------------------------------------------------------------------

doc_files <- function(sp = index_species) {
  c(
    background = "background/0-stock-background.html",
    summary = sprintf("data/%s-1-summary.html", sp),
    selection = sprintf("data/%s-2-survey-selection.html", sp),
    data = sprintf("data/%s-3-data.html", sp),
    fit = sprintf("sdmtmb/fit/%s-4-fit.html", sp),
    validate = sprintf("sdmtmb/validation/%s-5-validate.html", sp),
    report = sprintf("sdmtmb/%s/%s-6-report.html", sp, sp)
  )
}

doc_titles <- c(
  background = "0 Stock background",
  summary = "1 Summary",
  selection = "2 Survey selection",
  data = "3 Data",
  fit = "4 First fit",
  validate = "5 Model selection",
  report = "6 Final model report"
)

.doc_cache <- new.env()

doc_text <- function(key) {
  if (!is.null(.doc_cache[[key]])) return(.doc_cache[[key]])
  path <- file.path(docs_dir, doc_files()[[key]])
  if (!file.exists(path)) stop("Rendered document missing: ", path, ". Render it before the deck.")
  txt <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  assign(key, txt, envir = .doc_cache)
  txt
}

# The HTML block of one figure: from its id to the start of the next figure.
doc_figure_block <- function(key, fig) {
  txt <- doc_text(key)
  start <- regexpr(sprintf('id="%s"', fig), txt, fixed = TRUE)
  if (start < 0) stop("Figure '", fig, "' not found in ", doc_files()[[key]], ". Was the label renamed?")
  rest <- substr(txt, start + 1, nchar(txt))
  nxt <- regexpr('id="fig-(?![^"]*-caption-)', rest, perl = TRUE)
  if (nxt > 0) rest <- substr(rest, 1, nxt)
  rest
}

#' Make the white background of an image transparent. By default only white connected to the
#' image edge is removed (flood fill), so white inside framed panels stays: use this for maps,
#' whose ocean may be white. `all = TRUE` removes every near-white pixel, including the panel
#' backgrounds of charts. Pixels next to the removed area get partial transparency to avoid a
#' white halo. Writes a PNG next to `path` and returns its path.
make_transparent <- function(path, all = FALSE, tol = NULL, soft = 0.15) {
  is_png <- grepl("\\.png$", path)
  tol <- tol %||% if (is_png) 0.06 else 0.12  # JPEG compression leaves off-white noise
  img <- if (is_png) png::readPNG(path) else jpeg::readJPEG(path)
  h <- dim(img)[1]
  w <- dim(img)[2]
  rgb <- img[, , 1:3, drop = FALSE]
  lightness <- pmin(rgb[, , 1], rgb[, , 2], rgb[, , 3])
  white <- lightness >= 1 - tol
  reach <- if (all) white else matrix(FALSE, h, w)
  reach[c(1, h), ] <- white[c(1, h), ]
  reach[, c(1, w)] <- reach[, c(1, w)] | white[, c(1, w)]
  # Fill along whole runs of white pixels, alternating columns and rows, until stable.
  fill_runs <- function(reach, white) {
    nr <- nrow(white)
    start <- white & rbind(TRUE, !white[-nr, , drop = FALSE])
    id <- matrix(cumsum(start), nr) * white
    hit <- unique(id[reach & white])
    matrix(id %in% hit[hit > 0], nr)
  }
  repeat {
    if (all) break
    n_old <- sum(reach)
    reach <- fill_runs(reach, white)
    reach <- t(fill_runs(t(reach), t(white)))
    if (sum(reach) == n_old) break
  }
  near <- reach
  near[-1, ] <- near[-1, ] | reach[-h, ]
  near[-h, ] <- near[-h, ] | reach[-1, ]
  near[, -1] <- near[, -1] | reach[, -w]
  near[, -w] <- near[, -w] | reach[, -1]
  alpha <- if (dim(img)[3] == 4) img[, , 4] else matrix(1, h, w)
  edge <- near & !reach
  alpha[edge] <- pmin(alpha[edge], pmax(0, (1 - lightness[edge]) / soft))
  alpha[reach] <- 0
  out <- sub("\\.(png|jpe?g)$", "-transparent.png", path)
  png::writePNG(array(c(rgb, alpha), c(h, w, 4)), out)
  out
}

#' Write the n-th image of a document figure to assets/generated/ and return its path.
#' `transparent`: "edge" removes the white background around the figure (maps), "all" also the
#' white panel backgrounds (charts); see make_transparent(). FALSE keeps the image as it is.
doc_figure <- function(key, fig, n = 1, transparent = FALSE) {
  block <- doc_figure_block(key, fig)
  m <- gregexpr('src="data:image/(png|jpeg);base64,([^"]+)"', block, perl = TRUE)
  hits <- regmatches(block, m)[[1]]
  if (length(hits) < n) stop("Figure '", fig, "' in ", doc_files()[[key]], " has ", length(hits), " image(s), not ", n, ".")
  ext <- if (grepl("data:image/png", hits[n], fixed = TRUE)) "png" else "jpg"
  b64 <- sub('^src="data:image/[a-z]+;base64,', "", sub('"$', "", hits[n]))
  dir.create("assets/generated", recursive = TRUE, showWarnings = FALSE)
  out <- sprintf("assets/generated/%s-%s-%s-%d.%s", index_species, key, sub("^fig-", "", fig), n, ext)
  writeBin(jsonlite::base64_dec(b64), out)
  if (!isFALSE(transparent)) out <- make_transparent(out, all = identical(transparent, "all"))
  out
}

#' Caption text of a document figure, without the "Figure N:" prefix.
doc_caption <- function(key, fig) {
  block <- doc_figure_block(key, fig)
  cap <- regmatches(block, regexpr("(?s)<figcaption[^>]*>.*?</figcaption>", block, perl = TRUE))
  if (!length(cap)) return("")
  cap <- gsub("<[^>]+>", "", cap)
  cap <- xml2::xml_text(xml2::read_html(paste0("<p>", cap, "</p>")))
  cap <- gsub(" ", " ", cap)
  trimws(sub("^Figure\\s*\\d+\\s*:\\s*", "", trimws(cap)))
}

#' A table of a rendered document by its Quarto label (e.g. "tbl-report-loso"), as a tibble of
#' character columns. Stops if the label is missing.
doc_table <- function(key, tbl) {
  h <- xml2::read_html(doc_text(key))
  node <- rvest::html_element(h, paste0("#", tbl))
  if (inherits(node, "xml_missing")) stop("Table '", tbl, "' not found in ", doc_files()[[key]], ". Was the label renamed?")
  out <- rvest::html_table(rvest::html_element(node, "table"), convert = FALSE)
  tibble::as_tibble(out, .name_repair = "unique")
}

#' Plain text of a rendered document (no code), cached.
#' A report table with the shape-difference column under its current name ("Trend change" in
#' reports rendered before 2026-12-08).
doc_table_shape <- function(key, tbl) {
  x <- doc_table(key, tbl)
  names(x)[names(x) == "Trend change"] <- "Shape difference"
  if (!"Shape difference" %in% names(x)) stop("No shape-difference column in ", tbl, ".")
  x
}

doc_plain <- function(key) {
  ck <- paste0(key, "_plain")
  if (!is.null(.doc_cache[[ck]])) return(.doc_cache[[ck]])
  h <- xml2::read_html(doc_text(key))
  xml2::xml_remove(rvest::html_elements(h, "script, style, pre, .sourceCode"))
  txt <- gsub("\\s+", " ", gsub("\u00a0", " ", rvest::html_text2(h)))
  assign(ck, txt, envir = .doc_cache)
  txt
}

#' Capture groups of the first match of a Perl regex in a document's text. Stops when the wording
#' has changed, so a result title never shows a stale or missing number.
doc_match <- function(key, pattern) {
  m <- regmatches(doc_plain(key), regexec(pattern, doc_plain(key), perl = TRUE))[[1]]
  if (!length(m)) stop("Pattern not found in ", doc_files()[[key]], ": ", pattern, ". Was the text reworded?")
  if (length(m) == 1) m else m[-1]
}

#' Number from a document table cell such as "1 591", "15%" or "0.424".
num <- function(x) as.numeric(gsub("[^0-9.eE+-]", "", gsub("\u2212", "-", x)))

#' Speaker-note source line for a document figure: document, version and caption.
doc_note <- function(key, fig) {
  sprintf("Source: %s (version %s). %s", doc_titles[[key]], doc_version(key), doc_caption(key, fig))
}

# Biotic database connection (read-only) and the last data year of the reference-fleet series.
open_biotic <- function() {
  source(file.path(deck_root, "R", "compile_functions.R"))
  open_biotic_db("The data-deck slides with reference-fleet data")
}
deck_last_year <- function() as.integer(cfg$LAST_YEAR %||% (as.integer(format(Sys.Date(), "%Y")) - 1L))

# Fishable-length figure from reference-fleet lengths (confidential: read from the
# Biotic database at render time on the laptop, never saved). Returns the threshold result
# and a plot of longline vs survey length distributions.
fishable_length_inputs <- function(bw = 3, base_size = 20) {
  source(file.path(deck_root, "R", "compile_functions.R"))
  source(file.path(deck_root, "R", "fishable_length.R"))
  last_year <- deck_last_year()
  con <- open_biotic()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  cl <- collect_commercial_lengths(con, cfg, gear_category = cfg$FISHABLE_GEAR %||% "Hooks", last_year = last_year)
  thr <- fishable_length_threshold(cl$length_cm, prop = cfg$FISHABLE_PROP)
  if (!identical(as.numeric(thr$threshold), as.numeric(cfg$OVER_CM)))
    warning("Fishable threshold from the data (", thr$threshold, " cm) differs from OVER_CM (", cfg$OVER_CM, " cm).")
  survey <- readRDS(file.path(deck_root, cfg$OUTPUT_DIR, "length-data.rds"))
  d <- dplyr::bind_rows(
    tibble::tibble(length_cm = cl$length_cm, w = 1, source = "Reference-fleet longlines"),
    tibble::tibble(length_cm = floor(survey$length_cm), w = survey$raising, source = "Research bottom trawls")
  )
  p <- ggplot2::ggplot(d, ggplot2::aes(length_cm, weight = w, fill = source)) +
    ggplot2::geom_density(alpha = 0.55, colour = NA, bw = bw) +
    ggplot2::geom_vline(xintercept = cfg$OVER_CM, linetype = "dashed", linewidth = 0.8) +
    ggplot2::annotate("text", x = cfg$OVER_CM, y = Inf, label = paste(cfg$OVER_CM, "cm"),
                      hjust = 1.1, vjust = 1.5, size = base_size / 3) +
    ggplot2::scale_fill_manual(values = c("#D55E00", "#0072B2"), name = NULL) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.05))) +
    ggplot2::labs(x = "Length (cm)", y = "Density of fish numbers") +
    deck_theme(base_size) +
    ggplot2::theme(legend.position = "bottom", axis.text.y = ggplot2::element_blank(),
                   axis.ticks.y = ggplot2::element_blank())
  list(threshold = thr$threshold, mode = thr$mode, n = nrow(cl), years = range(cl$year),
       share_above = mean(cl$length_cm >= cfg$OVER_CM),
       survey_share_above = stats::weighted.mean(floor(survey$length_cm) >= cfg$OVER_CM, survey$raising, na.rm = TRUE),
       plot = p)
}

deck_theme <- function(base_size = 20) {
  ggplot2::theme_classic(base_size = base_size) +
    ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "transparent", colour = NA),
      panel.background = ggplot2::element_rect(fill = "transparent", colour = NA),
      legend.background = ggplot2::element_rect(fill = "transparent", colour = NA),
      legend.key = ggplot2::element_rect(fill = "transparent", colour = NA),
      strip.background = ggplot2::element_blank()
    )
}

#' Version date printed in a document's title block.
doc_version <- function(key) {
  txt <- doc_text(key)
  sub('.*?<p class="date">([^<]+)</p>.*', "\\1", substr(txt, regexpr('<p class="date">', txt), regexpr('<p class="date">', txt) + 60))
}

doc_link <- function(key) {
  sprintf("[%s](%s%s)", doc_titles[[key]], site_url, doc_files()[[key]])
}

# Number formatting ------------------------------------------------------------------------

n_fmt <- function(x) format(x, big.mark = " ", scientific = FALSE, trim = TRUE)
pct <- function(x, acc = 1) scales::percent(x, accuracy = acc)

# Model specification in words (from config.yaml FINAL_MODEL) ------------------------------

family_label <- function(family = cfg$FINAL_MODEL$FAMILY) {
  base <- sub("^delta_", "", sub("_poisson_link$", "", family))
  lab <- c(gamma = "delta-gamma", lognormal = "delta-lognormal", tweedie = "Tweedie")[[base]]
  if (grepl("_poisson_link$", family)) paste(lab, "with Poisson link") else lab
}

term_label <- function(term) {
  dplyr::case_when(
    grepl("depth", term) ~ "depth",
    grepl("month", term) ~ "month",
    term == "fgear" ~ "trawl model",
    grepl("gear", term) ~ "gear",
    grepl("survey|cruise", term) ~ "survey",
    grepl("temp", term) ~ "temperature",
    TRUE ~ term
  )
}

model_terms <- function(spec = cfg$FINAL_MODEL) unique(term_label(unlist(spec$TERMS)))

# "depth", "depth and gear", "depth, gear and month"
and_list <- function(x) {
  if (length(x) <= 1) return(paste(x, collapse = ""))
  paste(paste(x[-length(x)], collapse = ", "), "and", x[length(x)])
}

spatiotemporal_label <- function(st = cfg$FINAL_MODEL$SPATIOTEMPORAL) {
  st <- unique(tolower(unlist(st)))
  lab <- c(iid = "independent (IID) between years", rw = "random walk between years",
           ar1 = "AR1 between years", off = "none")
  paste(lab[st], collapse = " / ")
}

month_label <- function(m = cfg$REFERENCE_MONTH) month.name[as.integer(m)]

# Data decks: compiled data ---------------------------------------------------------------

load_compiled <- function() {
  path <- file.path(deck_root, cfg$OUTPUT_DIR, "compiled-data.rds")
  if (!file.exists(path)) stop("Compiled data missing: ", path, ". Render the survey-selection document first.")
  list(
    dt = readRDS(path),
    meta = readRDS(file.path(deck_root, cfg$OUTPUT_DIR, "compile-metadata.rds")),
    lengths = readRDS(file.path(deck_root, cfg$OUTPUT_DIR, "length-data.rds"))
  )
}

# Landings by ICES area (docs/benchmark/presentations/R/landings_by_area.R) ----------------

landing_areas <- function() {
  stock_lab <- paste0("Stock area (", paste(unlist(cfg$STOCK_SUBAREAS), collapse = "–"), ")")
  c(stats::setNames("#0072B2", stock_lab),
    "North Sea (4)" = "#E69F00",
    "West of Scotland (6)" = "#CC79A7",
    "Faroes and Iceland (5)" = "#009E73",
    "Other areas" = "#BBBBBB")
}

# Main areas without a polygon (no ICES area) go to Other areas with the small subareas.
load_landings <- function() {
  path <- file.path(deck_root, cfg$OUTPUT_DIR, "landings-by-area.rds")
  if (!file.exists(path)) stop("Landings missing: ", path, ". Run docs/benchmark/presentations/R/landings_by_area.R ", index_species, " on the IMR intranet.")
  if (anyDuplicated(readRDS(path)[c("year", "main_area")]))
    stop("Duplicated main areas in ", path, ": rerun landings_by_area.R to repair the file.")
  labs <- names(landing_areas())
  readRDS(path) |>
    dplyr::mutate(area = dplyr::case_when(
      ices_subarea %in% unlist(cfg$STOCK_SUBAREAS) ~ labs[1],
      ices_subarea == "4" ~ "North Sea (4)",
      ices_subarea == "6" ~ "West of Scotland (6)",
      ices_subarea == "5" ~ "Faroes and Iceland (5)",
      TRUE ~ "Other areas"
    ))
}

# Areas with less than `min_t` tonnes over all years are left out of the figure (and named in
# the speaker notes): the FDIR main areas without a polygon add a few kilograms at most.
plot_landings_by_area <- function(land, base_size = 20, min_t = 1) {
  cols <- landing_areas()
  d <- land |>
    dplyr::summarise(tonnes = sum(tonnes), .by = c(year, area)) |>
    dplyr::filter(area %in% names(which(tapply(tonnes, area, sum) >= min_t))) |>
    dplyr::mutate(area = factor(area, levels = rev(names(cols))))
  ggplot2::ggplot(d, ggplot2::aes(year, tonnes / 1000, fill = area)) +
    ggplot2::geom_col(width = 0.85) +
    ggplot2::scale_fill_manual(values = cols, breaks = names(cols), drop = TRUE, name = NULL) +
    ggplot2::scale_x_continuous(breaks = scales::breaks_pretty(), labels = scales::label_number(accuracy = 1, big.mark = "")) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.05))) +
    ggplot2::labs(x = "Year", y = "Norwegian landings (kt)") +
    deck_theme(base_size) +
    ggplot2::theme(legend.position = "right")
}

# ICES advice history (advice sheet table "History of the advice, catch, and management") -----
# Read from the ICES advice PDF in data/source/ICES_advice/ by column position: the catch
# corresponding to the advice, the Norwegian TAC and the ICES catch. Prior to 2007 the advice
# covered the whole Northeast Atlantic, so those years have no value.
advice_history <- function(pdf = file.path(deck_root, "data/source/ICES_advice", paste0(cfg$STOCK_CODE, "_advice_2025.pdf")),
                           pages = 3:4,
                           tac_x = if (index_species == "tusk") c(440, 510) else c(335, 400)) {
  if (!file.exists(pdf)) stop("ICES advice sheet missing: ", pdf, " (download from the advice DOI).")
  band <- function(r, lo, hi) {
    v <- r$text[r$x >= lo & r$x < hi & grepl("^[0-9]+$", r$text)]
    if (!length(v)) NA_real_ else as.numeric(paste(v, collapse = ""))
  }
  out <- lapply(pdftools::pdf_data(pdf)[pages], function(d) {
    yrs <- d[d$x < 80 & grepl("^(19|20)[0-9]{2}$", d$text), ]
    do.call(rbind, lapply(seq_len(nrow(yrs)), function(i) {
      r <- d[abs(d$y - yrs$y[i]) <= 2, ]
      data.frame(year = as.integer(yrs$text[i]), advice_t = band(r, 280, 335),
                 tac_norway_t = band(r, tac_x[1], tac_x[2]), ices_catch_t = band(r, 510, 570))
    }))
  })
  x <- do.call(rbind, out)
  x <- x[!duplicated(x$year), ]
  if (!any(!is.na(x$advice_t)) || !any(!is.na(x$ices_catch_t)))
    stop("Could not read the advice history table from ", pdf, "; the layout may have changed.")
  x
}

plot_advice_history <- function(adv, base_size = 20) {
  ggplot2::ggplot(adv, ggplot2::aes(year)) +
    ggplot2::geom_col(ggplot2::aes(y = ices_catch_t / 1000, fill = "ICES catch"), width = 0.8, na.rm = TRUE) +
    ggplot2::geom_step(ggplot2::aes(y = advice_t / 1000, colour = "ICES advice"), direction = "mid",
                       linewidth = 1.3, na.rm = TRUE) +
    ggplot2::scale_fill_manual(values = c("ICES catch" = "#9FC5DA"), name = NULL) +
    ggplot2::scale_colour_manual(values = c("ICES advice" = "#D55E00"), name = NULL) +
    ggplot2::scale_x_continuous(breaks = scales::breaks_pretty(), labels = scales::label_number(accuracy = 1, big.mark = "")) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.05))) +
    ggplot2::labs(x = "Year", y = paste(cfg$SPECIES_NAME, "1–2 (kt)")) +
    deck_theme(base_size) +
    ggplot2::theme(legend.position = "bottom")
}

# Depth of the survey and longline catches ---------------------------------------------------
# Reference-fleet longline sets with the species in the stock area are read from the Biotic
# database at render time (confidential: only depth distributions and summaries leave this
# function, nothing is saved). Survey hauls come from the compiled data `dt`.
wquant <- function(x, w, p) {
  k <- !is.na(x) & !is.na(w) & w > 0
  x <- x[k]
  w <- w[k]
  o <- order(x)
  cw <- cumsum(w[o]) / sum(w)
  x[o][which(cw >= p)[1]]
}

depth_comparison_inputs <- function(dt, split_m = 200, base_size = 20, gear_category = "Hooks") {
  source(file.path(deck_root, "R", "compile_functions.R"))
  con <- open_biotic()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  ll <- dplyr::tbl(con, "stnall") |>
    dplyr::filter(commonname %in% !!cfg$FILTER_SP, gearcategory == !!gear_category,
                  substr(missiontypename, 1, 6) == "Refera",
                  startyear >= !!cfg$FIRST_YEAR, startyear <= !!deck_last_year()) |>
    area_filter_lazy(cfg) |>
    dplyr::select(year = startyear, icesarea, depth = bottomdepthstart, catch = catchweight) |>
    dplyr::collect() |>
    dplyr::filter(in_stock_area(dplyr::pick(dplyr::everything()), cfg), !is.na(depth), !is.na(catch), catch > 0)
  sv <- dplyr::filter(dt, !is.na(depth))
  curves <- dplyr::bind_rows(
    tibble::tibble(depth = sv$depth, w = 1, what = "Survey hauls"),
    tibble::tibble(depth = sv$depth, w = sv$biomass, what = paste("Survey", tolower(cfg$SPECIES_NAME), "catch")),
    tibble::tibble(depth = ll$depth, w = ll$catch, what = paste("Longline", tolower(cfg$SPECIES_NAME), "catch"))
  ) |>
    dplyr::filter(w > 0) |>
    dplyr::mutate(what = factor(what, levels = c("Survey hauls", paste(c("Survey", "Longline"), tolower(cfg$SPECIES_NAME), "catch"))))
  xmax <- stats::quantile(c(sv$depth, ll$depth), 0.99, na.rm = TRUE)
  p_a <- ggplot2::ggplot(curves, ggplot2::aes(depth, weight = w / ave(w, what, FUN = sum),
                                              colour = what, fill = what, linetype = what)) +
    ggplot2::geom_density(alpha = 0.25, bw = 20, linewidth = 1) +
    ggplot2::scale_colour_manual(values = c("grey45", "#0072B2", "#D55E00"), name = NULL) +
    ggplot2::scale_fill_manual(values = c(NA, "#0072B2", "#D55E00"), name = NULL) +
    ggplot2::scale_linetype_manual(values = c("dashed", "solid", "solid"), name = NULL) +
    ggplot2::coord_cartesian(xlim = c(0, xmax)) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.05))) +
    ggplot2::labs(x = NULL, y = "Density") +
    deck_theme(base_size) +
    ggplot2::theme(legend.position = "top", axis.text.y = ggplot2::element_blank(),
                   axis.ticks.y = ggplot2::element_blank())
  enc <- sv |>
    dplyr::mutate(bin = floor(depth / 50) * 50 + 25) |>
    dplyr::summarise(pos = mean(biomass > 0), hauls = dplyr::n(), .by = bin) |>
    dplyr::filter(hauls >= 20)
  p_b <- ggplot2::ggplot(enc, ggplot2::aes(bin, 100 * pos)) +
    ggplot2::geom_col(width = 45, fill = "#0072B2", alpha = 0.8) +
    ggplot2::coord_cartesian(xlim = c(0, xmax)) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.05))) +
    ggplot2::labs(x = "Bottom depth (m)", y = paste0("Survey hauls\nwith ", tolower(cfg$SPECIES_NAME), " (%)")) +
    deck_theme(base_size)
  enc_by <- function(d) c(shallow = mean(d$biomass[d$depth <= split_m] > 0), deep = mean(d$biomass[d$depth > split_m] > 0))
  list(
    plot = cowplot::plot_grid(p_a, p_b, ncol = 1, align = "v", axis = "lr", rel_heights = c(3, 2)),
    n_sets = nrow(ll), years = range(ll$year), split_m = split_m,
    med_survey = wquant(sv$depth, sv$biomass, 0.5),
    med_survey_fishable = wquant(sv$depth, sv$biomass_fishable, 0.5),
    med_longline = wquant(ll$depth, ll$catch, 0.5),
    q90_longline = wquant(ll$depth, ll$catch, 0.9),
    med_hauls = stats::median(sv$depth),
    enc = enc_by(sv),
    enc_coastal = enc_by(dplyr::filter(sv, cruiseseries == "CoastalS"))
  )
}

# Genetic groups of common ling in two studies ---------------------------------------------------
# McGill et al. (2023, ICES JMS 80: 1079-1086): sites, groups and sample sizes from their Table 1
# (common ling only), FST from Table 2. Blanco Gonzalez et al. (2015, ICES JMS 72: 635-641): sites
# and sample sizes from their Table 1 (temporal replicates pooled), groups from their PCA and
# BARRIER analysis (west: Rockall, Iceland; east: Faroes, Bergen, Storegga, Vesterålen).
genetic_sites <- function(species = index_species) {
  if (species == "tusk") return(genetic_sites_tusk())
  mcgill <- tibble::tribble(
    ~code, ~location, ~group, ~lat, ~lon, ~n,
    "BB", "Bay of Biscay", "Atlantic", 44, -3, 2,
    "RA", "Rockall", "Atlantic", 58.08, -13.35, 8,
    "RA", "Rockall", "Atlantic", 57.79, -13.44, 6,
    "BE", "Bergen", "Norway", 60.39, 5.16, 8,
    "BO", "Bømlafjorden", "Norway", 60.06, 5.45, 10,
    "HA", "Hardangerfjord", "Norway", 60.38, 6.28, 10,
    "IB", "Indre Boknafjord", "Norway", 59.28, 5.85, 1,
    "NY", "Nygrunnen", "Norway", 69.18, 14.5, 10,
    "RYF", "Ryfylke", "Norway", 59.13, 5.73, 2,
    "RYV", "Ryvingen", "Norway", 57.88, 7.21, 10,
    "SO", "Sørfjorden", "Norway", 60.43, 5.51, 6,
    "TF", "Tromsøflaket", "Norway", 69.02, 13.44, 10
  ) |>
    dplyr::mutate(study = "McGill et al. 2023 (SNPs)")
  blanco <- tibble::tribble(
    ~code, ~location, ~group, ~lat, ~lon, ~n,
    "BE", "Bergen", "Norway", 60.23, 5.19, 63,
    "FI", "Faroes", "Norway", 61.03, -5.37, 88,
    "IS", "Iceland", "Atlantic", 63.12, -20.05, 84,
    "RA", "Rockall", "Atlantic", 58.20, -13.65, 51,
    "RA", "Rockall", "Atlantic", 58.11, -13.49, 84,
    "SE", "Storegga", "Norway", 64.09, 5.49, 89,
    "VA", "Vesterålen", "Norway", 69.20, 13.72, 92,
    "VA", "Vesterålen", "Norway", 69.02, 13.44, 96
  ) |>
    dplyr::mutate(study = "Blanco Gonzalez et al. 2015 (microsatellites)")
  dplyr::bind_rows(mcgill, blanco) |>
    dplyr::summarise(lat = mean(lat), lon = mean(lon), n = sum(n), .by = c(study, code, location, group)) |>
    dplyr::mutate(
      group = factor(group, levels = c("Atlantic", "Norway"), labels = c("Western (Atlantic)", "Eastern (Norway, Faroes)")),
      study = factor(study, levels = c("McGill et al. 2023 (SNPs)", "Blanco Gonzalez et al. 2015 (microsatellites)")),
      fjord_cluster = study == levels(study)[1] & code %in% c("BE", "SO"),
      # One label per place (sites sampled by both studies are labelled once); the small fjord
      # sites around Bergen and Nygrunnen next to Tromsøflaket are left unlabelled.
      label = dplyr::if_else(duplicated(location) | code %in% c("BO", "HA", "IB", "RYF", "SO", "NY"),
                             NA_character_, location)
    )
}

#' Tusk sampling sites of Knutsen et al. (2009, Mol. Ecol. 18: 3151-3162, Table 1; mean of the
#' sublocalities). Grouping from their pairwise FST and BARRIER analysis: Canada, the Mid-Atlantic
#' Ridge and Rockall were the most differentiated; the sites across the Nordic seas were homogeneous.
genetic_sites_tusk <- function() {
  tibble::tribble(
    ~code, ~location, ~group, ~lat, ~lon, ~n,
    "MAR", "Mid-Atlantic Ridge", "Distinct", 52.84, -33.33, 100,
    "RA", "Rockall", "Distinct", 56.0, -17.0, 84,
    "CA", "Canada (Brown's Bank)", "Distinct", 42.98, -66.14, 99,
    "FI", "Faroes", "Nordic", 61.13, -5.28, 98,
    "SE", "Storegga", "Nordic", 64.19, 5.56, 99,
    "TF", "Tromsøflaket", "Nordic", 71.30, 16.73, 95,
    "IS", "Iceland", "Nordic", 63.49, -19.71, 97,
    "GR", "East Greenland", "Nordic", 63.78, -37.0, 92
  ) |>
    dplyr::mutate(
      study = factor("Knutsen et al. 2009 (microsatellites)"),
      group = factor(group, levels = c("Distinct", "Nordic"),
                     labels = c("Differentiated (Rockall, ridge, Canada)", "Homogeneous (Nordic seas)")),
      fjord_cluster = FALSE,
      label = location
    )
}

#' Map of the genetic sampling sites by genetic group, with the stock area.
plot_genetics_map <- function(base_size = 24, species = index_species) {
  sites <- genetic_sites(species)
  cols <- stats::setNames(c("#D55E00", "#0072B2"), levels(sites$group))
  lims <- if (species == "tusk") c(-68, 22, 40, 73) else c(-25, 25, 42, 72)
  studies <- levels(sites$study)
  # The stock-area polygon reaches 81° N and 68° E; crop it to the map so it does not
  # widen the map limits.
  s2 <- sf::sf_use_s2(FALSE)
  on.exit(sf::sf_use_s2(s2))
  stock <- suppressWarnings(sf::st_crop(sf::st_transform(read_stock_area(cfg), 4326),
                                        xmin = lims[1], xmax = lims[2], ymin = lims[3], ymax = lims[4]))
  ggOceanMaps::basemap(limits = lims, rotate = species != "tusk", crs = if (species == "tusk") 3035 else NULL, bathymetry = TRUE, bathy.style = "rcb",
                       bathy.alpha = 0.35, land.col = "grey85", land.border.col = "grey60",
                       legends = FALSE, base_size = base_size) +
    ggplot2::geom_sf(data = stock, fill = NA, colour = "#0072B2", linewidth = 0.7) +
    ggnewscale::new_scale_fill() +   # the bathymetry raster already uses the fill scale
    ggspatial::geom_spatial_point(data = dplyr::filter(sites, fjord_cluster),
                                  ggplot2::aes(lon, lat), shape = 21, size = 9, stroke = 1.4,
                                  colour = "black", fill = NA, crs = 4326) +
    ggspatial::geom_spatial_point(data = sites, ggplot2::aes(lon, lat, fill = group, shape = study),
                                  size = 5, colour = "black", alpha = 0.9, crs = 4326) +
    ggspatial::geom_spatial_label_repel(data = dplyr::filter(sites, !is.na(label)),
                                        ggplot2::aes(lon, lat, label = label),
                                        size = base_size / 3.6, crs = 4326, box.padding = 0.6,
                                        min.segment.length = 0, max.overlaps = Inf, seed = 1,
                                        label.size = 0.1, fill = grDevices::adjustcolor("white", 0.8)) +
    ggplot2::scale_fill_manual(values = cols, name = "Genetic group") +
    ggplot2::scale_shape_manual(values = c(21, 24)[seq_along(studies)], name = "Study",
                                labels = sub(" \\(", "\n(", studies)) +
    ggplot2::guides(fill = ggplot2::guide_legend(override.aes = list(shape = 21, size = 5), order = 1),
                    shape = ggplot2::guide_legend(override.aes = list(fill = "grey60", size = 5), order = 2)) +
    ggplot2::theme(axis.title = ggplot2::element_blank(), legend.position = "right",
                   legend.key.spacing.y = ggplot2::unit(0.4, "cm"),
                   legend.background = ggplot2::element_rect(fill = "transparent", colour = NA),
                   legend.key = ggplot2::element_rect(fill = "transparent", colour = NA),
                   plot.background = ggplot2::element_rect(fill = "transparent", colour = NA))
}

# Total biomass density in all hauls (as the data document's density map, total only) ---------
plot_density_total <- function(dt, base_size = 18) {
  d <- dplyr::mutate(dt, density = rho_biomass)
  ggOceanMaps::basemap(data = d, legends = FALSE, base_size = base_size, rotate = TRUE,
                       expand.factor = 1, land.col = "grey85", land.border.col = "grey60") +
    ggspatial::geom_spatial_point(data = dplyr::filter(d, density == 0),
                                  ggplot2::aes(longitudestart, latitudestart), shape = 3, size = 0.4,
                                  colour = "grey50", alpha = 0.4, crs = 4326) +
    ggspatial::geom_spatial_point(data = dplyr::arrange(dplyr::filter(d, density > 0), density),
                                  ggplot2::aes(longitudestart, latitudestart, size = density, colour = density),
                                  alpha = 0.8, crs = 4326) +
    ggplot2::scale_colour_viridis_c(trans = "log10", option = "plasma", direction = -1,
                                    labels = scales::label_number(drop0trailing = TRUE, big.mark = " "),
                                    name = "Density\n(kg/nmi²)") +
    ggplot2::scale_size_area(max_size = 6, guide = "none") +
    ggplot2::theme(axis.title = ggplot2::element_blank(), axis.text = ggplot2::element_blank(),
                   axis.ticks = ggplot2::element_blank(), legend.position = "right",
                   legend.key.height = ggplot2::unit(1.6, "cm"),
                   legend.background = ggplot2::element_rect(fill = "transparent", colour = NA))
}
