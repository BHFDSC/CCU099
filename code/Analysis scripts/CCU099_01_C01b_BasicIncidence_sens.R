###################Split by period and check HES incidence####################

source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData_nodeath.Rdata")
Results<-Results[[1]]

#Raw numbers

Raw<-Results%>%
    group_by(case2019)%>%
    mutate(HF = round5(sum(HF)),
           pt = round5(sum(pt)))%>%
    select(case2019, HF, pt)%>%
    distinct()%>%
    ungroup()

write.csv(Raw, "outputs/RawNumbers_nodeath.csv")

Raw<-Results%>%
  group_by(mh2019)%>%
  mutate(HF = round5(sum(HF)),
         pt = round5(sum(pt)))%>%
  select(mh2019, HF, pt)%>%
  distinct()%>%
  ungroup()

write.csv(Raw, "outputs/RawNumbersMH_nodeath.csv")


Raw<-Results%>%
    mutate(mh2019 = case_when(mh2019 =="personality disorder"|mh2019 =="dissociative disorder"|mh2019 == "eating disorder"|mh2019 == "ocd"| mh2019 =="ptsd" ~ "Other",
                              TRUE ~ mh2019))%>%
    group_by(mh2019)%>%
    mutate(HF = round5(sum(HF)),
           pt = round5(sum(pt)))%>%
    select(mh2019, HF, pt)%>%
    distinct()%>%
    ungroup()

write.csv(Raw, "outputs/RawNumbersMHGrouped_nodeath.csv")

## Look at the incidence by data source ##
#as this is unadjusted, can pool

# Incidence by MH####

Pooled<-Results%>%
    group_by(case2019, practice)%>%
    mutate(HF = sum(HF),
           pt = sum(pt))%>%
    select(case2019, practice, HF, pt)%>%
    distinct()%>%
    ungroup()

#Run across all sources of HF
fit<-glm(HF ~ case2019, offset = log(pt), data = Pooled, family = poisson())
        
Vcov <- vcovCL(fit,
          cluster = Pooled[, c("practice")])
        
out<-contrast(emmeans(fit, ~ case2019, vcov. = Vcov), method = "trt.vs.ctrl")
        
out<-summary(out, type="response")
        
IR<-summary(emmeans(fit, ~ case2019, offset = 0), vcov. = Vcov, type = "response")
                  
Strat<-cbind(out, IR)

Strat$IRR<-round(Strat$ratio, 2)
Strat$rate<-round(Strat$rate*1000, 2)
  Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
  Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)
  Strat$p.value<-round(Strat$p.value, 5)
  Strat$lowerIRR = round((Strat$ratio - 1.96*Strat$SE), 2)
  Strat$upperIRR = round((Strat$ratio + 1.96*Strat$SE), 2)
  
  Strat<-select(Strat, case2019, IRR, lowerIRR, upperIRR, p.value, rate, lowerrate, upperrate)
  
  save(Strat, file="outputs/CaseControlIncidenceRates_nodeath.Rdata")
  write.csv(Strat, "outputs/CaseControlIncidenceRates_nodeath.csv")
  

## Incidence by MH####
  Pooled<-Results%>%
      group_by(mh2019, practice)%>%
      mutate(HF = sum(HF),
             pt = sum(pt))%>%
      select(mh2019, practice, HF, pt)%>%
      distinct()%>%
      ungroup()

  
  #Run across all sources of HF
    fit<- glm(HF ~ mh2019, offset = log(pt), data = Pooled, family = poisson())
    
    Vcov <- vcovCL(
      fit,
      cluster = Pooled[, c("practice")])
    
    out<-contrast(emmeans(fit, ~ mh2019, vcov. = Vcov), method = "trt.vs.ctrl")
    out<-summary(out, type="response")
    out$mh2019<-sub(" / none$", "", out$contrast)

    IR<-summary(emmeans(fit, ~ mh2019, offset = 0), vcov. = Vcov, type = "response")
    
    Strat<-merge(out, IR, by="mh2019", all.x=TRUE, all.y=TRUE)
  
  
  Strat$IRR<-round(Strat$ratio, 2)
  Strat$rate<-round(Strat$rate*1000, 2)
  Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
  Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)
  Strat$p.value<-round(Strat$p.value, 5)
  Strat$lowerIRR = round((Strat$ratio - 1.96*Strat$SE.x), 2)
  Strat$upperIRR = round((Strat$ratio + 1.96*Strat$SE.x), 2)
  
  MHIncidence<-select(Strat, mh2019, IRR, lowerIRR, upperIRR, p.value, rate, lowerrate, upperrate)
  
  save(MHIncidence, file="outputs/IncidenceRates_MH_nodeath.Rdata")
  write.csv(MHIncidence, "outputs/IncidenceRates_MH_nodeath.csv")
  
  ## Incidence by MH - grouped####
  Pooled<-Results%>%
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

  #Run across all sources of HF
    fit<- glm(HF ~ mh2019, offset = log(pt), data = Pooled, family = poisson())
    
    Vcov <- vcovCL(
      fit,
      cluster = Pooled[, c("practice")])
    
    out<-contrast(emmeans(fit, ~ mh2019, vcov. = Vcov), method = "trt.vs.ctrl")
    out<-summary(out, type="response")
    out$mh2019<-sub(" / none$", "", out$contrast)

    IR<-summary(emmeans(fit, ~ mh2019, offset = 0), vcov. = Vcov, type = "response")
 
    
    Strat<-merge(out, IR, by="mh2019", all.x=TRUE, all.y=TRUE)
  

  Strat$IRR<-round(Strat$ratio, 2)
  Strat$rate<-round(Strat$rate*1000, 2)
  Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
  Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)
  Strat$p.value<-round(Strat$p.value, 5)
  Strat$lowerIRR = round((Strat$ratio - 1.96*Strat$SE.x), 2)
  Strat$upperIRR = round((Strat$ratio + 1.96*Strat$SE.x), 2)
  
  MHIncidence<-select(Strat,  mh2019, IRR, lowerIRR, upperIRR, p.value, rate, lowerrate, upperrate)
  
  save(MHIncidence, file="outputs/IncidenceRates_MHGroup_nodeath.Rdata")
  write.csv(MHIncidence, "outputs/IncidenceRates_MHGroup_nodeath.csv")