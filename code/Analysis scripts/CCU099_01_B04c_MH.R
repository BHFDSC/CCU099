source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData.Rdata")

Results<-lapply(seq_along(Results), function(i){
  df<-Results[[i]]
  df$mh2019<-case_when(df$mh2019 =="personality disorder"|df$mh2019 =="dissociative disorder"|df$mh2019 == "eating disorder"|df$mh2019 == "ocd"| df$mh2019 =="ptsd" ~ "Other",
                       TRUE ~ df$mh2019)
  df$mh2019<-relevel(factor(df$mh2019), ref = "none")
  df})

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
  fit<- glm(models$adjustedmainMH, data = df, offset =log(pt), family = poisson())
})

save(FitMain, file="outputs/ModelMH.Rdata")  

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

save(EffectEstimates, file="outputs/ResultsMH.Rdata") 

names(EffectEstimates)<-outcome

model <- bind_rows(EffectEstimates, .id = "Outcome")

model$IRR<-round(model$IRR, 2)
model$p.value<-round(model$p.value, 5)
model$lower95 = round(model$lower95, 2)
model$upper95 = round(model$upper95, 2)

write.csv(model, "outputs/ResultsMH.csv")
save(model, file="outputs/ResultsMH_clean.Rdata") 