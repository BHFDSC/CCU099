source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData.Rdata")

###All incidence###

Results<-lapply(seq_along(Results), function(i){
  df<-Results[[i]]
  df$mh2019<-case_when(df$mh2019 =="personality disorder"|df$mh2019 =="dissociative disorder"|df$mh2019 == "eating disorder"|df$mh2019 == "ocd"| df$mh2019 =="ptsd" ~ "Other",
                       TRUE ~ df$mh2019)
  df$mh2019<-relevel(factor(df$mh2019), ref = "none")
  df})
  
outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")

models<-list(adjustedint = HF ~ case2019*covidperiod+agetv+ethnicity_5_group+region+IMD5+season+offset(log(pt)) | pair_id,
             adjustedmain = HF ~ case2019 + covidperiod+agetv+ethnicity_5_group+region+IMD5+season+offset(log(pt)) | pair_id,
             adjustedintMH = HF ~ mh2019*covidperiod+agetv+ethnicity_5_group+region+IMD5+season+offset(log(pt)) | pair_id,
             adjustedmainMH = HF ~ mh2019 + covidperiod+agetv+ethnicity_5_group+region+IMD5+season+offset(log(pt)) | pair_id,
             IMDmain = HF ~ case2019*IMD5+ covidperiod+agetv+ethnicity_5_group+region+season+offset(log(pt)) | pair_id)

FitInt<-lapply(seq_along(Results), function(i){
  df<-Results[[i]]
  fit<- fepois(models$adjustedintMH, data = df, cluster = ~practice)
})

save(FitInt, file="outputs/ModelSensintMH.Rdata")  

EffectEstimates<-
  lapply(seq_along(FitInt), function(i){
    m<-FitInt[[i]]
    ci<-exp(confint(m))
    ct<-coeftable(m)
    
    Results<-data.frame(
      term = rownames(ct),
      IRR = exp(ct[, "Estimate"]),
      lower95 = ci[, 1],
      upper95 = ci[, 2],
      p.value = ct[, "Pr(>|z|)"])
  })

save(EffectEstimates, file="outputs/ResultsSensIntMH.Rdata") 

names(EffectEstimates)<-outcome

model <- bind_rows(EffectEstimates, .id = "Outcome")

model$IRR<-round(model$IRR, 2)
model$p.value<-round(model$p.value, 5)
model$lower95 = round(model$lower95, 2)
model$upper95 = round(model$upper95, 2)

write.csv(model, "outputs/ResultsSensIntMH.csv")
save(model, file = "outputs/ResultsSensIntMH_clean.Rdata")