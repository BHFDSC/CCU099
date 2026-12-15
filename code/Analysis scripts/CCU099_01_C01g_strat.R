source("<FILE PATH>/CCU099_01_Functs.R")

load("outputs/ModelInt_nodeath.Rdata")  

emm_options(rg.limit = 20000)

    used <- as.numeric(rownames(model.frame(FitInt)))
    cluster <- FitInt$data[used, "practice"]
    
    Vcov <- vcovCL(FitInt, cluster = cluster)
    
    emm<-emmeans(FitInt, ~ case2019 | covidperiod, offset=0, vcov. = Vcov)
    contrast<-contrast(emm, method = "trt.vs.ctrl", ref = 1)
    InteractionTestCovidC<-as.data.frame(summary(contrast, infer = c(TRUE, TRUE), type = "response"))


#Round and clean
    InteractionTestCovidC$IRR<-round(InteractionTestCovidC$ratio, 2)
    InteractionTestCovidC$p.value<-round(InteractionTestCovidC$p.value, 5)
    InteractionTestCovidC$lower95 = round(InteractionTestCovidC$asymp.UCL, 2)
    InteractionTestCovidC$upper95 = round(InteractionTestCovidC$asymp.LCL, 2)

write.csv(InteractionTestCovidC, "outputs/ResultsStratperiod_nodeath.csv")
