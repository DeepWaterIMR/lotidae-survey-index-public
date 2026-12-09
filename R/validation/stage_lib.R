# Model-selection stages run as separate server processes, one per candidate, so that a crash
# loses one candidate and a rerun resumes from the cache. Each stage has two phases: every
# candidate is fitted to the full data (AIC, sanity, index), then a shortlist is
# cross-validated with the saved space-time block folds. `assemble_stage()` combines the cached
# results, applies the stage's decision rule and writes `stage-<stage>.rds`, which the next
# stage and the validate document read. Decisions so far live in `decisions.rds`.
#
#   Rscript R/validation/run_candidate.R <species> <stage> <candidate> <fit|cv> [n_workers]
#   Rscript R/validation/assemble_stage.R <species> <stage> <fit|final>
#   R/validation/run_species.sh <species>      # drives all stages with retries

cv_top_n <- 3

stage_setup <- function(species) {
  index_species <<- species
  source(here::here("R", "0_setup.R"), local = globalenv())
  source(here::here("R", "report_helpers.R"), local = globalenv())
  suppressPackageStartupMessages(library(sdmTMBexperiments))
  dt <- load_model_data(cfg, out_dir, dt_crs)
  # Block-size sensitivity (R/validation/run_block_sensitivity.sh): SELECTION_DIR names a separate
  # selection folder and CV_BLOCK_KM overrides the block size of its folds.
  sel_dir <- file.path(out_dir, Sys.getenv("SELECTION_DIR", "selection"))
  dir.create(sel_dir, recursive = TRUE, showWarnings = FALSE)  # a clean rerun starts without it
  terms <- model_terms(cfg, has_multiple_gears = dplyr::n_distinct(dt$geartype) > 1, data = dt)
  grid <- readRDS(file.path(out_dir, "prediction-grid.rds"))
  grid$fyear <- factor(grid$year, levels = levels(dt$fyear))
  # The current reference survey, tow distance and catchability levels, also for a saved grid
  # built before they were set (the tusk grid predicted for WinterS until 2026-12-07).
  grid <- add_reference_levels(grid, dt, cfg)
  block_env <- as.numeric(Sys.getenv("CV_BLOCK_KM", "NA"))
  if (!is.na(block_env)) cfg$CV_BLOCK_KM <- block_env
  folds <- load_cv_folds(dt, cfg, out_dir, sel_dir)
  if (!is.na(block_env) && !identical(as.numeric(attr(folds, "block_km")), block_env)) {
    stop("Saved folds in ", sel_dir, " use ", attr(folds, "block_km"), " km blocks, not ", block_env)
  }
  # Smoke test: SMOKE=1 fits a small subset with a coarse mesh into a temporary cache.
  if (nzchar(Sys.getenv("SMOKE"))) {
    set.seed(1)
    keep <- sort(sample(nrow(dt), 2500))
    dt <- droplevels(dt[keep, ]); dt$fyear <- factor(dt$year)
    folds <- folds[keep]
    sel_dir <- file.path(tempdir(), "smoke")
    dir.create(sel_dir, showWarnings = FALSE)
    grid <- grid[grid$year %in% dt$year, ]
    grid$fyear <- factor(grid$year, levels = levels(dt$fyear))
  }
  list(cfg = cfg, dt = dt, sel_dir = sel_dir, terms = terms, grid = grid, folds = folds,
       extra_time = setdiff(seq(min(dt$year), max(dt$year)), unique(dt$year)))
}

# The specification carried between stages. Stage 1 (mesh) writes the first decisions.rds
# (assemble_mesh()); without it the base specification uses the config mesh.
read_decisions <- function(s) {
  f <- file.path(s$sel_dir, "decisions.rds")
  if (file.exists(f)) return(readRDS(f))
  # MESH_ASSUMED_KM: stages 2-5 run alongside the mesh stage with this mesh (the driver checks
  # the mesh decision afterwards and flags a rerun if it differs).
  assumed <- as.numeric(Sys.getenv("MESH_ASSUMED_KM", "NA"))
  list(mesh_km = if (nzchar(Sys.getenv("SMOKE"))) 150 else if (!is.na(assumed)) assumed else as.numeric(s$cfg$MESH_CUTOFF_KM),
       terms = s$terms, positive_terms = NULL, year = TRUE,
       spatial = "on", spatiotemporal = "iid", anisotropy = FALSE, barrier = FALSE,
       family = s$cfg$FAMILY)
}

