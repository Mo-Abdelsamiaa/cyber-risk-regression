# =====================================================================
# 01_generate_data.R
# Generates a SYNTHETIC dataset for the Cyber Attack Risk Prediction project.
# Output: cyber_risk_data.csv  (500 rows)
#
# Why synthetic? No ready dataset was provided, so we simulate network
# activity using a KNOWN formula + random noise. This lets us say in the
# report: "we know the true relationship, and the regression recovers it".
# =====================================================================

set.seed(2026)          # makes the random numbers reproducible (same data every run)
n <- 500                # number of observations (network activity records)

# ---- 1) Simulate the four predictors ---------------------------------
Failed_Logins       <- rpois(n, lambda = 15)                 # count data -> Poisson
Traffic_Volume      <- round(rgamma(n, shape = 5, rate = 0.01), 1)  # Mbps, right-skewed, mean ~500
Suspicious_Requests <- rpois(n, lambda = 8)
Unusual_IPs         <- rpois(n, lambda = 3)

# ---- 2) Build the TRUE risk score (the "hidden rule") ----------------
# Risk = 5 + 0.6*FailedLogins + 0.02*Traffic + 1.2*SuspReq + 2.5*UnusualIPs
#        + 0.0015*FailedLogins*Traffic   <- the INTERACTION term
#        + random noise
# Meaning: failed logins are dangerous, but MORE dangerous when traffic is high.
noise <- rnorm(n, mean = 0, sd = 6)

Risk_Score <- 5 +
  0.6    * Failed_Logins +
  0.02   * Traffic_Volume +
  1.2    * Suspicious_Requests +
  2.5    * Unusual_IPs +
  0.0015 * Failed_Logins * Traffic_Volume +
  noise

# Risk score must stay between 0 and 100
Risk_Score <- round(pmin(pmax(Risk_Score, 0), 100), 1)

# ---- 3) Save ----------------------------------------------------------
df <- data.frame(Failed_Logins, Traffic_Volume, Suspicious_Requests,
                 Unusual_IPs, Risk_Score)

write.csv(df, "cyber_risk_data.csv", row.names = FALSE)

cat("Dataset saved: cyber_risk_data.csv\n")
print(summary(df))
