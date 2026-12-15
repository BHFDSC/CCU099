source("<FILE PATH>/CCU099_01_Functs.R")

load("outputs/ModelSensIntIMD.Rdata") 

results <- lapply(FitInt, function(m) {

b <- coef(m)
V <- vcov(m)

est <- numeric(5)
se  <- numeric(5)

imd_terms <- c(
  "IMD51",
  "IMD52",
  "IMD53",
  "IMD54",
  "IMD55"
)

for (p in 1:5) {
  
  if (p == 1) {
    terms <- "case20191"
  } else {
    terms <- c(
      "case20191",
      paste0("case20191:", imd_terms[p])
    )
  }
  
  est[p] <- sum(b[terms])
  se[p]  <- sqrt(sum(V[terms, terms]))
}

names(est) <- imd_terms
names(se) <- imd_terms

data.frame(
  covidperiod = 1:5,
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

results_df$IRR<-round(results_df$IRR, 2)
results_df$p.value<-round(results_df$p, 5)
results_df$lower95 = round(results_df$lower, 2)
results_df$upper95 = round(results_df$upper, 2)
results_df<-select(results_df, -upper, -lower, -p)

write.csv(results_df, "outputs/ResultsSensStratIMD.csv")
save(results_df, file="outputs/ResultsSensStratIMD_clean.Rdata")