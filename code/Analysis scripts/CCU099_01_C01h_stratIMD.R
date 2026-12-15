source(" <FILE PATH>/CCU099_01_Functs.R")

load("outputs/ModelIMD_nodeath.Rdata") 

emm_options(rg.limit = 64000)

    used <- as.numeric(rownames(model.frame(FitInt)))
    cluster <- FitInt$data[used, "practice"]
    
    Vcov <- vcovCL(FitInt, cluster = cluster)
    
    emm<-emmeans(FitInt, ~ case2019 | IMD5, offset=0, vcov. = Vcov)
    contrast<-contrast(emm, method = "trt.vs.ctrl", ref = 1)
    InteractionTestCovidC<-as.data.frame(summary(contrast, infer = c(TRUE, TRUE), type = "response"))


#Round for output
    InteractionTestCovidC$IRR<-round(InteractionTestCovidC$ratio, 2)
    InteractionTestCovidC$p.value<-round(InteractionTestCovidC$p.value, 5)
    InteractionTestCovidC$lower95 = round(InteractionTestCovidC$asymp.LCL, 2)
    InteractionTestCovidC$upper95 = round(InteractionTestCovidC$asymp.UCL, 2)

write.csv(InteractionTestCovidC, "outputs/ResultsStratperiodIMD_nodeath.csv")
