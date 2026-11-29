# visualizations.R -- all figures. Colour = scenario; observed points are shapes, projections are ribbons (95% interval).
SC_COL <- c(S1_BAU = "#7f7f7f", S2_Enforcement = "#1f77b4", S3_Comprehensive = "#d62728")
theme_proj <- function() theme_minimal(base_size = 12) + theme(legend.position = "bottom", plot.title = element_text(face = "bold"), plot.caption = element_text(size = 8, hjust = 0))
CAP_RAW <- "Calibrated epidemiological scenario projections (parameter uncertainty only), not validated forecasts. Baseline: GLOBOCAN 2024 / WHO 2023 estimates (modelled)."
CAP <- paste(strwrap(CAP_RAW, 105), collapse = "\n")
wrapt <- function(x, w = 100) paste(strwrap(x, w), collapse = "\n")
# spread end labels so they never overlap (display only): minimum gap = 6% of the plotted range
spread_y <- function(y, gap) { o <- order(y); y2 <- y; for (i in seq_along(o)[-1]) y2[o[i]] <- max(y[o[i]], y2[o[i - 1]] + gap); y2 - (mean(y2) - mean(y)) }
save_fig <- function(p, name, w = 9, h = 5.5) ggsave(file.path(PATHS$figures, name), p, width = w, height = h, dpi = 300)
lab_sc <- function(x) factor(x, levels = SCENARIOS$id, labels = SCENARIOS$label)

# Presentation only: distinct line types, light uncertainty bands, direct end labels. No numbers are changed.
SC_LTY <- c(S1_BAU = "dashed", S2_Enforcement = "solid", S3_Comprehensive = "solid")
SC_COL <- c(S1_BAU = "#4d4d4d", S2_Enforcement = "#0072B2", S3_Comprehensive = "#D55E00")

proj_plot <- function(sim, outcome, title, ylab, pct = FALSE) {
  d <- mc_summary(sim$arr, outcome, sim$years); d$scenario <- lab_sc(d$scenario); f <- if (pct) 100 else 1
  cols <- setNames(SC_COL, SCENARIOS$label); ltys <- setNames(SC_LTY, SCENARIOS$label)
  last <- d[d$year == max(d$year), ]; last$ly <- spread_y(last$median * f, 0.07 * diff(range(d$median * f)))
  ggplot(d, aes(year, median * f, colour = scenario, fill = scenario, linetype = scenario)) +
    geom_line(linewidth = 1.6) +
    geom_vline(xintercept = 2024, linetype = 3, colour = "grey50") +
    annotate("text", x = 2024.1, y = -Inf, label = "baseline year", hjust = 0, vjust = -0.5, size = 3, colour = "grey30") +
    geom_text(data = last, aes(y = ly, label = formatC(median * f, format = "f", digits = if (!pct) 0 else if (diff(range(d$median * f)) < 1) 2 else 1)), hjust = -0.35, fontface = "bold", size = 3.6, show.legend = FALSE) +
    scale_colour_manual(values = cols) + scale_fill_manual(values = cols) + scale_linetype_manual(values = ltys) +
    scale_x_continuous(breaks = seq(2024, 2034, 2), expand = expansion(mult = c(0.02, 0.10))) +
    guides(colour = guide_legend(nrow = 3, override.aes = list(linewidth = 1.6)), linetype = guide_legend(nrow = 3), fill = "none") +
    labs(title = title, subtitle = wrapt("Median of each scenario. Zoomed y-axis (does not start at zero). Uncertainty is shown in the companion figures (names ending in b).", 95),
         y = ylab, x = NULL, colour = NULL, fill = NULL, linetype = NULL, caption = CAP) + theme_proj()
}

# Companion plot: paired difference from business as usual (same Monte Carlo draws), where the scenario gap is visible.
diff_plot <- function(sim, outcome, title, ylab, pct = FALSE) {
  f <- if (pct) 100 else 1; arr <- sim$arr
  d <- do.call(rbind, lapply(SCENARIOS$id[-1], function(s) {
    dd <- (arr[, , s, outcome] - arr[, , "S1_BAU", outcome]) * f
    data.frame(scenario = s, year = sim$years, median = apply(dd, 2, median), lo = apply(dd, 2, quantile, 0.025), hi = apply(dd, 2, quantile, 0.975))
  }))
  d$scenario <- lab_sc(d$scenario); cols <- setNames(SC_COL[-1], SCENARIOS$label[-1])
  last <- d[d$year == max(d$year), ]; last$ly <- spread_y(last$median, 0.06 * diff(range(c(d$lo, d$hi))))
  ggplot(d, aes(year, median, colour = scenario, fill = scenario)) +
    geom_hline(yintercept = 0, colour = "#4d4d4d", linetype = "dashed", linewidth = 1) +
    geom_ribbon(aes(ymin = lo, ymax = hi), alpha = 0.12, colour = NA) + geom_line(linewidth = 1.5) +
    geom_text(data = last, aes(y = ly, label = formatC(median, format = "f", digits = 1)), hjust = -0.35, fontface = "bold", size = 3.6, show.legend = FALSE) +
    scale_colour_manual(values = cols) + scale_fill_manual(values = cols) +
    scale_x_continuous(breaks = seq(2024, 2034, 2), expand = expansion(mult = c(0.02, 0.10))) +
    labs(title = title, subtitle = wrapt("Difference from business as usual (dashed zero line), computed draw by draw; band = 95% interval of the difference."),
         y = ylab, x = NULL, colour = NULL, fill = NULL, caption = CAP) + theme_proj()
}

