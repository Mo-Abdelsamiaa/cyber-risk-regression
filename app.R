# =====================================================================
# app.R  -  AI-Based Cyber Attack Risk Prediction System (Shiny)
# Run: open in RStudio and click "Run App"
# Needs: shiny, ggplot2, car      (install.packages(c("shiny","ggplot2","car")))
# =====================================================================
library(shiny)
library(ggplot2)
library(car)

# ---- Load data (generate it automatically if missing) -----------------
if (!file.exists("cyber_risk_data.csv")) source("01_generate_data.R")
df <- read.csv("cyber_risk_data.csv")

# ---- Fit the two models once, when the app starts ---------------------
m_base <- lm(Risk_Score ~ Failed_Logins + Traffic_Volume +
               Suspicious_Requests + Unusual_IPs, data = df)
m_int  <- lm(Risk_Score ~ Failed_Logins * Traffic_Volume +
               Suspicious_Requests + Unusual_IPs, data = df)

# ---- Helpers -----------------------------------------------------------
risk_category <- function(score) {
  if (score < 30) "Low" else if (score < 60) "Medium" else "High"
}
risk_color <- function(cat) {
  switch(cat, Low = "#2e9e5b", Medium = "#e6a700", High = "#d64545")
}
rmse <- function(m) sqrt(mean(resid(m)^2))

comparison <- data.frame(
  Model  = c("Multiple Regression", "With Interaction"),
  Adj_R2 = round(c(summary(m_base)$adj.r.squared, summary(m_int)$adj.r.squared), 4),
  RMSE   = round(c(rmse(m_base), rmse(m_int)), 3),
  AIC    = round(c(AIC(m_base), AIC(m_int)), 1)
)

# ---- Overall variable importance --------------------------------------
# Effect of a "typical move" (+1 standard deviation) of each predictor on the
# risk score, holding the others fixed. This puts all predictors on the same
# scale so they can be compared fairly (raw coefficients cannot, because the
# units differ: Mbps vs. counts).
pred_names <- c("Failed_Logins", "Traffic_Volume", "Suspicious_Requests", "Unusual_IPs")
importance_df <- data.frame(
  Variable = gsub("_", " ", pred_names),
  Effect   = as.numeric(coef(m_base)[pred_names]) * sapply(df[pred_names], sd)
)

nice_names <- c(Failed_Logins = "Failed Logins",
                Traffic_Volume = "Traffic Volume",
                Suspicious_Requests = "Suspicious Requests",
                Unusual_IPs = "Unusual IPs",
                "Failed_Logins:Traffic_Volume" = "Logins x Traffic (interaction)")

