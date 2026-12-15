###################Split by period and check HES incidence####################

source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData.Rdata")

outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")
outcomeHES<-c("anyhf_all", "anyhf_primary", "anyhf_13", "hfhes", "hfhes_onethree", "hfhes_primary")

#Raw numbers

Raw<-lapply(Results, function(df) {
  df<-df%>%
    group_by(case2019)%>%
    mutate(HF = round5(sum(HF)),
           pt = round5(sum(pt)))%>%
    select(case2019, HF, pt)%>%
    distinct()%>%
    ungroup()
})

names(Raw)<-outcome

rawnumbers <- bind_rows(Raw,  .id = "Outcome")
write.csv(rawnumbers, "outputs/RawNumbers.csv")

Raw<-lapply(Results, function(df) {
  df<-df%>%
    group_by(mh2019)%>%
    mutate(HF = round5(sum(HF)),
           pt = round5(sum(pt)))%>%
    select(mh2019, HF, pt)%>%
    distinct()%>%
    ungroup()
})

names(Raw)<-outcome

rawnumbers <- bind_rows(Raw,  .id = "Outcome")
write.csv(rawnumbers, "outputs/RawNumbersMH.csv")

Raw<-lapply(Results, function(df) {
  df<-df%>%
    mutate(mh2019 = case_when(mh2019 =="personality disorder"|mh2019 =="dissociative disorder"|mh2019 == "eating disorder"|mh2019 == "ocd"| mh2019 =="ptsd" ~ "Other",
                              TRUE ~ mh2019))%>%
    group_by(mh2019)%>%
    mutate(HF = round5(sum(HF)),
           pt = round5(sum(pt)))%>%
    select(mh2019, HF, pt)%>%
    distinct()%>%
    ungroup()
})

names(Raw)<-outcome

rawnumbers <- bind_rows(Raw,  .id = "Outcome")
write.csv(rawnumbers, "outputs/RawNumbersMHGrouped.csv")

## Look at the incidence by data source ##
load("data/IncidenceData_HES.Rdata")
#as this is unadjusted, can pool

# Incidence by MH####

Pooled<-lapply(Results, function(df) {
  df<-df%>%
    group_by(case2019, practice)%>%
    mutate(HF = sum(HF),
           pt = sum(pt))%>%
    select(case2019, practice, HF, pt)%>%
    distinct()%>%
    ungroup()
})

#Run across all sources of HF
  CaseControlIncidenceModel<-lapply(seq_along(Pooled), function(i){
    df<-Pooled[[i]]
    fit<- glm(HF ~ case2019, offset = log(pt), data = df, family = poisson())
        
        Vcov <- vcovCL(
          fit,
          cluster = df[, c("practice")])
        
        out<-contrast(emmeans(fit, ~ case2019, vcov. = Vcov), method = "trt.vs.ctrl")
        
        out<-summary(out, type="response")
        
        out$outcome<-outcome[[i]]
        
        IR<-summary(emmeans(fit, ~ case2019, offset = 0), vcov. = Vcov, type = "response")
                  
        out<-cbind(out, IR)
        out
      })

  names(CaseControlIncidenceModel)<-outcome
  
  model_1 <- bind_rows(CaseControlIncidenceModel$anyhf_13, .id = "Model")
  model_2 <- bind_rows(CaseControlIncidenceModel$hfgp, .id = "Model")
  model_3 <- bind_rows(CaseControlIncidenceModel$hfhes_onethree, .id = "Model")
  model_4 <- bind_rows(CaseControlIncidenceModel$hfnhfa, .id = "Model")
  model_5 <- bind_rows(CaseControlIncidenceModel$hfdeath, .id = "Model")

  
  Strat<-rbind(model_1, model_2, model_3, model_4, model_5)
  
  Strat$IRR<-round(Strat$ratio, 2)
  Strat$rate<-round(Strat$rate*1000, 2)
  Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
  Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)
  Strat$p.value<-round(Strat$p.value, 5)
  Strat$lowerIRR = round((Strat$ratio - 1.96*Strat$SE...3), 2)
  Strat$upperIRR = round((Strat$ratio + 1.96*Strat$SE...3), 2)
  
  Strat<-select(Strat, outcome, case2019, IRR, lowerIRR, upperIRR, p.value, rate, lowerrate, upperrate)
  
  save(Strat, file="outputs/CaseControlIncidenceRates.Rdata")
  write.csv(Strat, "outputs/CaseControlIncidenceRates.csv")
  

  ## Do the same for HES sources ##
  Pooled_HES<-lapply(HES, function(df) {
    df<-df%>%
      group_by(case2019, practice)%>%
      mutate(HF = sum(HF),
             pt = sum(pt))%>%
      select(case2019, practice, HF, pt)%>%
      distinct()%>%
      ungroup()
  })
  
  #Run across all sources of HF
  HESModel<-lapply(seq_along(Pooled_HES), function(i){
    df<-Pooled_HES[[i]]
    fit<- glm(HF ~ case2019, offset = log(pt), data = df, family = poisson())
    
    Vcov <- vcovCL(
      fit,
      cluster = df[, c("practice")])
    
    out<-contrast(emmeans(fit, ~ case2019, vcov. = Vcov), method = "trt.vs.ctrl")
    
    out<-summary(out, type="response")
    
    out$outcome<-outcomeHES[[i]]
    
    IR<-summary(emmeans(fit, ~ case2019, offset = 0), vcov. = Vcov, type = "response")
    
    out<-cbind(out, IR)
    out
  })
  
  names(HESModel)<-outcomeHES
  
  model_1 <- bind_rows(HESModel$anyhf_all, .id = "Model")
  model_2 <- bind_rows(HESModel$anyhf_primary, .id = "Model")
  model_3 <- bind_rows(HESModel$anyhf_13, .id = "Model")
  model_4 <- bind_rows(HESModel$hfhes, .id = "Model")
  model_5 <- bind_rows(HESModel$hfhes_onethree, .id = "Model")
  model_6 <- bind_rows(HESModel$hfhes_primary, .id = "Model")

  Strat<-rbind(model_1, model_2, model_3, model_4, model_5, model_6)
  
  Strat$IRR<-round(Strat$ratio, 2)
  Strat$rate<-round(Strat$rate*1000, 2)
  Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
  Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)
  Strat$p.value<-round(Strat$p.value, 5)
  Strat$lowerIRR = round((Strat$ratio - 1.96*Strat$SE...3), 2)
  Strat$upperIRR = round((Strat$ratio + 1.96*Strat$SE...3), 2)
  
  HESIncidence<-select(Strat, outcome, case2019, IRR, lowerIRR, upperIRR, p.value, rate, lowerrate, upperrate)
  
  save(HESIncidence, file="outputs/HESIncidenceRates.Rdata")
  write.csv(HESIncidence, "outputs/HESIncidenceRates.csv")
  
