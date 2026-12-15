source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData.Rdata")

###All incidence###

outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")

models<-list(adjustedint =HF ~ case2019*covidperiod+sex+agetv+ethnicity_5_group+region+IMD5+season,
             adjustedmain = HF ~ case2019 + covidperiod+agetv+sex+ethnicity_5_group+region+IMD5+season,
             adjustedintMH = HF ~ mh2019*covidperiod+agetv+sex+ethnicity_5_group+region+IMD5+season,
             adjustedmainMH = HF ~ mh2019 + covidperiod+sex+agetv+ethnicity_5_group+region+IMD5+season,
             IMDmain = HF ~ case2019*IMD5+ covidperiod +sex+agetv+ethnicity_5_group+region+season)

FitInt<-lapply(seq_along(Results), function(i){
  df<-Results[[i]]
  fit<- glm(models$IMDmain, data = df, offset =log(pt), family = poisson())
})

save(FitInt, file="outputs/ModelIntIMD.Rdata")  

EffectEstimates<-
  lapply(seq_along(FitInt), function(i){
    used <- as.numeric(rownames(model.frame(FitInt[[i]])))
    cluster <- FitInt[[i]]$data[used, "practice"]
    
    Vcov <- vcovCL(FitInt[[i]], cluster = cluster)
    
    ct <- coeftest(FitInt[[i]], vcov. = Vcov)
    
    Results<-data.frame(
      term = rownames(ct),
      IRR = exp(ct[, 1]),
      lower95 = exp(ct[, 1] - 1.96 * ct[, 2]),
      upper95 = exp(ct[, 1] + 1.96 * ct[, 2]),
      p.value = ct[, 4])
  })    

save(EffectEstimates, file="outputs/ResultsIntIMD.Rdata") 

names(EffectEstimates)<-outcome

model <- bind_rows(EffectEstimates, .id = "Outcome")

model$IRR<-round(model$IRR, 2)
model$p.value<-round(model$p.value, 5)
model$lower95 = round(model$lower95, 2)
model$upper95 = round(model$upper95, 2)

write.csv(model, "outputs/ResultsIntIMD.csv")
save(EffectEstimates, file="outputs/ResultsIntIMD_clean.Rdata") 