mesh_ladder <- function(cfg) paste(as.numeric(unlist(cfg$MESH_LADDER_KM %||% c(15, 20, 30, 40, 50))), "km")

# Stage 1 decision, as stated in the validate document: the reference is the best cutoff by
# ELPD among those that pass every sanity() check; the selected cutoff is the coarsest (fastest)
# one that passes sanity() and whose index is within `tol` of the reference index (terminal
# year, mean of the last `window` years, MARD; level included), with every cutoff between it
# and the reference within `tol` too. Writes the base specification with this mesh to
# decisions.rds.
assemble_mesh <- function(species, tol = 0.05, window = 5) {
  s <- stage_setup(species)
  nm <- mesh_ladder(s$cfg)
  st <- read_stage(s, "mesh", nm, with_cv = TRUE)
  cvp <- cv_paired(list(cv = st$cv), group = cv_groups(s$dt, attr(s$folds, "block_km")))
  sane <- st$table$model[st$table$converged & st$table$pdHess & st$table$sanity]
  ref <- with(cvp[cvp$model %in% sane, ], model[which.max(elpd)])
  idx <- dplyr::bind_rows(lapply(nm, function(m) if (!is.null(st$index[[m]])) dplyr::mutate(st$index[[m]], model = m)))
  last <- max(idx$year)
  stab <- idx |>
    dplyr::inner_join(dplyr::filter(idx, model == ref) |> dplyr::select(year, ref_est = est), by = "year") |>
    dplyr::mutate(r = est / ref_est - 1) |>
    dplyr::group_by(model) |>
    dplyr::summarise(terminal = r[year == last], rho = mean(r[year > last - window]),
                     mard = mean(abs(r)), .groups = "drop") |>
    dplyr::mutate(km = as.numeric(sub(" km", "", model)),
                  stable = abs(terminal) <= tol & abs(rho) <= tol & mard <= tol) |>
    dplyr::arrange(km)
  ref_km <- stab$km[stab$model == ref]
  stab$equivalent <- vapply(stab$km, function(k) {
    all(stab$stable[stab$km >= min(k, ref_km) & stab$km <= max(k, ref_km)])
  }, logical(1))
  ok <- stab$model[stab$equivalent & stab$model %in% sane]
  pick <- if (length(ok)) ok[which.max(stab$km[match(ok, stab$model)])] else ref
  # With an assumed mesh the later stages own decisions.rds; the mesh result is only recorded.
  if (is.na(as.numeric(Sys.getenv("MESH_ASSUMED_KM", "NA")))) {
    d <- read_decisions(s)
    d$mesh_km <- as.numeric(sub(" km", "", pick))
    saveRDS(d, file.path(s$sel_dir, "decisions.rds"))
  }
  res <- list(stage = "mesh", table = st$table, cv = cvp, index = st$index, stability = stab,
              best_cv = cvp$model[which.max(cvp$elpd)], reference = ref, carried = pick,
              decided = Sys.time())
  saveRDS(res, stage_status_file(s, "mesh"))
  message("Stage mesh: reference '", ref, "', carried '", pick, "'")
  invisible(res)
}

make_family <- function(x) {
  switch(x,
         delta_lognormal = sdmTMB::delta_lognormal(),
         delta_gamma = sdmTMB::delta_gamma(),
         delta_lognormal_poisson = sdmTMB::delta_lognormal(type = "poisson-link"),
         delta_gamma_poisson = sdmTMB::delta_gamma(type = "poisson-link"),
         tweedie = sdmTMB::tweedie(),
         stop("Unknown family ", x))
}

spec_formula <- function(d) {
  rhs <- function(terms) paste(c("0", if (d$year) "fyear", terms), collapse = " + ")
  f1 <- stats::as.formula(paste("value ~", rhs(d$terms)))
  if (is.null(d$positive_terms)) return(f1)
  list(f1, stats::as.formula(paste("value ~", rhs(d$positive_terms))))
}

