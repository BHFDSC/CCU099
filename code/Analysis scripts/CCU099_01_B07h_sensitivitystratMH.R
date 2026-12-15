source("<FILE PATH>/CCU099_01_Functs.R")

load("outputs/ModelSensintMH.Rdata")  

results <- lapply(FitInt, function(m) {
  
  b <- coef(m)
  V <- vcov(m)
  
  est <- matrix(NA, nrow = 6, ncol = 5)
  se  <- matrix(NA, nrow = 6, ncol = 5)
  
  mh_terms <- c(
    "mh2019schizophrenia",
    "mh2019bipolar",
    "mh2019psychosis",
    "mh2019depression",
    "mh2019mhsds contact",
    "mh2019Other"
  )
  
  for (mh in 1:6) {
    for (p in 1:5) {
      
      if (p == 1) {
        terms <- mh_terms[mh]
      } else {
        terms <- c(
          mh_terms[mh],
          paste0(mh_terms[mh], ":covidperiod", p)
        )
      }
      
      est[mh, p] <- sum(b[terms])
      se[mh, p]  <- sqrt(sum(V[terms, terms]))
    }
  }
  
  rownames(est) <- mh_terms
  colnames(est) <- paste0("covidperiod", 1:5)

  rownames(se) <- mh_terms
  colnames(se) <- paste0("covidperiod", 1:5)

  data.frame(
    mh = 1:6,
    IRR = exp(est),
    lower = exp(est - 1.96 * se),
    upper = exp(est + 1.96 * se),
    p = 2 * pnorm(-abs(est / se))
  )
})

results_df <- do.call(rbind, lapply(seq_along(results), function(i) {

  results[[i]]$model <- i
  results[[i]]

}))

rownames(results_df) <- NULL

results_df_clean<-results_df%>%
  pivot_longer(cols= c(2:21), names_to = c(".value", "covidperiod"), names_pattern = "(IRR|lower|upper|p)\\.covidperiod(\\d+)")

results_df_clean$IRR<-round(results_df_clean$IRR, 2)
results_df_clean$p.value<-round(results_df_clean$p, 5)
results_df_clean$lower95 = round(results_df_clean$lower, 2)
results_df_clean$upper95 = round(results_df_clean$upper, 2)

results_df_clean<-select(results_df_clean, -upper, -lower, -p)

write.csv(results_df_clean, "outputs/ResultsSensStratperiodMH.csv")
save(results_df_clean, file="outputs/ResultsSensStratperiodMH_clean.Rdata")
