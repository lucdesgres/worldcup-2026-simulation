# World Cup 2026 Monte Carlo Simulation

A Monte Carlo simulation of the World Cup 2026 tournament, built with Phong Nguyen for a university project. It started from a disagreement: an economist's model had correctly predicted the last three World Cup winners and was picking the Netherlands for 2026. Luc thought that streak meant something. Phong wasn't convinced one analyst's model was proof of anything, so we built our own to check.

## The Question

Joachim Klement had correctly predicted Germany 2014, France 2018, and Argentina 2022, and was picking a Netherlands vs. Portugal final for 2026. We wanted to see whether a transparent, from-scratch model would back that up, or land somewhere else entirely.

## Method

**Team strength** is a composite score for all 48 teams in the tournament, combining three z-scored inputs:

Composite Strength = 0.40 × z(Elo) + 0.30 × z(Market Value) + 0.30 × z(Form)

- Elo rating from World Football Elo Ratings (historical results, weighted by opponent strength)
- Total squad market value from Transfermarkt, as a proxy for individual player quality
- Points per game over the last 10 international matches, as a proxy for current form

**Match outcomes** are simulated with a Poisson goal model. Each team's expected goals (λ) depend on the strength difference between the two sides, calibrated to a World Cup average of about 1.3 goals per team per match:

λ = exp(μ + 0.3 × (strength_A − strength_B)), where μ = log(1.3)

If a knockout match is level after 90 minutes, 30 minutes of extra time are simulated at a proportionally scaled rate. If it's still level, it goes to penalties, and this is where Luc and Phong disagreed again: Phong modeled penalties as a pure 50/50 coin flip, arguing shootouts are essentially random. Luc modeled them as strength-based, using a logistic function of the strength difference, arguing stronger teams hold their nerve better under pressure. The script runs both versions so we could compare the effect directly rather than argue about it.

**The full tournament** (group stage through final) is simulated 1,000 times for each penalty model, recording the champion and finalist of each run.

## Results

France came out as the clear favorite in both penalty models, at roughly 24 to 25% to win the tournament.

![Champion probabilities](plots/champion_probabilities.png)

The penalty model barely changed the overall picture. A 50/50 shootout model helps weaker teams by a percentage point or two at the expense of the top favorites, but it doesn't flip the outcome. The Netherlands came out at around 2% either way.

![Penalty model comparison](plots/penalty_model_comparison.png)

Klement's specific scenario, a Netherlands vs. Portugal final, only showed up in about 0.2% of our simulations. Phong was right to be skeptical.

## Comparison to Other Sources

| Source | Method | Predicted Winner |
|---|---|---|
| Groll et al. (2026) | Bivariate Poisson + machine learning | Spain |
| Opta Supercomputer (2026) | Proprietary simulation, 25,000 runs | Spain |
| Klement (2026) | Economic and demographic variables | Netherlands |
| This model | Poisson + Monte Carlo, 1,000 runs | France |

The main methodological differences: most published models rely on Elo alone, while this one blends Elo with market value and recent form. The dual penalty model (50/50 vs. strength-based) is something we haven't seen elsewhere. And where Groll et al. use eight years of data with machine learning, this model is intentionally simpler and fully transparent, every assumption is visible in the script rather than learned by a black box.

## Limitations

- Player injuries aren't modeled. A single injury to a key player can shift a team's real odds meaningfully, and this model has no way to account for that.
- The Poisson model assumes a constant scoring rate throughout a match, but knockout football often doesn't work that way (teams parking the bus, resting players once ahead).
- Only 23 World Cups have ever been played, so any model calibrated on World Cup specifically is working with a small sample and real estimation uncertainty.
- Form (PPG) is fixed at the start of the simulation and doesn't update as the tournament progresses, so it can't capture a team gaining or losing momentum mid-tournament.

## Files

- `R/wc2026_simulation.R` — the full simulation script: team data, composite strength calculation, Poisson match simulator, group stage and knockout bracket logic, and the 1,000-run Monte Carlo loop for both penalty models
- `plots/champion_probabilities.png` — win probability by team, both penalty models
- `plots/penalty_model_comparison.png` — the difference in win probability between the two penalty models, team by team

## Data Sources

- World Football Elo Ratings ([eloratings.net](https://www.eloratings.net))
- International match results ([github.com/martj42/international_results](https://github.com/martj42/international_results))
- Squad market values ([Transfermarkt](https://www.transfermarkt.com))
- World Cup 2026 fixtures and bracket (Kaggle)

## References

- Maher, M.J. (1982). Modelling association football scores. *Statistica Neerlandica*, 36(3), 109–118.
- Dixon, M.J. & Coles, S.G. (1997). Modelling association football scores and inefficiencies in the football betting market. *Applied Statistics*, 46(2), 265–280.
- Groll, A., Hvattum, L.M., Zeileis, A. et al. (2026). Forecasting the FIFA World Cup 2026.
- Opta Analyst (2026). World Cup 2026 Supercomputer Predictions.
- Klement, J. (2026). Who Will Win the World Cup 2026?

## Credits

Built by Luc Desgres and Phong Nguyen for a university project.
