# =============================================================================
# World Cup 2026 Monte Carlo Simulation
# Luc vs Phong: Does Klement's Netherlands prediction hold up?
# =============================================================================

set.seed(42)
library(dplyr)
library(tidyr)
library(ggplot2)
library(scales)

# =============================================================================
# 1. TEAM DATA
# =============================================================================

teams <- data.frame(
  team = c(
    "Argentina","Spain","France","England","Portugal","Brazil","Morocco","Netherlands",
    "Belgium","Germany","Croatia","Colombia","Mexico","Senegal","Uruguay",
    "United States","Japan","Switzerland","IR Iran","Denmark","Turkey","Ecuador",
    "Austria","South Korea","Nigeria","Australia","Algeria","Egypt","Canada","Norway",
    "Ukraine","Ivory Coast","Panama","Poland","Wales","Sweden","Czechia","Paraguay",
    "Hungary","Scotland","Serbia","Cameroon","Congo DR","Tunisia","Slovakia",
    "Venezuela","Uzbekistan","Peru","Costa Rica","Ghana","South Africa",
    "Saudi Arabia","New Zealand","Qatar","Curaçao","Jordan","Haiti"
  ),
  group = c(
    "J","H","I","L","K","C","C","F",
    "G","E","L","K","A","I","H",
    "D","F","B","G","NA","NA","E",
    "J","A","NA","D","J","G","B","I",
    "NA","E","L","NA","NA","NA","NA","D",
    "NA","C","NA","NA","NA","F","NA",
    "NA","K","NA","NA","L","A",
    "H","G","B","E","J","C"
  ),
  elo = c(
    1876.12,1874.71,1870.70,1827.05,1766.18,1765.86,1755.10,1753.57,
    1742.24,1735.77,1714.87,1698.35,1687.48,1686.41,1673.07,
    1671.23,1661.58,1650.06,1619.58,1619.47,1605.73,1598.52,
    1597.40,1591.63,1586.69,1579.34,1571.03,1562.37,1559.48,1557.44,
    1549.29,1540.87,1539.16,1526.18,1516.95,1509.79,1505.74,1505.35,
    1504.14,1503.34,1502.13,1481.24,1479.68,1476.41,1473.66,
    1464.30,1458.73,1457.69,1457.00,1346.88,1428.38,
    1421.54,1275.58,1450.31,1294.77,1387.74,1293.10
  ),
  market_value_M = c(
    820.7, 861.0, 1195.0, 1345.0, 1000.0, 1135.0, 318.1, 671.7,
    549.4, 775.0, 325.5, NA,     164.6, 211.8,  423.95,
    270.2, 284.75,281.7, 51.375, 346.7, NA,    236.35,
    NA,    184.3,  NA,    41.25,  NA,    NA,    185.0, NA,
    NA,    NA,    NA,    253.65, 175.1, NA,    NA,    NA,
    NA,    NA,    291.7,  175.7,  NA,    54.1,  NA,
    NA,    NA,    NA,    11.625, 242.2,  NA,
    14.5,  NA,    14.275, NA,    NA,    NA
  ),
  ppg = c(
    2.50, 2.40, 2.50, 2.20, 2.10, 1.90, 2.10, 2.10,
    2.40, 2.70, 2.20, 2.20, 2.10, 2.50, 1.60,
    1.60, 2.30, 1.90, 1.50, NA,   2.50, 1.80,
    2.50, 1.90, NA,   1.60, 2.30, 1.80, 1.70, 2.10,
    NA,   2.20, 1.60, NA,   NA,   0.90, NA,   1.40,
    NA,   1.90, NA,   NA,   2.10, 1.30, NA,
    NA,   1.70, NA,   NA,   1.10, 1.50,
    1.30, 0.40, 0.70, NA,   1.80, 1.50
  ),
  stringsAsFactors = FALSE
)

# Placeholder teams (UEFA/FIFA playoffs) — assign average of bottom 10 known teams
avg_elo_weak  <- mean(tail(sort(teams$elo), 10))
avg_mv_weak   <- mean(teams$market_value_M, na.rm = TRUE) * 0.3
avg_ppg_weak  <- 1.4