# IID spatiotemporal fields (in at least one component) with a year factor: the SPiCT structure.
is_iid_year <- function(x) {
  st <- unlist(x$spatiotemporal)
  isTRUE(x$year) && all(st %in% c("iid", "off")) && any(st == "iid")
}

# Number of random fields switched on, used to prefer the simpler of two equally good structures.
n_fields <- function(d) {
  per <- function(x) if (is.list(x)) unlist(x) else rep(x, 2)
  sum(per(d$spatial) != "off") + sum(per(d$spatiotemporal) != "off")
}

stage_candidates <- function(stage, s, d) {
  upd <- function(...) utils::modifyList(d, list(...))
  cands <- switch(stage,
    fields = list(
      "IID, spatial on (base)" = upd(spatial = "on", spatiotemporal = "iid"),
      "IID, no spatial field" = upd(spatial = "off", spatiotemporal = "iid"),
      "IID in encounter only" = upd(spatial = "on", spatiotemporal = list("iid", "off")),
      "IID in positive only" = upd(spatial = "on", spatiotemporal = list("off", "iid")),
      "IID, spatial field in encounter only" = upd(spatial = list("on", "off"), spatiotemporal = "iid"),
      "No spatiotemporal field" = upd(spatial = "on", spatiotemporal = "off"),
      "AR1 + year" = upd(spatial = "on", spatiotemporal = "ar1"),
      "AR1, no year" = upd(year = FALSE, spatial = "on", spatiotemporal = "ar1"),
      "AR1, no year, no spatial field" = upd(year = FALSE, spatial = "off", spatiotemporal = "ar1"),
      "RW, no year, no spatial field" = upd(year = FALSE, spatial = "off", spatiotemporal = "rw")
    ),
    geometry = list(
      "Isotropic" = d,
      "Anisotropic" = upd(anisotropy = TRUE),
      "Barrier mesh" = upd(barrier = TRUE)
    ),
    fixed = {
      # Full model (decision 2026-12-07): year, cruise series, month, tow distance and depth, then
      # each term dropped in turn. Gear type is nested in the cruise series (Cramér's V 0.94 for
      # ling, 0.96 for tusk; both gear types only in "Other"), so the full model has the cruise
      # series and gear type or trawl model replaces it as an alternative. Tow distance is a
      # smooth on top of the swept area (an offset in the report), predicted for the median tow.
      # The names differ from those of the earlier "All terms" design, so no cached fit of the
      # old candidates is reused.
      is_month <- grepl("^fmonth$|^s\\(month", d$terms)
      is_gear <- d$terms %in% c("geartype", "fgear")
      several_series <- dplyr::n_distinct(s$dt$fsurvey) > 1
      month_t <- if (any(is_month)) d$terms[is_month] else smooth_term("month", s$dt)
      dist_t <- smooth_term("distance", s$dt)
      full <- unique(c(if (several_series) "fsurvey" else d$terms[is_gear], month_t, dist_t,
                       d$terms[!is_month & !is_gear]))
      swap <- function(from, to) upd(terms = unlist(lapply(full, function(t) if (t %in% from) to else t)))
      # The full model is the starting point (decision 2026-12-09): the incoming fixed effects
      # are not a candidate, only the incoming random fields, geometry, family and mesh are kept.
      out <- list("Full model" = upd(terms = full))
      for (t in full) out[[paste("Full model, drop", t)]] <- upd(terms = setdiff(full, t))
      if (several_series) {
        if (dplyr::n_distinct(s$dt$geartype) > 1) out[["Full model, gear type instead of cruise series"]] <- swap("fsurvey", "geartype")
        if (dplyr::n_distinct(s$dt$fgear) > 2) out[["Full model, gear model instead of cruise series"]] <- swap("fsurvey", "fgear")
      }
      out[[if (identical(month_t, "fmonth")) "Full model, month as a smooth" else "Full model, month as a factor"]] <-
        swap(month_t, if (identical(month_t, "fmonth")) smooth_term("month", s$dt) else "fmonth")
      # The simpler form of the distance effect: a power of tow distance (linear in log distance).
      out[["Full model, linear log distance"]] <- swap(dist_t, "log(distance)")
      dep <- grep("^s\\(depth", full, value = TRUE)
      if (length(dep)) {
        # sdmTMB needs the same formula in both delta components when it has smooths, so the
        # simpler depth form is tried in both: a quadratic in depth (100 m units).
        out[["Full model, quadratic depth"]] <- upd(terms = c(setdiff(full, dep), "I(depth / 100)", "I((depth / 100)^2)"))
      }
      out
    },
    family = {
      fams <- c("Delta-lognormal" = "delta_lognormal", "Delta-gamma" = "delta_gamma",
                "Delta-lognormal, Poisson link" = "delta_lognormal_poisson",
                "Delta-gamma, Poisson link" = "delta_gamma_poisson", "Tweedie" = "tweedie")
      # The incoming family first: it is the reference of the decision rule.
      fams <- fams[order(fams != d$family)]
      out <- lapply(fams, function(f) upd(family = f, offset = NULL))
      # Poisson-link families also with the catch as response and the log swept area as an
      # offset, which then enters the encounter probability too (a logit-link delta family is the
      # same model either way). Their log-likelihoods are put on the density scale with the
      # Jacobian (read_stage()), so ELPD and AIC compare with the density candidates.
      pl <- fams[grepl("_poisson$", fams)]
      c(out, stats::setNames(lapply(pl, function(f) upd(family = f, offset = TRUE)),
                             paste0(names(pl), ", catch + offset")))
    },
    stop("Unknown stage ", stage)
  )
  # Every component needs a year factor or a spatiotemporal field (check_temporal_terms()).
  ok <- vapply(cands, function(x) check_temporal_terms(spec_formula(x), x$spatiotemporal, stop_on_fail = FALSE), logical(1))
  if (!all(ok)) message("Left out (a component without a temporal term): ", paste(names(cands)[!ok], collapse = ", "))
  cands[ok]
}

