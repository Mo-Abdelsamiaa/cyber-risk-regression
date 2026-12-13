# =====================================================================
# 02_analysis.R
# Full statistical analysis: EDA -> models -> VIF -> diagnostics -> comparison
# Run after 01_generate_data.R. Plots are saved in the "plots" folder.
# =====================================================================

# install.packages(c("ggplot2", "car"))   # run once if not installed
library(ggplot2)
library(car)

df <- read.csv("cyber_risk_data.csv")
dir.create("plots", showWarnings = FALSE)

# ---------------------------------------------------------------------
# PART A: Exploratory Data Analysis (describe the data)
# ---------------------------------------------------------------------
str(df)
summary(df)
colSums(is.na(df))                       # any missing values?

# Distribution of the outcome
p1 <- ggplot(df, aes(Risk_Score)) +
  geom_histogram(bins = 30, fill = "steelblue", color = "white") +
  labs(title = "Distribution of Risk Score", x = "Risk Score (0-100)", y = "Count") +
  theme_minimal()
ggsave("plots/01_risk_hist.png", p1, width = 6, height = 4)

# Scatter plots: each predictor vs Risk_Score
vars <- c("Failed_Logins", "Traffic_Volume", "Suspicious_Requests", "Unusual_IPs")
for (v in vars) {
  p <- ggplot(df, aes(.data[[v]], Risk_Score)) +
    geom_point(alpha = 0.4, color = "steelblue") +
    geom_smooth(method = "lm", color = "red", se = FALSE) +
    labs(title = paste("Risk Score vs", v), x = v, y = "Risk Score") +
    theme_minimal()
  ggsave(paste0("plots/02_scatter_", v, ".png"), p, width = 6, height = 4)
}

# Correlation matrix
cor_mat <- round(cor(df), 2)
print(cor_mat)
cor_df <- as.data.frame(as.table(cor_mat))
p2 <- ggplot(cor_df, aes(Var1, Var2, fill = Freq)) +
  geom_tile() +
  geom_text(aes(label = Freq)) +
  scale_fill_gradient2(low = "blue", mid = "white", high = "red", limits = c(-1, 1)) +
  labs(title = "Correlation Matrix", x = "", y = "") +
  theme_minimal() + theme(axis.text.x = element_text(angle = 30, hjust = 1))
ggsave("plots/03_correlation.png", p2, width = 7, height = 5)

# ---------------------------------------------------------------------
# PART B: Models
# ---------------------------------------------------------------------
# Model 1: Multiple Linear Regression (the equation given in the project)
m_base <- lm(Risk_Score ~ Failed_Logins + Traffic_Volume +
               Suspicious_Requests + Unusual_IPs, data = df)

# Model 2: same + interaction between Failed_Logins and Traffic_Volume
#   (Failed_Logins * Traffic_Volume  =  both main effects + their product)
m_int <- lm(Risk_Score ~ Failed_Logins * Traffic_Volume +
              Suspicious_Requests + Unusual_IPs, data = df)

cat("\n===== Model 1: Multiple Linear Regression =====\n")
print(summary(m_base))
cat("\n===== Model 2: With Interaction =====\n")
print(summary(m_int))
cat("\n95% confidence intervals (Model 2):\n")
print(confint(m_int))

# ---------------------------------------------------------------------
# PART C: Multicollinearity (VIF)  -> VIF < 5 is OK, > 10 is a problem
# ---------------------------------------------------------------------
cat("\nVIF - Model 1:\n")
print(vif(m_base))

# For the interaction model, VIF of main effects is inflated by construction.
# Standard fix: center the variables first.
df_c <- df
df_c$Failed_Logins  <- df$Failed_Logins  - mean(df$Failed_Logins)
df_c$Traffic_Volume <- df$Traffic_Volume - mean(df$Traffic_Volume)
m_int_c <- lm(Risk_Score ~ Failed_Logins * Traffic_Volume +
                Suspicious_Requests + Unusual_IPs, data = df_c)
cat("\nVIF - Model 2 (centered variables):\n")
print(vif(m_int_c))

# ---------------------------------------------------------------------
# PART D: Which model is better?
# ---------------------------------------------------------------------
cat("\nF-test (is the interaction statistically useful?):\n")
print(anova(m_base, m_int))

rmse <- function(m, d) sqrt(mean((d$Risk_Score - predict(m, d))^2))

# Train / test split (80% / 20%) -> honest evaluation on unseen data
set.seed(1)
idx   <- sample(seq_len(nrow(df)), size = 0.8 * nrow(df))
train <- df[idx, ]
test  <- df[-idx, ]
t1 <- lm(formula(m_base), train)
t2 <- lm(formula(m_int),  train)

comparison <- data.frame(
  Model       = c("Multiple Regression", "With Interaction"),
  Adj_R2      = c(summary(m_base)$adj.r.squared, summary(m_int)$adj.r.squared),
  RMSE_train  = c(rmse(m_base, df), rmse(m_int, df)),
  RMSE_test   = c(rmse(t1, test), rmse(t2, test)),
  AIC         = c(AIC(m_base), AIC(m_int))
)
cat("\nModel comparison:\n")
print(comparison, digits = 4)
write.csv(comparison, "model_comparison.csv", row.names = FALSE)

# ---------------------------------------------------------------------
# PART E: Diagnostics (are the regression assumptions OK?)
# ---------------------------------------------------------------------
diag_df <- data.frame(fitted = fitted(m_int), resid = resid(m_int))

p3 <- ggplot(diag_df, aes(fitted, resid)) +
  geom_point(alpha = 0.4) + geom_hline(yintercept = 0, color = "red") +
  labs(title = "Residuals vs Fitted (should look like random cloud)",
       x = "Fitted", y = "Residuals") + theme_minimal()
ggsave("plots/04_resid_vs_fitted.png", p3, width = 6, height = 4)

p4 <- ggplot(diag_df, aes(sample = resid)) +
  stat_qq() + stat_qq_line(color = "red") +
  labs(title = "Normal Q-Q (points should follow the line)") + theme_minimal()
ggsave("plots/05_qq.png", p4, width = 6, height = 4)

cat("\nShapiro-Wilk normality test of residuals:\n")
print(shapiro.test(resid(m_int)))
cat("\nBreusch-Pagan style test for constant variance (car::ncvTest):\n")
print(ncvTest(m_int))

cat("\nDone. Plots saved in the 'plots' folder.\n")