placeholders <- data.frame(
  team = c("Winner UEFA Playoff A","Winner UEFA Playoff B",
           "Winner UEFA Playoff C","Winner UEFA Playoff D",
           "Winner FIFA Playoff 1","Winner FIFA Playoff 2"),
  group = c("B","F","D","A","K","I"),
  elo = rep(avg_elo_weak, 6),
  market_value_M = rep(avg_mv_weak, 6),
  ppg = rep(avg_ppg_weak, 6),
  stringsAsFactors = FALSE
)

teams <- bind_rows(teams, placeholders)

# Fill missing market values / ppg with group-median then global median
teams <- teams %>%
  mutate(
    market_value_M = ifelse(is.na(market_value_M), median(market_value_M, na.rm=TRUE), market_value_M),
    ppg            = ifelse(is.na(ppg),            median(ppg,            na.rm=TRUE), ppg)
  )

# =============================================================================
# 2. COMPOSITE STRENGTH SCORE
# Weights: Elo 40%, Market Value 30%, PPG Form 30%
# =============================================================================

z <- function(x) (x - mean(x, na.rm=TRUE)) / sd(x, na.rm=TRUE)

teams <- teams %>%
  mutate(
    z_elo = z(elo),
    z_mv  = z(market_value_M),
    z_ppg = z(ppg),
    strength = 0.40 * z_elo + 0.30 * z_mv + 0.30 * z_ppg
  )

cat("=== Top 15 Teams by Composite Strength ===\n")
teams %>% arrange(desc(strength)) %>%
  select(team, elo, market_value_M, ppg, strength) %>%
  head(15) %>% print()

# =============================================================================
# 3. POISSON MATCH SIMULATOR
# lambda = exp(mu + 0.3 * strength difference), with a base rate of 1.3 goals/team/match
# =============================================================================

MU <- log(1.3)  # baseline: 1.3 expected goals per team per match

simulate_match <- function(strength_A, strength_B, penalty_model = "luc") {
  # 90 minutes
  lambda_A <- exp(MU + 0.3 * (strength_A - strength_B))
  lambda_B <- exp(MU + 0.3 * (strength_B - strength_A))
  
  g_A <- rpois(1, lambda_A)
  g_B <- rpois(1, lambda_B)
  
  total_goals <- g_A + g_B
  
  if (g_A > g_B) return(list(winner = "A", loser = "B", goals_A = g_A, goals_B = g_B,
                               went_to_et = FALSE, went_to_pen = FALSE))
  if (g_B > g_A) return(list(winner = "B", loser = "A", goals_A = g_A, goals_B = g_B,
                               went_to_et = FALSE, went_to_pen = FALSE))
  
  # Extra time (30 min = 1/3 of 90 min rate)
  et_A <- rpois(1, lambda_A / 3)
  et_B <- rpois(1, lambda_B / 3)
  
  total_goals <- total_goals + et_A + et_B
  g_A <- g_A + et_A
  g_B <- g_B + et_B
  
  if (g_A > g_B) return(list(winner = "A", loser = "B", goals_A = g_A, goals_B = g_B,
                               went_to_et = TRUE, went_to_pen = FALSE))
  if (g_B > g_A) return(list(winner = "B", loser = "A", goals_A = g_A, goals_B = g_B,
                               went_to_et = TRUE, went_to_pen = FALSE))
  
  # Penalties
  if (penalty_model == "phong") {
    # Phong: pure 50-50
    winner <- sample(c("A","B"), 1)
  } else {
    # Luc: strength-based via logistic transform
    p_A <- plogis(strength_A - strength_B)
    winner <- sample(c("A","B"), 1, prob = c(p_A, 1 - p_A))
  }
  
  loser <- ifelse(winner == "A", "B", "A")
  return(list(winner = winner, loser = loser, goals_A = g_A, goals_B = g_B,
               went_to_et = TRUE, went_to_pen = TRUE))
}