make_all_figures <- function(dat, sim, sens, pol) {
  # 1-2 historical tobacco use (observed / modelled). Definitions kept separate (shape = indicator).
  h <- dat$hist_all; h$series <- paste(h$indicator, h$measure, h$source_type)
  h <- h[h$measure %in% c("current", "current_or_unspecified"), ]
  h$def <- ifelse(h$indicator == "any_tobacco_use", "Any tobacco use", ifelse(h$indicator == "cigarette_smoking", "Current cigarette smoking", "Current tobacco smoking"))
  p1 <- ggplot(h, aes(year, value_pct, colour = sex, shape = def)) + geom_point(size = 3) + geom_line(data = h[h$source_type == "sdg", ], aes(group = interaction(sex, def)), linewidth = 0.6) +
    facet_wrap(~sex, scales = "free_y") + labs(title = "Armenia: historical tobacco use, adults 15+ (observed surveys and WHO modelled estimate)",
      subtitle = "Indicators have different definitions and are NOT merged; lines join SDG 3.a.1 survey points only", y = "Prevalence (%)", x = NULL, shape = "Indicator", colour = "Sex",
      caption = "Source: uploaded tobacco_prevalence.csv (SDG 3.a.1; WHO age-standardised modelled estimates 2023).") + theme_proj()
  save_fig(p1, "01_historical_tobacco_use_by_sex.png", 10, 5.5)
  # 3-4 smoking projections
  save_fig(proj_plot(sim, "prev_m", "Male current cigarette smoking prevalence (15+): scenarios 2024-2034", "Prevalence (%)", TRUE), "02_male_smoking_projection.png")
  save_fig(proj_plot(sim, "prev_f", "Female current cigarette smoking prevalence (15+): scenarios 2024-2034", "Prevalence (%)", TRUE), "03_female_smoking_projection.png")
  save_fig(diff_plot(sim, "prev_m", "Male smoking prevalence: change vs business as usual", "Percentage points", TRUE), "02b_male_smoking_difference_vs_BAU.png")
  save_fig(diff_plot(sim, "prev_f", "Female smoking prevalence: change vs business as usual", "Percentage points", TRUE), "03b_female_smoking_difference_vs_BAU.png")
  # 5-7 cancer
  save_fig(proj_plot(sim, "cases_t", "Projected lung cancer incidence (new cases per year)", "Cases per year"), "04_lung_incidence_total.png")
  save_fig(proj_plot(sim, "deaths_t", "Projected lung cancer mortality (deaths per year)", "Deaths per year"), "05_lung_mortality_total.png")
  save_fig(diff_plot(sim, "cases_t", "Lung cancer incidence: change vs business as usual", "Cases per year"), "04b_lung_incidence_difference_vs_BAU.png")
  save_fig(diff_plot(sim, "deaths_t", "Lung cancer mortality: change vs business as usual", "Deaths per year"), "05b_lung_mortality_difference_vs_BAU.png")
  sx <- rbind(transform(mc_summary(sim$arr, "cases_m", sim$years), sex = "Male", what = "Incidence"), transform(mc_summary(sim$arr, "cases_f", sim$years), sex = "Female", what = "Incidence"),
              transform(mc_summary(sim$arr, "deaths_m", sim$years), sex = "Male", what = "Mortality"), transform(mc_summary(sim$arr, "deaths_f", sim$years), sex = "Female", what = "Mortality"))
  sx$scenario <- lab_sc(sx$scenario); cols <- setNames(SC_COL, SCENARIOS$label)
  sx$panel <- paste(sx$what, sx$sex, sep = ": ")
  p6 <- ggplot(sx, aes(year, median, colour = scenario, linetype = scenario)) + geom_line(linewidth = 1.5) +
    facet_wrap(~panel, scales = "free_y", ncol = 2) + scale_colour_manual(values = cols) + scale_linetype_manual(values = setNames(SC_LTY, SCENARIOS$label)) + scale_x_continuous(breaks = seq(2024, 2034, 5)) +
    guides(colour = guide_legend(nrow = 1, override.aes = list(linewidth = 1.6))) +
    labs(title = "Sex-specific lung cancer projections", subtitle = wrapt("Median of each scenario; each panel has its own zoomed y-axis (not starting at zero). Uncertainty is in the companion figures."), y = "Per year", x = NULL, colour = NULL, linetype = NULL, caption = paste(CAP, "Sex split of deaths is model-derived.")) + theme_proj()
  save_fig(p6, "06_lung_cancer_by_sex.png", 10, 6.5)
  # 8 averted distribution
  nY <- length(sim$years); arr <- sim$arr
  dist <- do.call(rbind, lapply(SCENARIOS$id[-1], function(s) data.frame(scenario = s, averted = rowSums(arr[, -1, "S1_BAU", "deaths_t"]) - rowSums(arr[, -1, s, "deaths_t"]))))
  dist$scenario <- lab_sc(dist$scenario)
  p8 <- ggplot(dist, aes(averted, fill = scenario)) + geom_histogram(bins = 60, alpha = .6, position = "identity") + geom_vline(xintercept = 0, linetype = 2) +
    scale_fill_manual(values = setNames(SC_COL[-1], SCENARIOS$label[-1])) + labs(title = "Uncertainty in cumulative lung cancer deaths averted vs business as usual, 2025-2034",
      x = "Deaths averted (negative = more deaths than BAU in that draw)", y = "Monte Carlo draws", fill = NULL, caption = CAP) + theme_proj()
  save_fig(p8, "07_deaths_averted_distribution.png")
  # 9 tornado
  tor <- sens$tornado[seq_len(min(12, nrow(sens$tornado))), ]
  tl <- rbind(data.frame(parameter = tor$parameter, side = "2.5th percentile", value = tor$averted_low), data.frame(parameter = tor$parameter, side = "97.5th percentile", value = tor$averted_high))
  c0 <- sens$central["averted"]; tl$parameter <- factor(tl$parameter, levels = rev(tor$parameter))
  p9 <- ggplot(tl, aes(value - c0, parameter, fill = side)) + geom_col(position = "identity", alpha = .8, width = .6) + geom_vline(xintercept = 0) +
    labs(title = "Tornado: effect on cumulative deaths averted (S3 vs BAU, 2025-2034)", subtitle = paste0("One-at-a-time at central values; central = ", round(c0), " deaths averted"),
         x = "Change in deaths averted", y = NULL, fill = NULL, caption = CAP) + theme_proj()
  save_fig(p9, "08_tornado_deaths_averted.png", 9, 6)
  rk <- sens$rank[seq_len(min(15, nrow(sens$rank))), ]; rk$parameter <- factor(rk$parameter, levels = rev(rk$parameter))
  p10 <- ggplot(rk, aes(deaths_averted_cum_S3, parameter, fill = group)) + geom_col() + geom_vline(xintercept = 0) +
    labs(title = "Parameter importance: Spearman rank correlation with deaths averted (S3 vs BAU)", x = "Spearman rho", y = NULL, fill = "Group", caption = "Global: all parameters varied jointly across Monte Carlo draws.") + theme_proj()
  save_fig(p10, "09_parameter_importance.png", 9, 6.5)
  # 11 policy scores
  sc <- pol$scores[!is.na(pol$scores$legal_score), ]
  ps <- rbind(data.frame(country = sc$country, measure = "Legal strength (smoke-free, cessation, tax)", value = sc$legal_score), data.frame(country = sc$country, measure = "Reported compliance", value = sc$compliance_score),
              data.frame(country = sc$country, measure = "Enforcement infrastructure", value = sc$enforcement_infra))
  p11 <- ggplot(ps, aes(country, value, fill = measure)) + geom_col(position = "dodge") + scale_y_continuous(limits = c(0, 1), labels = percent) +
    labs(title = "Policy implementation indicators (Armenia, Georgia, Ireland, Australia (2022 data))", subtitle = "Ordinal descriptors, not effect sizes; Australia and Ireland: WHO reports no smoke-free compliance score",
         x = NULL, y = "Score (0-1)", fill = NULL, caption = "Definitions in policy_comparison.R. Missing bars = not reported.") + theme_proj()
  save_fig(p11, "10_policy_implementation_scores.png", 9, 5.5)
  invisible(TRUE)
}
