source("<FILE PATH>/CCU099_01_Functs.R")

load("outputs/ModelInt.Rdata")
load("outputs/ModelMain.Rdata")

WT<-
  lapply(seq_along(FitInt), function(i){
    used <- as.numeric(rownames(model.frame(FitInt[[i]])))
    cluster <- FitInt[[i]]$data[used, "practice"]

    waldtest(FitMain[[i]], FitInt[[i]], vcov=function(x) vcovCL(x, cluster=cluster), test = "Chisq")
  })

save(WT, file = "outputs/MainWT.Rdata")
write.csv(WT, "outputs/MainWT.csv")

load("outputs/ModelIntMH.Rdata")
load("outputs/ModelMH.Rdata")

WTMH<-
  lapply(seq_along(FitInt), function(i){
    used <- as.numeric(rownames(model.frame(FitInt[[i]])))
    cluster <- FitInt[[i]]$data[used, "practice"]

    waldtest(FitMain[[i]], FitInt[[i]], vcov=function(x) vcovCL(x, cluster=cluster), test = "Chisq")
  })

save(WTMH, file = "outputs/MHWT.Rdata")
write.csv(WTMH, "outputs/IntMHWT.csv")

load("outputs/ModelIntIMD.Rdata")
load("outputs/ModelMain.Rdata")

WTIMD<-
  lapply(seq_along(FitInt), function(i){
    used <- as.numeric(rownames(model.frame(FitInt[[i]])))
    cluster <- FitInt[[i]]$data[used,  "practice"]
    Vcov <- vcovCL(FitInt[[i]], cluster = cluster)
    waldtest(FitMain[[i]], FitInt[[i]], vcov=function(x) vcovCL(x, cluster=cluster), test = "Chisq")
  })

save(WTIMD, file = "outputs/IMDWT.Rdata")
write.csv(WTIMD, "outputs/IntIMDWT.csv")