# Quick sanity check: Netherlands vs Japan
s_ned <- teams$strength[teams$team == "Netherlands"]
s_jpn <- teams$strength[teams$team == "Japan"]
N <- 10000
outcomes <- replicate(N, simulate_match(s_ned, s_jpn)$winner)
cat(sprintf("\n=== Netherlands vs Japan (10,000 sims) ===\n"))
cat(sprintf("Netherlands win: %.1f%%\n", mean(outcomes == "A") * 100))
cat(sprintf("Japan win:       %.1f%%\n", mean(outcomes == "B") * 100))
# Draw probability from 90 min only
draws_90 <- replicate(N, {
  lA <- exp(MU + 0.3 * (s_ned - s_jpn))
  lB <- exp(MU + 0.3 * (s_jpn - s_ned))
  g_A <- rpois(1, lA); g_B <- rpois(1, lB)
  g_A == g_B
})
cat(sprintf("Draw at 90 min:  %.1f%%\n\n", mean(draws_90) * 100))

# =============================================================================
# 4. GROUP STAGE SIMULATOR
# =============================================================================

# Group assignments from DB
group_assignments <- list(
  A = c("Mexico","South Africa","South Korea","Winner UEFA Playoff D"),
  B = c("Canada","Winner UEFA Playoff A","Qatar","Switzerland"),
  C = c("Brazil","Morocco","Haiti","Scotland"),
  D = c("United States","Paraguay","Australia","Winner UEFA Playoff C"),
  E = c("Germany","Curaçao","Ivory Coast","Ecuador"),
  F = c("Netherlands","Japan","Winner UEFA Playoff B","Tunisia"),
  G = c("Belgium","Egypt","IR Iran","New Zealand"),
  H = c("Spain","Cabo Verde","Saudi Arabia","Uruguay"),
  I = c("France","Senegal","Winner FIFA Playoff 2","Norway"),
  J = c("Argentina","Algeria","Austria","Jordan"),
  K = c("Portugal","Winner FIFA Playoff 1","Uzbekistan","Colombia"),
  L = c("England","Croatia","Ghana","Panama")
)

# Map team names to strength scores
get_strength <- function(team_name) {
  s <- teams$strength[teams$team == team_name]
  if (length(s) == 0) return(0)
  return(s[1])
}

simulate_group <- function(group_teams) {
  n <- length(group_teams)
  standings <- data.frame(
    team = group_teams,
    pts = 0, gf = 0, ga = 0, gd = 0,
    stringsAsFactors = FALSE
  )
  
  # Round robin
  for (i in 1:(n-1)) {
    for (j in (i+1):n) {
      tA <- group_teams[i]; tB <- group_teams[j]
      sA <- get_strength(tA); sB <- get_strength(tB)
      
      lA <- exp(MU + 0.3 * (sA - sB))
      lB <- exp(MU + 0.3 * (sB - sA))
      gA <- rpois(1, lA); gB <- rpois(1, lB)
      
      standings$gf[standings$team == tA] <- standings$gf[standings$team == tA] + gA
      standings$ga[standings$team == tA] <- standings$ga[standings$team == tA] + gB
      standings$gf[standings$team == tB] <- standings$gf[standings$team == tB] + gB
      standings$ga[standings$team == tB] <- standings$ga[standings$team == tB] + gA
      
      if (gA > gB) {
        standings$pts[standings$team == tA] <- standings$pts[standings$team == tA] + 3
      } else if (gB > gA) {
        standings$pts[standings$team == tB] <- standings$pts[standings$team == tB] + 3
      } else {
        standings$pts[standings$team == tA] <- standings$pts[standings$team == tA] + 1
        standings$pts[standings$team == tB] <- standings$pts[standings$team == tB] + 1
      }
    }
  }
  
  standings$gd <- standings$gf - standings$ga
  # Sort: pts -> gd -> gf -> random tiebreak
  standings <- standings %>%
    arrange(desc(pts), desc(gd), desc(gf), runif(n()))
  
  return(standings)
}

# =============================================================================
# 5. FULL TOURNAMENT SIMULATOR
# Returns the winner
# =============================================================================