build_mesh <- function(s, d) {
  m <- sdmTMB::make_mesh(s$dt, xy_cols = c("X", "Y"), cutoff = d$mesh_km)
  if (isTRUE(d$barrier)) {
    m <- sdmTMBextra::add_barrier_mesh(m, barrier_land(s), proj_scaling = 1000)
  }
  m
}

# Land polygon for the barrier mesh, cached in the selection folder: ggOceanMaps may download
# shapefiles, which compute nodes without internet cannot, so the cache is made on the server.
barrier_land <- function(s) {
  f <- file.path(s$sel_dir, "barrier-land.rds")
  if (file.exists(f)) return(readRDS(f))
  land <- ggOceanMaps::basemap_data(data = s$dt, crs = dt_crs)$shapefiles$land
  land <- sf::st_transform(land, dt_crs)
  saveRDS(land, f)
  land
}

run_candidate <- function(species, stage, name, phase, n_workers = 10) {
  s <- stage_setup(species)
  d <- read_decisions(s)
  if (stage == "mesh") {
    spec <- list(cutoff = as.numeric(sub(" km", "", name)))
    args <- list(candidates = stats::setNames(list(spec), name), data = s$dt,
                 formula = stats::as.formula(paste("value ~ 0 + fyear +", paste(s$terms, collapse = " + "))),
                 family = model_family, time = "year", spatial = model_spatial,
                 spatiotemporal = "iid", cache_prefix = "mesh-spacetime")
  } else {
    cand <- stage_candidates(stage, s, d)[[name]]
    if (is.null(cand)) stop("No candidate '", name, "' in stage ", stage)
    dat <- s$dt
    if (isTRUE(cand$offset)) {   # catch response with a log swept-area offset
      dat$value <- dat$biomass
      dat$log_swept_area <- log(dat$swept_area)
    }
    args <- list(candidates = stats::setNames(list(list(
                   formula = spec_formula(cand), family = make_family(cand$family),
                   spatial = cand$spatial, spatiotemporal = cand$spatiotemporal,
                   mesh = build_mesh(s, cand))), name),
                 data = dat, time = "year", cache_prefix = paste0("v-", stage))
    if (isTRUE(cand$anisotropy)) args$anisotropy <- TRUE
    if (any(unlist(cand$spatiotemporal) %in% c("ar1", "rw")) && length(s$extra_time)) {
      args$extra_time <- s$extra_time
    }
  }
  args <- c(args, list(cache_dir = s$sel_dir, complete_cases = FALSE, n_workers = n_workers,
                       cv = if (phase == "cv") s$cfg$CV_FOLDS %||% 10 else FALSE,
                       fold_ids = if (phase == "cv") s$folds else NULL))
  args$offset <- if (stage != "mesh" && isTRUE(cand$offset)) "log_swept_area" else model_offset
  sel <- do.call(sdmTMB_selection, args)
  print(sel$table)
  # The index of each fitted candidate, cached beside the fit.
  fit <- sel$fits[[1]]
  idx_file <- file.path(s$sel_dir, paste0(args$cache_prefix, "-", sdmTMBexperiments:::.selection_slug(name), "-index.rds"))
  if (!is.null(fit) && !file.exists(idx_file)) {
    idx <- try(predict_index(fit, s$grid, area = grid_cell_area_nmi2, bias_correct = FALSE))
    if (!inherits(idx, "try-error")) saveRDS(idx, idx_file)
  }
  invisible(sel)
}