# =====================================================================
# UI
# =====================================================================
ui <- fluidPage(
  tags$head(tags$style(HTML("
    body { background:#f4f6f9; }
    .big-score { font-size:64px; font-weight:700; line-height:1; }
    .card { background:white; border-radius:10px; padding:18px;
            box-shadow:0 1px 4px rgba(0,0,0,.12); margin-bottom:15px; }
    .cat-badge { display:inline-block; padding:6px 18px; border-radius:20px;
                 color:white; font-weight:600; font-size:20px; }
  "))),
  titlePanel("Cyber Attack Risk Prediction System"),
  
  tabsetPanel(
    # ---------------- Tab 1: Prediction ----------------
    tabPanel("Risk Prediction",
             br(),
             sidebarLayout(
               sidebarPanel(width = 4,
                            h4("Network indicators"),
                            sliderInput("fl",  "Failed Logins (count)",
                                        min = 0, max = 60, value = 15, step = 1),
                            sliderInput("tv",  "Traffic Volume (Mbps)",
                                        min = 0, max = 1500, value = 500, step = 10),
                            sliderInput("sr",  "Suspicious Requests (count)",
                                        min = 0, max = 30, value = 8, step = 1),
                            sliderInput("uip", "Unusual IP Addresses (count)",
                                        min = 0, max = 15, value = 3, step = 1),
                            hr(),
                            checkboxInput("use_int", "Use model with interaction (Logins x Traffic)", TRUE),
                            helpText("Tip: with the interaction ON, failed logins become more
                    dangerous when traffic is high."),
                            actionButton("reset", "Reset to average values")
               ),
               mainPanel(width = 8,
                         fluidRow(
                           column(5, div(class = "card",
                                         h4("Predicted Risk Score"),
                                         uiOutput("score_box"))),
                           column(7, div(class = "card",
                                         h4("Risk level"),
                                         plotOutput("gauge", height = "110px")))
                         ),
                         fluidRow(
                           column(6, div(class = "card",
                                         h4("Why this score? (current inputs)"),
                                         helpText("How much each indicator pushes THIS score above/below the average activity."),
                                         plotOutput("contrib", height = "270px"))),
                           column(6, div(class = "card",
                                         h4("What-if: Failed Logins vs Risk"),
                                         helpText("Other inputs fixed. Compare low / current / high traffic."),
                                         plotOutput("curve", height = "270px")))
                         ),
                         fluidRow(
                           column(12, div(class = "card",
                                          h4("Overall variable importance"),
                                          helpText("Which predictor matters most in general? Each bar shows how many
                        risk points the score changes when that indicator moves by one
                        typical amount (+1 standard deviation), other inputs fixed.
                        This does not depend on the sliders."),
                                          plotOutput("importance", height = "230px")))
                         )
               )
             )
    ),
    
    # ---------------- Tab 2: Data explorer ----------------
    tabPanel("Data Explorer",
             br(),
             fluidRow(
               column(6, div(class = "card", h4("Risk Score distribution"),
                             plotOutput("hist", height = "300px"))),
               column(6, div(class = "card", h4("Correlation matrix"),
                             plotOutput("corr", height = "300px")))
             ),
             fluidRow(
               column(12, div(class = "card",
                              selectInput("xvar", "Choose a predictor to plot against Risk Score:",
                                          choices = names(df)[1:4]),
                              plotOutput("scatter", height = "320px")))
             ),
             div(class = "card", h4("Dataset (first rows)"), tableOutput("head"))
    ),
    
    # ---------------- Tab 3: Model & statistics ----------------
    tabPanel("Model & Statistics",
             br(),
             fluidRow(
               column(6, div(class = "card", h4("Model comparison"),
                             tableOutput("cmp"),
                             helpText("Higher Adj R2 and lower RMSE / AIC = better model."))),
               column(6, div(class = "card", h4("Multicollinearity (VIF), base model"),
                             tableOutput("vif"),
                             helpText("VIF below 5 = no multicollinearity problem.")))
             ),
             div(class = "card", h4("Regression summary"),
                 radioButtons("which_model", NULL, inline = TRUE,
                              choices = c("Multiple Regression" = "base",
                                          "With Interaction" = "int"), selected = "int"),
                 verbatimTextOutput("summ")),
             fluidRow(
               column(6, div(class = "card", h4("Residuals vs Fitted"),
                             plotOutput("resid", height = "300px"))),
               column(6, div(class = "card", h4("Normal Q-Q plot"),
                             plotOutput("qq", height = "300px")))
             )
    ),
    
    # ---------------- Tab 4: About ----------------
    tabPanel("About",
             br(),
             div(class = "card",
                 h4("About this system"),
                 p("Educational system that estimates the risk level of network activity
           using Multiple Linear Regression."),
                 p(strong("Equation:"),
                   "Risk_Score = b0 + b1(Failed_Logins) + b2(Traffic_Volume) +
           b3(Suspicious_Requests) + b4(Unusual_IPs) + e"),
                 p(strong("Data:"), "synthetic (simulated) records, not real network logs."),
                 p(strong("Important:"), "the output is an indicative risk estimate,
           not a definitive judgment that an attack is happening."),
                 p(strong("Risk levels:"), "Low (< 30), Medium (30-60), High (> 60).")
             )
    )
  )
)

# =====================================================================
# SERVER
# =====================================================================
server <- function(input, output, session) {
  
  # Reset button
  observeEvent(input$reset, {
    updateSliderInput(session, "fl",  value = round(mean(df$Failed_Logins)))
    updateSliderInput(session, "tv",  value = round(mean(df$Traffic_Volume), -1))
    updateSliderInput(session, "sr",  value = round(mean(df$Suspicious_Requests)))
    updateSliderInput(session, "uip", value = round(mean(df$Unusual_IPs)))
  })
  
  model <- reactive(if (input$use_int) m_int else m_base)
  
  newdata <- reactive(data.frame(
    Failed_Logins = input$fl, Traffic_Volume = input$tv,
    Suspicious_Requests = input$sr, Unusual_IPs = input$uip))
  
  pred <- reactive({
    p <- predict(model(), newdata(), interval = "prediction", level = 0.95)
    p <- pmin(pmax(p, 0), 100)           # keep inside 0-100
    list(fit = p[1, "fit"], lwr = p[1, "lwr"], upr = p[1, "upr"])
  })
  
  # ---- Big score box ----
  output$score_box <- renderUI({
    p <- pred(); cat <- risk_category(p$fit)
    tagList(
      div(class = "big-score", style = paste0("color:", risk_color(cat)),
          sprintf("%.1f", p$fit), span(style = "font-size:22px;color:#888", " / 100")),
      br(),
      span(class = "cat-badge", style = paste0("background:", risk_color(cat)), cat),
      br(), br(),
      helpText(sprintf("95%% prediction interval: %.1f to %.1f", p$lwr, p$upr))
    )
  })
  
  # ---- Gauge (colored zones + marker) ----
  output$gauge <- renderPlot({
    ggplot() +
      annotate("rect", xmin = 0,  xmax = 30,  ymin = 0, ymax = 1, fill = "#2e9e5b", alpha = .8) +
      annotate("rect", xmin = 30, xmax = 60,  ymin = 0, ymax = 1, fill = "#e6a700", alpha = .8) +
      annotate("rect", xmin = 60, xmax = 100, ymin = 0, ymax = 1, fill = "#d64545", alpha = .8) +
      annotate("text", x = c(15, 45, 80), y = .5, label = c("Low", "Medium", "High"),
               color = "white", fontface = "bold", size = 5) +
      geom_vline(xintercept = pred()$fit, linewidth = 2, color = "black") +
      scale_x_continuous(limits = c(0, 100), breaks = seq(0, 100, 20), expand = c(0, 0)) +
      labs(x = NULL, y = NULL) + theme_minimal() +
      theme(axis.text.y = element_blank(), panel.grid = element_blank())
  })
  
  # ---- Contribution of each factor vs the average activity ----
  output$contrib <- renderPlot({
    tm <- predict(model(), newdata(), type = "terms")     # centered contributions
    d <- data.frame(term = colnames(tm), effect = as.numeric(tm[1, ]))
    d$label <- ifelse(d$term %in% names(nice_names), nice_names[d$term], d$term)
    d$dir <- ifelse(d$effect >= 0, "Increases risk", "Decreases risk")
    ggplot(d, aes(reorder(label, abs(effect)), effect, fill = dir)) +
      geom_col() + coord_flip() +
      scale_fill_manual(values = c("Increases risk" = "#d64545", "Decreases risk" = "#2e9e5b")) +
      labs(x = NULL, y = "Effect on risk score (points vs average)", fill = NULL) +
      theme_minimal() + theme(legend.position = "bottom")
  })
  
  # ---- What-if curve ----
  output$curve <- renderPlot({
    fl_seq <- 0:60
    tv_levels <- c(Low = quantile(df$Traffic_Volume, .10),
                   Current = input$tv,
                   High = quantile(df$Traffic_Volume, .90))
    grid <- do.call(rbind, lapply(names(tv_levels), function(nm) {
      data.frame(Failed_Logins = fl_seq, Traffic_Volume = unname(tv_levels[nm]),
                 Suspicious_Requests = input$sr, Unusual_IPs = input$uip,
                 Traffic = sprintf("%s traffic (%.0f)", nm, tv_levels[nm]))
    }))
    grid$Risk <- pmin(pmax(predict(model(), grid), 0), 100)
    ggplot(grid, aes(Failed_Logins, Risk, color = Traffic)) +
      geom_line(linewidth = 1.2) +
      annotate("point", x = input$fl, y = pred()$fit, color = "black", size = 4) +
      ylim(0, 100) +
      labs(x = "Failed Logins", y = "Predicted Risk Score", color = NULL) +
      theme_minimal() + theme(legend.position = "bottom")
  })
  
  # ---- Overall variable importance (fixed, independent of sliders) ----
  output$importance <- renderPlot({
    d <- importance_df
    d$Variable <- reorder(d$Variable, d$Effect)
    ggplot(d, aes(Variable, Effect)) +
      geom_col(fill = "#3b6fb6", width = 0.6) +
      geom_text(aes(label = sprintf("%.1f", Effect)), hjust = -0.2, size = 4.5) +
      coord_flip() +
      scale_y_continuous(expand = expansion(mult = c(0, 0.15))) +
      labs(x = NULL, y = "Change in risk score (points) per +1 standard deviation") +
      theme_minimal(base_size = 13)
  })
  
  # ---- Data explorer ----
  output$hist <- renderPlot({
    ggplot(df, aes(Risk_Score)) +
      geom_histogram(bins = 30, fill = "steelblue", color = "white") +
      labs(x = "Risk Score", y = "Count") + theme_minimal()
  })
  output$corr <- renderPlot({
    cd <- as.data.frame(as.table(round(cor(df), 2)))
    ggplot(cd, aes(Var1, Var2, fill = Freq)) + geom_tile() +
      geom_text(aes(label = Freq), size = 3.5) +
      scale_fill_gradient2(low = "blue", mid = "white", high = "red", limits = c(-1, 1)) +
      labs(x = NULL, y = NULL, fill = "r") + theme_minimal() +
      theme(axis.text.x = element_text(angle = 30, hjust = 1))
  })
  output$scatter <- renderPlot({
    ggplot(df, aes(.data[[input$xvar]], Risk_Score)) +
      geom_point(alpha = .4, color = "steelblue") +
      geom_smooth(method = "lm", color = "red", se = TRUE) +
      labs(x = input$xvar, y = "Risk Score") + theme_minimal()
  })
  output$head <- renderTable(head(df, 10))
  
  # ---- Model & statistics ----
  output$cmp <- renderTable(comparison)
  output$vif <- renderTable({
    v <- vif(m_base)
    data.frame(Variable = names(v), VIF = round(as.numeric(v), 3))
  })
  output$summ <- renderPrint(summary(if (input$which_model == "int") m_int else m_base))
  output$resid <- renderPlot({
    d <- data.frame(fitted = fitted(m_int), resid = resid(m_int))
    ggplot(d, aes(fitted, resid)) + geom_point(alpha = .4) +
      geom_hline(yintercept = 0, color = "red") +
      labs(x = "Fitted", y = "Residuals") + theme_minimal()
  })
  output$qq <- renderPlot({
    ggplot(data.frame(r = resid(m_int)), aes(sample = r)) +
      stat_qq() + stat_qq_line(color = "red") + theme_minimal()
  })
}

shinyApp(ui, server)