simulate_tournament <- function(penalty_model = "luc") {
  # --- Group Stage ---
  group_results <- list()
  for (grp in names(group_assignments)) {
    group_results[[grp]] <- simulate_group(group_assignments[[grp]])
  }
  
  # Top 2 from each group advance (24 teams)
  # Best 8 third-place teams also advance (total 32 in R32)
  qualifiers <- list()
  thirds <- list()
  
  for (grp in names(group_results)) {
    res <- group_results[[grp]]
    qualifiers[[paste0("1", grp)]] <- res$team[1]
    qualifiers[[paste0("2", grp)]] <- res$team[2]
    thirds[[grp]] <- data.frame(team = res$team[3], pts = res$pts[3],
                                 gd = res$gd[3], gf = res$gf[3])
  }
  
  # Best 8 third place teams
  thirds_df <- bind_rows(thirds, .id = "group") %>%
    arrange(desc(pts), desc(gd), desc(gf)) %>%
    head(8)
  
  best_thirds <- thirds_df$team
  # Assign 3rd place qualifiers to slots based on WC 2026 rules (simplified)
  third_slots <- c("3ABCDF","3CEFHI","3DEIJL","3EHIJK","3AEHIJ","3BEFIJ","3EFGIJ","3CDFGH")
  for (i in seq_along(third_slots)) {
    qualifiers[[third_slots[i]]] <- if (i <= length(best_thirds)) best_thirds[i] else best_thirds[length(best_thirds)]
  }
  
  # --- Knockout Stage ---
  # R32 matchups (from DB match_labels)
  r32_pairs <- list(
    c("2A","2B"), c("1C","2F"), c("1E","3ABCDF"), c("1F","2C"),
    c("2E","2I"), c("1I","3CDFGH"), c("1A","3CEFHI"), c("1L","3EHIJK"),
    c("1G","3AEHIJ"), c("1D","3BEFIJ"), c("1H","2J"), c("2K","2L"),
    c("1B","3EFGIJ"), c("2D","2G"), c("1J","2H"), c("1K","3DEIJL")
  )
  
  get_team <- function(slot) {
    t <- qualifiers[[slot]]
    if (is.null(t)) return("Unknown")
    return(t)
  }
  
  play_ko_round <- function(pairs, penalty_model) {
    winners <- c()
    for (pair in pairs) {
      tA <- get_team(pair[1]); tB <- get_team(pair[2])
      sA <- get_strength(tA); sB <- get_strength(tB)
      result <- simulate_match(sA, sB, penalty_model)
      winners <- c(winners, if (result$winner == "A") tA else tB)
    }
    return(winners)
  }
  
  # R32
  r32_teams <- lapply(r32_pairs, function(p) c(get_team(p[1]), get_team(p[2])))
  r32_winners <- play_ko_round(r32_pairs, penalty_model)
  
  # R16 (winners of R32 pairs match up: W73vsW75, W74vsW77, etc.)
  # Bracket structure from DB: pairs by match number sequence
  r16_pairs_idx <- list(c(1,3),c(2,5),c(4,6),c(7,8),c(11,12),c(9,10),c(14,16),c(13,15))
  r16_teams <- lapply(r16_pairs_idx, function(idx) r32_winners[idx])
  
  r16_winners <- sapply(r16_teams, function(pair) {
    sA <- get_strength(pair[1]); sB <- get_strength(pair[2])
    result <- simulate_match(sA, sB, penalty_model)
    if (result$winner == "A") pair[1] else pair[2]
  })
  
  # QF
  qf_pairs_idx <- list(c(1,2),c(5,6),c(3,4),c(7,8))
  qf_winners <- sapply(qf_pairs_idx, function(idx) {
    pair <- r16_winners[idx]
    sA <- get_strength(pair[1]); sB <- get_strength(pair[2])
    result <- simulate_match(sA, sB, penalty_model)
    if (result$winner == "A") pair[1] else pair[2]
  })
  
  # SF
  sf_pairs_idx <- list(c(1,2),c(3,4))
  sf_winners <- sapply(sf_pairs_idx, function(idx) {
    pair <- qf_winners[idx]
    sA <- get_strength(pair[1]); sB <- get_strength(pair[2])
    result <- simulate_match(sA, sB, penalty_model)
    if (result$winner == "A") pair[1] else pair[2]
  })
  
  # Final
  sA <- get_strength(sf_winners[1]); sB <- get_strength(sf_winners[2])
  final_result <- simulate_match(sA, sB, penalty_model)
  champion <- if (final_result$winner == "A") sf_winners[1] else sf_winners[2]
  finalist <- if (final_result$winner == "A") sf_winners[2] else sf_winners[1]
  
  return(list(champion = champion, finalist = finalist,
               sf_winners = sf_winners, qf_winners = qf_winners))
}