# Read every cached candidate of a stage into one selection-like object.
read_stage <- function(s, stage, names, with_cv = FALSE, offset_names = character()) {
  prefix <- if (stage == "mesh") "mesh-spacetime" else paste0("v-", stage)
  rd <- function(nm, suffix) {
    f <- file.path(s$sel_dir, paste0(prefix, "-", sdmTMBexperiments:::.selection_slug(nm), suffix, ".rds"))
    if (file.exists(f)) readRDS(f) else NULL
  }
  fits <- lapply(names, function(nm) rd(nm, "")$fit)
  cvs <- if (with_cv) lapply(names, function(nm) rd(nm, "-cv")$cv) else NULL
  idx <- lapply(names, function(nm) rd(nm, "-index"))
  names(fits) <- names(idx) <- names
  if (with_cv) names(cvs) <- names
  # Catch + offset candidates: log f_density(y / A) = log f_catch(y) + log A for every haul with a
  # catch (zeros need no correction), so their log-likelihoods move to the density scale.
  jac <- function(x) sum(log(x$swept_area[x$value > 0]))
  for (nm in intersect(offset_names, names)) {
    if (with_cv && !is.null(cvs[[nm]])) {
      dd <- cvs[[nm]]$data
      pos <- dd$value > 0
      cvs[[nm]]$data$cv_loglik[pos] <- dd$cv_loglik[pos] + log(dd$swept_area[pos])
    }
  }
  tab <- purrr::imap_dfr(fits, function(f, nm) {
    if (is.null(f)) return(tibble::tibble(model = nm, converged = FALSE, pdHess = FALSE,
                                          sanity = FALSE, AIC = NA_real_, minutes = NA_real_))
    san <- suppressMessages(try(sdmTMB::sanity(f, silent = TRUE), silent = TRUE))
    tibble::tibble(model = nm, converged = f$model$convergence == 0,
                   pdHess = isTRUE(f$pos_def_hessian),
                   sanity = !inherits(san, "try-error") && isTRUE(san$all_ok),
                   AIC = stats::AIC(f) - if (nm %in% offset_names) 2 * jac(f$data) else 0,
                   minutes = NA_real_)
  })
  tab$deltaAIC <- tab$AIC - min(tab$AIC, na.rm = TRUE)
  list(table = tab, fits = fits, cv = cvs, index = idx)
}

stage_status_file <- function(s, stage) file.path(s$sel_dir, paste0("stage-", stage, ".rds"))

