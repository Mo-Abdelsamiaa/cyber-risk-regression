# Cyber Attack Risk Prediction: A Multiple Regression Study

A Modern Regression course project. It fits multiple linear regression models to
simulated network-activity records to estimate a cyber attack risk score on a
0-100 scale, compares a main-effects model against one that adds an interaction
term, and wraps the result in a Shiny app where you can move the inputs and watch
the predicted score, its 95% prediction interval and its risk category change.

The dataset is synthetic: it is generated from a known formula plus random noise.
That makes the project checkable. We are not only asking whether the model fits,
but whether it recovers the rule that produced the data.

## Contents

| File | What it is |
| --- | --- |
| `01_generate_data.R` | Simulates the 500-row dataset and writes `cyber_risk_data.csv` |
| `02_analysis.R` | Full analysis: EDA, two models, VIF, model comparison, diagnostics, figures |
| `app.R` | Shiny app: interactive risk prediction, data explorer, model statistics |
| `cyber_risk_data.csv` | The dataset used throughout (500 rows, 5 columns) |
| `model_comparison.csv` | Model comparison table written by `02_analysis.R` |
| `images/` | Screenshots of the running app |

## Data

Each row is one simulated period of network activity. There are 500 rows and no
missing values.

| Variable | Meaning | Range in data | Mean (SD) |
| --- | --- | --- | --- |
| `Failed_Logins` | Failed login attempts (count) | 5 to 28 | 15.17 (3.97) |
| `Traffic_Volume` | Network traffic volume (Mbps) | 75.9 to 1177.9 | 492.13 (216.09) |
| `Suspicious_Requests` | Suspicious requests (count) | 0 to 16 | 7.85 (2.79) |
| `Unusual_IPs` | Unusual IP addresses contacted (count) | 0 to 9 | 3.04 (1.71) |
| `Risk_Score` | Outcome: composite risk score, 0-100 | 24.1 to 93.3 | 51.89 (13.15) |

`01_generate_data.R` builds the predictors from Poisson and gamma draws
(`set.seed(2026)`, so the same data is produced on every run) and then applies a
known rule:

```
Risk_Score = 5
           + 0.6    * Failed_Logins
           + 0.02   * Traffic_Volume
           + 1.2    * Suspicious_Requests
           + 2.5    * Unusual_IPs
           + 0.0015 * Failed_Logins * Traffic_Volume   # interaction
           + noise ~ Normal(0, 6)
```

The score is then clipped to 0-100. No row actually hits either bound, so the
clipping never fires in this sample.

Two things follow from the design. First, the interaction is built in: failed
logins are meant to be more dangerous when traffic is high. Second, we know the
true coefficients, so the fitted model can be compared against them.

## Modelling approach

1. **Exploratory analysis.** Histogram of the outcome, scatter plots of each
   predictor against `Risk_Score` with a fitted line, and a correlation matrix.
2. **Model 1, multiple linear regression.** `Risk_Score` on the four main
   effects. This is the equation stated in the project brief.
3. **Model 2, interaction model.** Model 1 plus `Failed_Logins * Traffic_Volume`.
4. **Multicollinearity.** Variance inflation factors for Model 1. For Model 2 the
   VIFs of the main effects are inflated by construction, so the predictors are
   centred and the model refitted to confirm the problem disappears.
5. **Model comparison.** A nested F-test (is the interaction worth its extra
   parameter?), adjusted R-squared, AIC, and an 80/20 train/test split so the
   models are also scored on rows they were not fitted on.
6. **Diagnostics.** Residuals vs fitted, a normal Q-Q plot, a Shapiro-Wilk test
   on the residuals, and `car::ncvTest` for constant variance.

## Results

Model comparison, as written to `model_comparison.csv`:

| Model | Adj R² | RMSE (train) | RMSE (holdout) | AIC |
| --- | --- | --- | --- | --- |
| Multiple regression | 0.7893 | 6.008 | 5.723 | 3224.0 |
| With interaction | 0.7943 | 5.930 | 5.687 | 3213.0 |

Interaction model, coefficients with 95% confidence intervals:

| Term | Estimate | 95% CI |
| --- | --- | --- |
| (Intercept) | 2.13 | -3.28 to 7.55 |
| `Failed_Logins` | 0.756 | 0.431 to 1.080 |
| `Traffic_Volume` | 0.0260 | 0.0163 to 0.0357 |
| `Suspicious_Requests` | 1.223 | 1.035 to 1.411 |
| `Unusual_IPs` | 2.425 | 2.118 to 2.732 |
| `Failed_Logins:Traffic_Volume` | 0.00115 | 0.00052 to 0.00177 |

What the analysis supports:

- **All four indicators carry signal.** Each is significant at p < 0.001 in
  Model 1, and the model explains about 79% of the variance in the risk score
  (Adj R² 0.7893).
- **Traffic volume is the strongest single driver.** It correlates 0.70 with the
  risk score, and a one standard deviation move (216 Mbps) is worth about 9.3
  risk points, against 5.2 for failed logins, 4.1 for unusual IPs and 3.4 for
  suspicious requests.