# =============================================================================
# 6. MONTE CARLO: 1,000 SIMULATIONS x 2 PENALTY MODELS
# =============================================================================

N_SIMS <- 1000
cat("Running", N_SIMS, "simulations for each penalty model...\n")

set.seed(2026)
results_luc   <- replicate(N_SIMS, simulate_tournament("luc"),   simplify = FALSE)
set.seed(2026)
results_phong <- replicate(N_SIMS, simulate_tournament("phong"), simplify = FALSE)

champions_luc   <- sapply(results_luc,   function(r) r$champion)
champions_phong <- sapply(results_phong, function(r) r$champion)
finalists_luc   <- sapply(results_luc,   function(r) r$finalist)
finalists_phong <- sapply(results_phong, function(r) r$finalist)

# =============================================================================
# 7. RESULTS SUMMARY
# =============================================================================

cat("\n=== LUC'S MODEL (strength-based penalties) — Top 10 Champions ===\n")
luc_counts <- sort(table(champions_luc), decreasing = TRUE)
print(round(head(luc_counts / N_SIMS * 100, 10), 1))

cat("\n=== PHONG'S MODEL (50-50 penalties) — Top 10 Champions ===\n")
phong_counts <- sort(table(champions_phong), decreasing = TRUE)
print(round(head(phong_counts / N_SIMS * 100, 10), 1))

# Netherlands & Portugal finalist probability
ned_final_luc   <- mean(champions_luc   == "Netherlands" | finalists_luc   == "Netherlands") * 100
por_final_luc   <- mean(champions_luc   == "Portugal"    | finalists_luc   == "Portugal")    * 100
ned_win_luc     <- mean(champions_luc   == "Netherlands") * 100
por_win_luc     <- mean(champions_luc   == "Portugal")    * 100

cat(sprintf("\n=== KEY RESULT (Luc's model) ===\n"))
cat(sprintf("Netherlands win probability:  %.1f%%\n", ned_win_luc))
cat(sprintf("Portugal win probability:     %.1f%%\n", por_win_luc))
cat(sprintf("Netherlands reaches final:    %.1f%%\n", ned_final_luc))
cat(sprintf("Portugal reaches final:       %.1f%%\n", por_final_luc))

# Klement scenario: Netherlands vs Portugal final
ned_por_final_luc <- mean((champions_luc == "Netherlands" & finalists_luc == "Portugal") |
                           (champions_luc == "Portugal" & finalists_luc == "Netherlands")) * 100
cat(sprintf("Klement scenario (NED vs POR final): %.1f%%\n", ned_por_final_luc))

# =============================================================================
# 8. VISUALIZATIONS
# =============================================================================

# --- Plot 1: Champion probability comparison ---
all_teams_sorted <- names(sort(luc_counts, decreasing = TRUE))[1:12]

plot_df <- data.frame(
  team = rep(all_teams_sorted, 2),
  model = rep(c("Luc (strength-based penalties)", "Phong (50-50 penalties)"), each = 12),
  prob = c(
    as.numeric(luc_counts[all_teams_sorted]) / N_SIMS * 100,
    as.numeric(table(champions_phong)[all_teams_sorted]) / N_SIMS * 100
  )
) %>% mutate(prob = ifelse(is.na(prob), 0, prob))

plot_df$team <- factor(plot_df$team, levels = rev(all_teams_sorted))