# Phase "fit": rank by AIC and write the shortlist. Phase "final": combine with the CV results,
# apply the decision rule and update the decisions.
assemble_stage <- function(species, stage, phase) {
  s <- stage_setup(species)
  d <- read_decisions(s)
  cands <- stage_candidates(stage, s, d)
  off_names <- names(cands)[vapply(cands, function(x) isTRUE(x$offset), logical(1))]
  if (phase == "fit") {
    st <- read_stage(s, stage, names(cands), offset_names = off_names)
    ok <- st$table$converged & st$table$pdHess
    ranked <- st$table$model[ok][order(st$table$AIC[ok])]
    short <- unique(c(head(ranked, cv_top_n), names(cands)[1]))
    if (stage == "fields") {
      # Two selections: the SPiCT structure among the IID + year candidates (the base model and
      # the best of them by AIC) and the smoothed-index structure among the smoothed candidates
      # (all of them, so that the parsimony rule can reach the simplest, and AR1 + year for
      # comparison). The model without spatiotemporal fields is cross-validated too, to show
      # what the fields add.
      iid <- names(cands)[vapply(cands, is_iid_year, logical(1))]
      spict <- names(cands)[vapply(cands, is_spict_spec, logical(1))]
      smo <- names(cands)[vapply(cands, is_smoothed_set_spec, logical(1))]
      no_st <- names(cands)[vapply(cands, function(x) all(unlist(x$spatiotemporal) == "off"), logical(1))]
      # Every converged SPiCT candidate (IID in both components) is cross-validated, so that the
      # parsimony rule can reach the simplest of them.
      short <- unique(c(names(cands)[1], intersect(ranked, spict), head(intersect(ranked, iid), cv_top_n),
                        intersect(ranked, c(smo, no_st))))
    }
    # Geometry and family: every candidate, so that the simplest one is always cross-validated.
    if (stage == "geometry") short <- names(cands)
    if (stage == "family") short <- unique(c(names(cands)[1], ranked))
    # Fixed effects: the full model always, beside the three other candidates with the lowest AIC.
    if (stage == "fixed") short <- c(names(cands)[1], head(setdiff(ranked, names(cands)[1]), cv_top_n))
    # Candidates listed in selection/cv-exclude.txt (one name per line) are fitted but not
    # cross-validated, to save time in a run (e.g. "AR1 + year" for tusk, 2026-11-26).
    excl <- file.path(s$sel_dir, "cv-exclude.txt")
    if (file.exists(excl)) short <- setdiff(short, setdiff(readLines(excl), names(cands)[1]))
    writeLines(short, file.path(s$sel_dir, paste0("stage-", stage, "-shortlist.txt")))
    return(invisible(short))
  }
  short <- readLines(file.path(s$sel_dir, paste0("stage-", stage, "-shortlist.txt")))
  st <- read_stage(s, stage, names(cands), offset_names = off_names)
  st_cv <- read_stage(s, stage, short, with_cv = TRUE, offset_names = off_names)
  cvp <- cv_paired(list(cv = st_cv$cv), group = cv_groups(s$dt, attr(s$folds, "block_km")))
  best <- cvp$model[which.max(cvp$elpd)]
  pick <- decide_stage(stage, cands, cvp, best, st$table)
  res <- list(stage = stage, table = st$table, cv = cvp, shortlist = short,
              index = st$index, best_cv = best, carried = pick, incoming = names(cands)[1],
              specs = cands, decided = Sys.time())
  d_new <- cands[[pick]]
  if (stage == "fields") {
    # The smoothed-index structure is recorded with the decisions; later stages select the
    # fixed effects, geometry and family on the IID model, and the final report applies them to
    # this structure.
    res$smoothed <- decide_smoothed(cands, cvp, st$table)
    if (!is.na(res$smoothed)) d_new$smoothed <- cands[[res$smoothed]][c("year", "spatial", "spatiotemporal")]
  }
  saveRDS(res, stage_status_file(s, stage))
  saveRDS(d_new, file.path(s$sel_dir, "decisions.rds"))
  message("Stage ", stage, ": best by CV '", best, "', carried '", pick, "'")
  invisible(res)
}

