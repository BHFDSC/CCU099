source("<FILE PATH>/CCU099_01_Functs.R")

load("outputs/ModelIntMH.Rdata")

outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")

emm_options(rg.limit = 64000)

InteractionTestCovidC<-
  lapply(seq_along(FitInt), function(i){
    used <- as.numeric(rownames(model.frame(FitInt[[i]])))
    cluster <- FitInt[[i]]$data[used, "practice"]

    Vcov <- vcovCL(FitInt[[i]], cluster = cluster)

    emm<-emmeans(FitInt[[i]], ~ mh2019 | covidperiod, offset=0, vcov. = Vcov)
    contrast(emm, method = "trt.vs.ctrl", ref = "none")
  })

save(InteractionTestCovidC, file="outputs/Results_case_stratperiodMH.Rdata")

load("outputs/Results_case_stratperiodMH.Rdata")

names(InteractionTestCovidC)<-outcome

model <- bind_rows(
  lapply(InteractionTestCovidC, summary, infer = c(TRUE, TRUE), type = "response"),
  .id = "Outcome"
)

#Because it has been reported the wrong way if it starts with none:
model$IRR<-round(model$ratio, 2)
model$p.value<-round(model$p.value, 5)
model$lower95 = round(model$asymp.LCL, 2)
model$upper95 = round(model$asymp.UCL, 2)


write.csv(model, "outputs/ResultsStratperiodMH.csv")
save(model, file="outputs/ResultsStratperiodMH_clean.Rdata")