p1 <- ggplot(plot_df, aes(x = team, y = prob, fill = model)) +
  geom_col(position = "dodge", width = 0.7) +
  coord_flip() +
  scale_fill_manual(values = c("#E87722","#003DA5")) +
  labs(
    title = "World Cup 2026: Predicted Champion Probabilities",
    subtitle = paste0("Based on ", N_SIMS, " Monte Carlo simulations"),
    x = NULL, y = "Win Probability (%)",
    fill = "Penalty Model"
  ) +
  theme_minimal(base_size = 13) +
  theme(legend.position = "bottom",
        plot.title = element_text(face = "bold"),
        panel.grid.minor = element_blank())

ggsave("plots/champion_probabilities.png", p1, width = 10, height = 7, dpi = 150)
cat("Saved plots/champion_probabilities.png\n")

# --- Plot 2: Netherlands & Portugal journey probability ---
top10 <- names(head(luc_counts, 10))

journey_df <- data.frame(
  team = top10,
  win = as.numeric(luc_counts[top10]) / N_SIMS * 100,
  final = sapply(top10, function(t) mean(champions_luc == t | finalists_luc == t) * 100),
  sf = sapply(top10, function(t) {
    mean(sapply(results_luc, function(r) t %in% r$sf_winners)) * 100
  }),
  qf = sapply(top10, function(t) {
    mean(sapply(results_luc, function(r) t %in% r$qf_winners)) * 100
  })
)

journey_long <- journey_df %>%
  pivot_longer(cols = c(qf, sf, final, win), names_to = "stage", values_to = "prob") %>%
  mutate(stage = factor(stage, levels = c("qf","sf","final","win"),
                        labels = c("Quarterfinal","Semifinal","Final","Champion")))

journey_long$team <- factor(journey_long$team, levels = rev(top10))

p2 <- ggplot(journey_long, aes(x = team, y = prob, fill = stage)) +
  geom_col(position = "dodge", width = 0.75) +
  coord_flip() +
  scale_fill_manual(values = c("#d4e6f1","#85c1e9","#2980b9","#1a5276")) +
  labs(
    title = "Tournament Journey Probabilities (Luc's Model)",
    subtitle = "How far does each team get?",
    x = NULL, y = "Probability (%)", fill = "Stage"
  ) +
  theme_minimal(base_size = 13) +
  theme(legend.position = "bottom",
        plot.title = element_text(face = "bold"),
        panel.grid.minor = element_blank())

ggsave("plots/tournament_journey.png", p2, width = 10, height = 7, dpi = 150)
cat("Saved plots/tournament_journey.png\n")

# --- Plot 3: Luc vs Phong penalty model difference ---
diff_df <- data.frame(
  team = names(luc_counts)[1:15],
  luc_pct   = as.numeric(luc_counts[names(luc_counts)[1:15]]) / N_SIMS * 100,
  phong_pct = sapply(names(luc_counts)[1:15], function(t) {
    v <- phong_counts[t]; if(is.na(v)) 0 else as.numeric(v) / N_SIMS * 100
  })
) %>% mutate(diff = luc_pct - phong_pct)

diff_df$team <- factor(diff_df$team, levels = diff_df$team[order(diff_df$diff)])

p3 <- ggplot(diff_df, aes(x = team, y = diff, fill = diff > 0)) +
  geom_col(width = 0.7) +
  coord_flip() +
  geom_hline(yintercept = 0, linewidth = 0.5) +
  scale_fill_manual(values = c("#e74c3c","#27ae60"), guide = "none") +
  labs(
    title = "Impact of Penalty Model on Win Probability",
    subtitle = "Luc's model minus Phong's model (percentage points)",
    x = NULL, y = "Difference (pp)"
  ) +
  theme_minimal(base_size = 13) +
  theme(plot.title = element_text(face = "bold"),
        panel.grid.minor = element_blank())

ggsave("plots/penalty_model_comparison.png", p3, width = 10, height = 7, dpi = 150)
cat("Saved plots/penalty_model_comparison.png\n")

cat("\n=== ALL DONE ===\n")
