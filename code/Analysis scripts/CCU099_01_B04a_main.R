source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData.Rdata")

###All incidence###

outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")

models<-list(adjustedint =HF ~ case2019*covidperiod+sex+agetv+ethnicity_5_group+region+IMD5+season,
             adjustedmain = HF ~ case2019 + covidperiod+agetv+sex+ethnicity_5_group+region+IMD5+season,
             adjustedintMH = HF ~ mh2019*covidperiod+agetv+sex+ethnicity_5_group+region+IMD5+season,
             adjustedmainMH = HF ~ mh2019 + covidperiod+sex+agetv+ethnicity_5_group+region+IMD5+season,
             IMDmain = HF ~ case2019*IMD5+ covidperiod +sex+agetv+ethnicity_5_group+region+season)

#Run Main first
 FitMain<-lapply(seq_along(Results), function(i){
   df<-Results[[i]]
   fit<- glm(models$adjustedmain, data = df, offset =log(pt), family = poisson())
 })

save(FitMain, file="outputs/ModelMain.Rdata")

EffectEstimates<-
  lapply(seq_along(FitMain), function(i){
    used <- as.numeric(rownames(model.frame(FitMain[[i]])))
    cluster <- FitMain[[i]]$data[used, "practice"]
    
    Vcov <- vcovCL(FitMain[[i]], cluster = cluster)
    
    ct <- coeftest(FitMain[[i]], vcov. = Vcov)
    
    Results<-data.frame(
      term = rownames(ct),
      IRR = exp(ct[, 1]),
      lower95 = exp(ct[, 1] - 1.96 * ct[, 2]),
      upper95 = exp(ct[, 1] + 1.96 * ct[, 2]),
      p.value = ct[, 4])
  })    

save(EffectEstimates, file="outputs/ResultsMain.Rdata") 

names(EffectEstimates)<-outcome

model <- bind_rows(EffectEstimates, .id = "Outcome")

model$IRR<-round(model$IRR, 2)
model$p.value<-round(model$p.value, 5)
model$lower95 = round(model$lower95, 2)
model$upper95 = round(model$upper95, 2)

write.csv(model, "outputs/ResultsMain.csv")
save(model, file="outputs/ResultsMain_clean.Rdata") 