- **The interaction is real but small.** The nested F-test gives
  F(1, 494) = 12.96, p = 0.00035, and the interaction coefficient is positive
  with a confidence interval that excludes zero. Each extra failed login is worth
  about 1.0 risk points at low traffic (249 Mbps) and about 1.7 points at high
  traffic (790 Mbps).
- **The gain in fit is modest.** Adj R² rises from 0.789 to 0.794, holdout RMSE
  falls from 5.72 to 5.69, and AIC drops by 11. The interaction improves the
  model, but the four main effects do most of the work.
- **Multicollinearity is not a problem once handled.** VIFs in Model 1 are all
  about 1.00. In the uncentred interaction model they reach 15.9 for traffic and
  20.1 for the product term; after centring every VIF is below 1.02.
- **The regression assumptions hold.** Residuals show no pattern against fitted
  values, the Q-Q plot is close to the line, Shapiro-Wilk gives W = 0.998,
  p = 0.71, and `ncvTest` finds no evidence of non-constant variance (p > 0.05).
- **The model recovers the generating rule.** Every true coefficient from
  `01_generate_data.R` falls inside the fitted model's 95% confidence interval.
  The comparison is in the table below.

### Estimated coefficients against the true generating rule

| Term | True value | Estimated | Inside the 95% CI? |
| --- | --- | --- | --- |
| `Failed_Logins` | 0.6 | 0.756 | yes |
| `Traffic_Volume` | 0.02 | 0.0260 | yes |
| `Suspicious_Requests` | 1.2 | 1.223 | yes |
| `Unusual_IPs` | 2.5 | 2.425 | yes |
| `Failed_Logins:Traffic_Volume` | 0.0015 | 0.00115 | yes |

That is the point of simulating from a known rule: the estimates land near the
values that generated the data, which is what a correctly specified model should do.

## Requirements

- R 4.0 or later (RStudio optional but convenient, especially for `app.R`)
- R packages: `ggplot2`, `car`, `shiny`

```r
install.packages(c("ggplot2", "car", "shiny"))
```

## How to run

Open the project folder as your working directory, then run the scripts in order.

```r
# 1. Build the dataset (writes cyber_risk_data.csv)
source("01_generate_data.R")

# 2. Run the analysis. Prints all statistics to the console and writes
#    model_comparison.csv plus figures into plots/
source("02_analysis.R")

# 3. Launch the app
shiny::runApp()
```

`app.R` fits both models at startup. If `cyber_risk_data.csv` is missing it calls
`01_generate_data.R` itself, so step 3 also works on a clean checkout.

In RStudio you can equally open `app.R` and click **Run App**.

## A note on the numbers

The statistics in the tables above come from running the scripts on the included
`cyber_risk_data.csv`. Adjusted R², AIC, the coefficients, the F-test and the VIFs
are deterministic: re-running reproduces them exactly. The holdout RMSE depends on
the random 80/20 split, which is fixed with `set.seed(1)` in `02_analysis.R`, so it
is reproducible too, though it will shift if you change the seed. Note that the
model comparison inside the app reports in-sample RMSE, while
`model_comparison.csv` reports both in-sample and holdout RMSE.

## Screenshots

All four are from the running app with the default inputs (15 failed logins,
500 Mbps, 8 suspicious requests, 3 unusual IPs).

**Risk Prediction tab.** Sliders, the predicted score (52.1 out of 100, Medium)
with its 95% prediction interval (40.4 to 63.9), the risk-level gauge, the
per-factor breakdown and the what-if curve.

![Risk Prediction tab](images/app-prediction.png)

**Contributions and overall importance.** How much each indicator pushes the
current score above or below average, how the score climbs with failed logins at
low, current and high traffic, and the fixed ranking of predictors by the effect
of a one standard deviation move.

![Contributions and variable importance](images/app-importance.png)

**Data Explorer tab.** A predictor against the risk score with a fitted line and
confidence band, and a preview of the dataset rows.

![Data Explorer tab](images/app-data-explorer.png)

**Model and Statistics tab.** The interaction model's regression summary
(coefficients, Adjusted R-squared 0.7943, F-statistic), with the residuals vs
fitted and normal Q-Q diagnostic plots.

![Model and statistics tab](images/app-model-stats.png)

## Limitations

- **The data is simulated.** These are not real network logs, and the risk score
  is a constructed index rather than a measured outcome. Nothing here should be
  read as a validated security model.
- **Association is not causation.** The coefficients describe how the score moves
  with each indicator in this sample, not what would happen if a network operator
  changed them.
- **The risk bands are arbitrary.** Low below 30, Medium 30 to 60, High above 60
  are presentation choices, not clinical or industry cut-offs.
- **The app allows extrapolation.** Its sliders go to 60 failed logins, 1500 Mbps,
  30 suspicious requests and 15 unusual IPs, all beyond the ranges in the training
  data (28, 1178, 16 and 9). Predictions near the ends of the sliders are
  extrapolations and should be treated with caution.
- **One dataset, one seed.** The conclusions are about this simulation. A different
  seed would give slightly different coefficients, though the structure would hold.

## License

Course project, shared for reference. No license file is included; add one if you
want others to reuse the code.