# Decision rules, stated in the validate document. Every stage uses the one-standard-error
# rule (Breiman et al. 1984; Hastie et al. 2009): the candidates whose ELPD is within one
# paired SE of the best form the eligible set, and the simplest eligible candidate is selected.
#   fields    restricted to the SPiCT structure (year factor, IID spatiotemporal fields in both
#             components); the eligible one with fewest random fields. The smoothed-index structure is selected separately
#             among the smoothed candidates (decide_smoothed()).
#   geometry  isotropic if eligible, otherwise the best.
#   fixed     the eligible candidate with fewest terms (a smooth counts more than a quadratic;
#             the trawl-model and cruise-series factors more than gear type).
#   family    Tweedie (one component) if eligible; otherwise the best. The delta families have
#             the same number of parameters (the Poisson link adds none), so parsimony cannot
#             choose among them and the best ELPD does (decision 2026-11-26).
within_one_se <- function(cvp, models) {
  top <- models[which.max(cvp$elpd[match(models, cvp$model)])]
  models[cvp$elpd[match(models, cvp$model)] >= cvp$elpd[cvp$model == top] - se_between(cvp, top, models)]
}

decide_stage <- function(stage, cands, cvp, best, tab) {
  sane <- tab$model[tab$converged & tab$pdHess]
  pw <- attr(cvp, "pointwise")
  grp <- attr(cvp, "group")
  cvp <- cvp[cvp$model %in% sane, ]
  attr(cvp, "pointwise") <- pw
  attr(cvp, "group") <- grp
  ref <- names(cands)[1]
  top <- cvp$model[which.max(cvp$elpd)]
  switch(stage,
    fields = {
      ok <- cvp$model[vapply(cands[cvp$model], is_spict_spec, logical(1))]
      if (!length(ok)) return(ref)
      close <- within_one_se(cvp, ok)
      close[which.min(vapply(close, function(m) n_fields(cands[[m]]), numeric(1)))]
    },
    geometry = if (ref %in% within_one_se(cvp, cvp$model)) ref else top,
    fixed = {
      close <- within_one_se(cvp, cvp$model)
      # A smooth counts as more complex than the two quadratic terms that replace it.
      size <- vapply(close, function(m) {
        tm <- cands[[m]]$terms
        # The gear-model factor and the cruise-series factor have more levels than gear type.
        length(tm) + 1.5 * sum(grepl("^s\\(", tm)) - 0.5 * sum(grepl("^I\\(", tm)) +
          0.5 * ("fgear" %in% tm) + 0.5 * ("fsurvey" %in% tm)
      }, numeric(1))
      close[which.min(size)]
    },
    family = {
      close <- within_one_se(cvp, cvp$model)
      size <- ifelse(vapply(close, function(m) cands[[m]]$family, character(1)) == "tweedie", 1, 2)
      close <- close[size == min(size)]
      close[which.max(cvp$elpd[match(close, cvp$model)])]
    }
  )
}

# Smoothed-index structure: among the converged smoothed candidates (AR1 or random-walk fields,
# no year factor), the one with the fewest parameters within one paired SE of the best of them.
decide_smoothed <- function(cands, cvp, tab) {
  sane <- tab$model[tab$converged & tab$pdHess]
  ok <- intersect(cvp$model[vapply(cands[cvp$model], is_smoothed_spec, logical(1))], sane)
  if (!length(ok)) return(NA_character_)
  close <- within_one_se(cvp, ok)
  close[which.min(vapply(close, function(m) smooth_size_spec(cands[[m]]), numeric(1)))]
}

# Paired SE of the ELPD difference between `ref` and each of `others` (vector), from the
# per-haul log-likelihoods and the block groups kept in the cv_paired() attributes.
se_between <- function(cvp, ref, others) {
  ll <- attr(cvp, "pointwise")
  vapply(others, function(m) {
    if (m == ref) return(0)
    paired_se(ll[[m]] - ll[[ref]], attr(cvp, "group"))
  }, numeric(1))
}

# Stage "grid": the selected model's index on 5 to 200 km prediction grids, with the time to
# compute the index and the size of the grid. Not a model choice: the grid is chosen for
# precision and cost in the validate document.
grid_sizes_km <- c(5, 10, 20, 30, 50, 100, 200)