## Incidence by MH####
  Pooled<-lapply(Results, function(df) {
    df<-df%>%
      group_by(mh2019, practice)%>%
      mutate(HF = sum(HF),
             pt = sum(pt))%>%
      select(mh2019, practice, HF, pt)%>%
      distinct()%>%
      ungroup()
  })
  
  #Run across all sources of HF
  CaseControlIncidenceModel<-lapply(seq_along(Pooled), function(i){
    df<-Pooled[[i]]
    fit<- glm(HF ~ mh2019, offset = log(pt), data = df, family = poisson())
    
    Vcov <- vcovCL(
      fit,
      cluster = df[, c("practice")])
    
    out<-contrast(emmeans(fit, ~ mh2019, vcov. = Vcov), method = "trt.vs.ctrl")
    out<-summary(out, type="response")
    out$mh2019<-sub(" / none$", "", out$contrast)
    out$outcome<-outcome[[i]]

    IR<-summary(emmeans(fit, ~ mh2019, offset = 0), vcov. = Vcov, type = "response")
    IR$outcomerate<-outcome[[i]]            
    
    out<-merge(out, IR, by="mh2019", all.x=TRUE, all.y=TRUE)
    out
  })
  
  names(CaseControlIncidenceModel)<-outcome
  
  model_1 <- bind_rows(CaseControlIncidenceModel$anyhf_13, .id = "Model")
  model_2 <- bind_rows(CaseControlIncidenceModel$hfgp, .id = "Model")
  model_3 <- bind_rows(CaseControlIncidenceModel$hfhes_onethree, .id = "Model")
  model_4 <- bind_rows(CaseControlIncidenceModel$hfnhfa, .id = "Model")
  model_5 <- bind_rows(CaseControlIncidenceModel$hfdeath, .id = "Model")
  
  
  Strat<-rbind(model_1, model_2, model_3, model_4, model_5)
  
  Strat$IRR<-round(Strat$ratio, 2)
  Strat$rate<-round(Strat$rate*1000, 2)
  Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
  Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)
  Strat$p.value<-round(Strat$p.value, 5)
  Strat$lowerIRR = round((Strat$ratio - 1.96*Strat$SE.x), 2)
  Strat$upperIRR = round((Strat$ratio + 1.96*Strat$SE.x), 2)
  
  MHIncidence<-select(Strat, outcome, outcomerate, mh2019, IRR, lowerIRR, upperIRR, p.value, rate, lowerrate, upperrate)
  
  save(MHIncidence, file="outputs/IncidenceRates_MH.Rdata")
  write.csv(MHIncidence, "outputs/IncidenceRates_MH.csv")
  
  ## Incidence by MH - grouped####
  Pooled<-lapply(Results, function(df) {
    df<-df%>%
      mutate(mh2019 = case_when(mh2019 =="personality disorder"|mh2019 =="dissociative disorder"|mh2019 == "eating disorder"|mh2019 == "ocd"| mh2019 =="ptsd" ~ "Other",
                           TRUE ~ mh2019),
             mh2019 = relevel(factor(mh2019), ref = "none")
             )%>%
      group_by(mh2019, practice)%>%
      mutate(HF = sum(HF),
             pt = sum(pt))%>%
      select(mh2019, practice, HF, pt)%>%
      distinct()%>%
      ungroup()
  })
  
  #Run across all sources of HF
  CaseControlIncidenceModel<-lapply(seq_along(Pooled), function(i){
    df<-Pooled[[i]]
    fit<- glm(HF ~ mh2019, offset = log(pt), data = df, family = poisson())
    
    Vcov <- vcovCL(
      fit,
      cluster = df[, c("practice")])
    
    out<-contrast(emmeans(fit, ~ mh2019, vcov. = Vcov), method = "trt.vs.ctrl")
    out<-summary(out, type="response")
    out$mh2019<-sub(" / none$", "", out$contrast)
    out$outcome<-outcome[[i]]
    
    IR<-summary(emmeans(fit, ~ mh2019, offset = 0), vcov. = Vcov, type = "response")
    IR$outcomerate<-outcome[[i]]            
    
    out<-merge(out, IR, by="mh2019", all.x=TRUE, all.y=TRUE)
    out
  })
  
  names(CaseControlIncidenceModel)<-outcome
  
  model_1 <- bind_rows(CaseControlIncidenceModel$anyhf_13, .id = "Model")
  model_2 <- bind_rows(CaseControlIncidenceModel$hfgp, .id = "Model")
  model_3 <- bind_rows(CaseControlIncidenceModel$hfhes_onethree, .id = "Model")
  model_4 <- bind_rows(CaseControlIncidenceModel$hfnhfa, .id = "Model")
  model_5 <- bind_rows(CaseControlIncidenceModel$hfdeath, .id = "Model")
  
  
  Strat<-rbind(model_1, model_2, model_3, model_4, model_5)
  
  Strat$IRR<-round(Strat$ratio, 2)
  Strat$rate<-round(Strat$rate*1000, 2)
  Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
  Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)
  Strat$p.value<-round(Strat$p.value, 5)
  Strat$lowerIRR = round((Strat$ratio - 1.96*Strat$SE.x), 2)
  Strat$upperIRR = round((Strat$ratio + 1.96*Strat$SE.x), 2)
  
  MHIncidence<-select(Strat, outcome, outcomerate, mh2019, IRR, lowerIRR, upperIRR, p.value, rate, lowerrate, upperrate)
  
  save(MHIncidence, file="outputs/IncidenceRates_MHGroup.Rdata")
  write.csv(MHIncidence, "outputs/IncidenceRates_MHGroup.csv")

