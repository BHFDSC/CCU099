source("<FILE PATH>/CCU099_01_Functs.R")

load("outputs/ModelInt.Rdata")  

outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")

emm_options(rg.limit = 20000)

InteractionTestCovidC<-
  lapply(seq_along(FitInt), function(i){
    used <- as.numeric(rownames(model.frame(FitInt[[i]])))
    cluster <- FitInt[[i]]$data[used, "practice"]
    
    Vcov <- vcovCL(FitInt[[i]], cluster = cluster)
    
    emm<-emmeans(FitInt[[i]], ~ case2019 | covidperiod, offset=0, vcov. = Vcov)
    contrast(emm, method = "trt.vs.ctrl", ref = 1)
  })

save(InteractionTestCovidC, file="outputs/ResultsStratperiod.Rdata") 

names(InteractionTestCovidC)<-outcome

model <- bind_rows(
  lapply(InteractionTestCovidC, summary, infer = c(TRUE, TRUE), type = "response"),
  .id = "Outcome"
)

#Round and clean
model$IRR<-round(model$ratio, 2)
model$p.value<-round(model$p.value, 5)
model$lower95 = round(model$asymp.UCL, 2)
model$upper95 = round(model$asymp.LCL, 2)

write.csv(model, "outputs/ResultsStratperiod.csv")
save(model, file="outputs/ResultsStratperiod_clean.Rdata")