run_grid_stage <- function(species) {
  s <- stage_setup(species)
  d <- read_decisions(s)
  fin <- readRDS(stage_status_file(s, "family"))
  fit <- read_stage(s, "family", fin$carried)$fits[[1]]
  region <- sf::read_sf(here::here(s$cfg$PREDICTION_REGION_FILE)) |> sf::st_transform(dt_crs)
  ref_grid <- s$grid
  idx <- lapply(grid_sizes_km, function(km) {
    # The grid builder of the fit and report documents, at each resolution.
    g <- build_model_grid(region, s$dt, s$cfg, resolution = km)
    g <- g[g$year %in% ref_grid$year, , drop = FALSE]
    t0 <- Sys.time()
    out <- predict_index(fit, g, area = (km / 1.852)^2, bias_correct = FALSE)
    dplyr::mutate(out, grid_km = km, cells = nrow(g) / dplyr::n_distinct(g$year),
                  index_minutes = as.numeric(difftime(Sys.time(), t0, units = "mins")),
                  grid_mb = as.numeric(utils::object.size(g)) / 2^20)
  })
  res <- list(stage = "grid", index = dplyr::bind_rows(idx), carried_model = fin$carried,
              spec = d, decided = Sys.time())
  saveRDS(res, stage_status_file(s, "grid"))
  invisible(res)
}

# Block-size sensitivity: reuse the full-data fits of the main selection (data/output/<sp>/selection)
# for a stage whose candidates are identical there, so that only the cross-validation is rerun.
# The caches are keyed by candidate name, so a stage whose incoming model differs is refitted.
# Mesh candidates depend only on the cutoff and the configuration and are always reused.
seed_from_main <- function(species, stage) {
  s <- stage_setup(species)
  main <- file.path(out_dir, "selection")
  if (normalizePath(main) == normalizePath(s$sel_dir)) stop("SELECTION_DIR is the main selection")
  prefix <- if (stage == "mesh") "mesh-spacetime" else paste0("v-", stage)
  if (stage != "mesh") {
    f <- file.path(main, paste0("stage-", stage, ".rds"))
    cands <- stage_candidates(stage, s, read_decisions(s))
    if (!file.exists(f) || !identical(cands, readRDS(f)$specs)) {
      message("Stage ", stage, ": candidates differ from the main selection; fitting anew")
      return(invisible(FALSE))
    }
  }
  src <- list.files(main, paste0("^", prefix, "-.*\\.rds$"), full.names = TRUE)
  src <- src[!grepl("-cv\\.rds$", src)]
  dst <- file.path(s$sel_dir, basename(src))
  ok <- file.copy(src[!file.exists(dst)], dst[!file.exists(dst)], copy.date = TRUE)
  for (x in c("barrier-land.rds", "cv-exclude.txt")) {
    if (file.exists(file.path(main, x)) && !file.exists(file.path(s$sel_dir, x))) {
      file.copy(file.path(main, x), s$sel_dir, copy.date = TRUE)
    }
  }
  message("Stage ", stage, ": ", sum(ok), " full-data fits reused from the main selection")
  invisible(TRUE)
}

# Compare two selections of one species stage by stage: best candidate by CV, the selected
# candidate, and each candidate's ELPD difference from the best with its paired SE.
compare_selections <- function(species, dirs) {
  index_species <<- species
  suppressMessages(source(here::here("R", "0_setup.R"), local = globalenv()))
  rows <- list()
  for (stage in c("mesh", "fields", "geometry", "fixed", "family")) {
    for (d in dirs) {
      f <- file.path(out_dir, d, paste0("stage-", stage, ".rds"))
      if (!file.exists(f)) next
      r <- readRDS(f)
      cv <- r$cv
      rows[[length(rows) + 1]] <- tibble::tibble(
        stage, selection = d, model = cv$model,
        delta_elpd = round(cv$delta_elpd, 1), se = round(cv$se_delta, 1),
        best = cv$model == r$best_cv, selected = cv$model == r$carried
      )
    }
  }
  dplyr::bind_rows(rows)
}
