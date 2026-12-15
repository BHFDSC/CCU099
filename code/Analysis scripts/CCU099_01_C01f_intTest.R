source("<FILE PATH>/CCU099_01_Functs.R")

load("outputs/ModelInt_nodeath.Rdata")
load("outputs/ModelMain_nodeath.Rdata")

    used <- as.numeric(rownames(model.frame(FitInt)))
    cluster <- FitInt$data[used, "practice"]

    WT<-waldtest(FitMain, FitInt, vcov=function(x) vcovCL(x, cluster=cluster), test = "Chisq")

write.csv(WT, "outputs/MainWT_nodeath.csv")

load("outputs/ModelIMD_nodeath.Rdata")

    used <- as.numeric(rownames(model.frame(FitInt)))
    cluster <- FitInt$data[used,  "practice"]
    Vcov <- vcovCL(FitInt, cluster = cluster)
    WT<-waldtest(FitMain, FitInt, vcov=function(x) vcovCL(x, cluster=cluster), test = "Chisq")

write.csv(WT, "outputs/IntIMDWT_nodeath.csv")





