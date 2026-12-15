source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData_nodeath.Rdata")
Results<-Results[[1]]

###All incidence###

models<-list(adjustedint =HF ~ case2019*covidperiod+sex+agetv+ethnicity_5_group+region+IMD5+season,
             adjustedmain = HF ~ case2019 + covidperiod+agetv+sex+ethnicity_5_group+region+IMD5+season,
             adjustedintMH = HF ~ mh2019*covidperiod+agetv+sex+ethnicity_5_group+region+IMD5+season,
             adjustedmainMH = HF ~ mh2019 + covidperiod+sex+agetv+ethnicity_5_group+region+IMD5+season,
             IMDmain = HF ~ case2019*IMD5+ covidperiod +sex+agetv+ethnicity_5_group+region+season)

FitInt<- glm(models$adjustedint, data = Results, offset =log(pt), family = poisson())

save(FitInt, file="outputs/ModelInt_nodeath.Rdata")

    used <- as.numeric(rownames(model.frame(FitInt)))
    cluster <- FitInt$data[used, "practice"]
    
    Vcov <- vcovCL(FitInt, cluster = cluster)
    
    ct <- coeftest(FitInt, vcov. = Vcov)
    
    ResultsTable<-data.frame(
      term = rownames(ct),
      IRR = exp(ct[, 1]),
      lower95 = exp(ct[, 1] - 1.96 * ct[, 2]),
      upper95 = exp(ct[, 1] + 1.96 * ct[, 2]),
      p.value = ct[, 4])

    ResultsTable$IRR<-round(ResultsTable$IRR, 2)
    ResultsTable$p.value<-round(ResultsTable$p.value, 5)
    ResultsTable$lower95 = round(ResultsTable$lower95, 2)
    ResultsTable$upper95 = round(ResultsTable$upper95, 2)

write.csv(ResultsTable, "outputs/ResultsInt_nodeath.csv")
