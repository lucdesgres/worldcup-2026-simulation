# World Cup 2026 Monte Carlo Simulation

A Monte Carlo simulation of the World Cup 2026 tournament, built with Phong Nguyen for a university project. It started from a disagreement: an economist's model had correctly predicted the last three World Cup winners and was picking the Netherlands for 2026. Luc thought that streak meant something. Phong wasn't convinced one analyst's model was proof of anything, so we built our own to check.

## The Question

Joachim Klement had correctly predicted Germany 2014, France 2018, and Argentina 2022, and was picking a Netherlands vs. Portugal final for 2026. We wanted to see whether a transparent, from-scratch model would back that up, or land somewhere else entirely.

## Method

**Team strength** is a composite score combining three z-scored inputs. The z-scores are computed over the team table in the script, which has 63 rows including teams that did not qualify and six playoff placeholders:

Composite Strength = 0.40 × z(Elo) + 0.30 × z(Market Value) + 0.30 × z(Form)

- FIFA world ranking points, an Elo-based rating (the script calls this column `elo`)
- Total squad market value from Transfermarkt, as a proxy for individual player quality
- Points per game over the last 10 international matches, as a proxy for current form

**Match outcomes** are simulated with a Poisson goal model. Each team's expected goals (λ) depend on the strength difference, with a base rate of 1.3 goals per team per match. The 0.3 below and the strength weights are assumptions, not fitted to data:

λ = exp(μ + 0.3 × (strength_A − strength_B)), where μ = log(1.3)

If a knockout match is level after 90 minutes, 30 minutes of extra time are simulated at a proportionally scaled rate. If it's still level, it goes to penalties, and this is where Luc and Phong disagreed again: Phong modeled penalties as a pure 50/50 coin flip, arguing shootouts are essentially random. Luc modeled them as strength-based, using a logistic function of the strength difference, arguing stronger teams hold their nerve better under pressure. The script runs both versions so we could compare the effect directly rather than argue about it.

**The full tournament** (group stage through final) is simulated 1,000 times for each penalty model, recording the champion and finalist of each run.

## Results

France was the favourite under both penalty models: 24.5% with strength-based shootouts and 19.2% with 50/50 shootouts (1,000 runs each, as in the charts).

![Champion probabilities](plots/champion_probabilities.png)

Much of that gap is simulation noise. Running the same script with 10,000 runs gives France 22.2% and 20.2%, so the shootout assumption moves the favourite by about 2 points. With 1,000 runs the standard error on a 25% estimate is about 1.4 points, so small differences should not be read as real. The Netherlands came out at about 2% either way.

![Penalty model comparison](plots/penalty_model_comparison.png)

Klement's scenario, a Netherlands vs. Portugal final, appeared in about 0.2% of runs. Any one specific final is unlikely, so this alone does not test his method.

**What happened:** Spain won the tournament. This model's favourite was France, and it gave Spain about 12%. One tournament neither confirms nor rejects a probability forecast.

## Comparison to Other Sources

| Source | Method | Predicted Winner |
|---|---|---|
| Groll et al. (2026) | Bivariate Poisson + machine learning | Spain |
| Opta Supercomputer (2026) | Proprietary simulation, 25,000 runs | Spain |
| Klement (2026) | Economic and demographic variables | Netherlands |
| This model | Poisson + Monte Carlo, 1,000 runs | France |

This model blends Elo with market value and recent form, runs two shootout assumptions side by side, and keeps every assumption visible in one script.

## Limitations

- Cabo Verde is in Group H but missing from the team table, so the script gives it a strength of 0 (about average), which likely overrates it.
- Six playoff places are modelled as generic weak placeholder teams.
- Of 57 named teams, 25 had no market value and 14 no form figure. These were filled with the median.
- The eight best third-placed teams are slotted into the knockout bracket by rank, not by the official group-letter rules.

- Player injuries aren't modeled. A single injury to a key player can shift a team's real odds meaningfully, and this model has no way to account for that.
- The Poisson model assumes a constant scoring rate throughout a match, but knockout football often doesn't work that way (teams parking the bus, resting players once ahead).
- Only 23 World Cups have ever been played, so any model calibrated on World Cup specifically is working with a small sample and real estimation uncertainty.
- Form (PPG) is fixed at the start of the simulation and doesn't update as the tournament progresses, so it can't capture a team gaining or losing momentum mid-tournament.

## Files

- `R/wc2026_simulation.R` — the full simulation script: team data, composite strength calculation, Poisson match simulator, group stage and knockout bracket logic, and the 1,000-run Monte Carlo loop for both penalty models
- `plots/champion_probabilities.png` — win probability by team, both penalty models
- `plots/penalty_model_comparison.png` — the difference in win probability between the two penalty models, team by team

## Data Sources

- FIFA/Coca-Cola Men's World Ranking ([inside.fifa.com](https://inside.fifa.com/fifa-world-ranking/men))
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