## Graphs to check incidence

HESGraph<-HESIncidence%>%
  mutate(sourcetext = case_when(outcome == "anyhf_all" ~ "Any HF, HES any",
                                outcome == "anyhf_13" ~ "Any HF, HES 1-3",
                                outcome == "anyhf_primary" ~ "Any HF, HES 1",
                                outcome == "hfhes" ~ "HES any",
                                outcome == "hfhes_onethree" ~ "HES 1-3",
                                outcome == "hfhes_primary" ~ "HES 1",
                                TRUE ~ outcome),
         sourcetext = factor(sourcetext, levels = c("Any HF, HES any", "Any HF, HES 1-3", "Any HF, HES 1", "HES any", "HES 1-3", "HES 1")),
         case = case_when(case2019==1 ~ "SCMI",
                          TRUE ~ "No SCMI"))


HESSource<-ggplot()+
  geom_col(data = HESGraph, position="dodge", aes(x=sourcetext, y=rate, group = case, fill = case))+
  geom_errorbar(data = HESGraph,position="dodge", aes(x=sourcetext, ymin=lowerrate, ymax=upperrate, group = case))+
  theme_classic()+
  guides(color="none")+
  theme(legend.position = c(0.2, 0.9),  legend.text = element_text(colour = "black", size = 16), legend.title = element_text(colour = "black", size = 18))+
  scale_y_continuous(limits = c(0, 10), breaks = seq(0,12,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Source", y = "Incidence per 1,000 PYAR", fill="SCMI diagnosis")
HESSource
ggsave("outputs/HESincidencecheck.pdf",plot = HESSource)

## Look at delays ####

# load("data/source_hesonly.Rdata")
# 
# #Remove the zero days as then just most specific lasts.
# source<-source_primary%>%
#   filter(diff!=0 | is.na(diff))%>%
#   group_by(person_id)%>%
#   mutate(timepoint = row_number())%>%
#   select(-source, -date)%>%
#   pivot_wider(names_from = timepoint, values_from = c(value, diff))
# 
# table(source$value_1)
# 
# length(which(source$value_1=="HES any" & !is.na(source$value_2)))
# length(which(source$value_1=="HES 1-3" & !is.na(source$value_2)))
# length(which(source$value_1=="HES primary" & !is.na(source$value_2)))
