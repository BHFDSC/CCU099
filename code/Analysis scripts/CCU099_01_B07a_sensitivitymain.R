source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData.Rdata")

###All incidence###

outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")

models<-list(adjustedint = HF ~ case2019*covidperiod+agetv+ethnicity_5_group+region+IMD5+season+offset(log(pt)) | pair_id,
             adjustedmain = HF ~ case2019 + covidperiod+agetv+ethnicity_5_group+region+IMD5+season+offset(log(pt)) | pair_id,
             adjustedintMH = HF ~ mh2019*covidperiod+agetv+ethnicity_5_group+region+IMD5+season+offset(log(pt)) | pair_id,
             adjustedmainMH = HF ~ mh2019 + covidperiod+agetv+ethnicity_5_group+region+IMD5+season+offset(log(pt)) | pair_id,
             IMDmain = HF ~ case2019*IMD5+ covidperiod+agetv+ethnicity_5_group+region+season+offset(log(pt)) | pair_id)

#Run Main first
FitMain<-lapply(seq_along(Results), function(i){
  df<-Results[[i]]
  fit<- fepois(models$adjustedmain, data = df, cluster = ~practice)
})

save(FitMain, file="outputs/ModelSensMain.Rdata")

EffectEstimates<-
  lapply(seq_along(FitMain), function(i){
    m<-FitMain[[i]]
    ci<-exp(confint(m))
    ct<-coeftable(m)
    
    Results<-data.frame(
      term = rownames(ct),
      IRR = exp(ct[, "Estimate"]),
      lower95 = ci[, 1],
      upper95 = ci[, 2],
      p.value = ct[, "Pr(>|z|)"])
  })

save(EffectEstimates, file="outputs/ResultsSensMain.Rdata")

load("outputs/ResultsSensMain.Rdata")

names(EffectEstimates)<-outcome

model <- bind_rows(EffectEstimates, .id = "Outcome")

model$IRR<-round(model$IRR, 2)
model$p.value<-round(model$p.value, 5)
model$lower95 = round(model$lower95, 2)
model$upper95 = round(model$upper95, 2)

write.csv(model, "outputs/ResultsSensMain.csv")
save(model, file = "outputs/ResultsSensMain_clean.Rdata")