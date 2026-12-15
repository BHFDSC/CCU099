################### Annual incidence: main cohort####################

#Based on previous graph, take HES position 3 as it is most in line with GP

source("<FILE PATH>/CCU099_01_Functs.R")

load("data/IncidenceData.Rdata")

outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")

#Raw numbers

Raw<-lapply(Results, function(df) {
  df<-df%>%
    group_by(case2019, covidperiod)%>%
    mutate(HF = round5(sum(HF)),
           pt = round5(sum(pt)),
           covidperiod =  factor(covidperiod, levels = c(5, 1, 2, 3, 4)))%>%
    select(case2019, HF, pt, covidperiod)%>%
    distinct()%>%
    ungroup()
})

names(Raw)<-outcome

rawnumbers <- bind_rows(Raw,  .id = "Outcome")
write.csv(rawnumbers, "outputs/AnnualRawNumbers.csv")


RawMH<-lapply(Results, function(df) {
  df<-df%>%
    group_by(mh2019, covidperiod)%>%
    mutate(HF = round5(sum(HF)),
           pt = round5(sum(pt)),
           covidperiod =  factor(covidperiod, levels = c(5, 1, 2, 3, 4)))%>%
    select(case2019, HF, pt, covidperiod)%>%
    distinct()%>%
    ungroup()
})

names(RawMH)<-outcome

rawnumbersMH <- bind_rows(RawMH,  .id = "Outcome")
write.csv(rawnumbersMH, "outputs/AnnualRawNumbersMH.csv")

## Annual incidence by case status ##

Pooled<-lapply(Results, function(df) {
  df<-df%>%
    group_by(case2019, practice, covidperiod)%>%
    mutate(HF = sum(HF),
           pt = sum(pt),
           covidperiod =  factor(covidperiod, levels = c(5, 1, 2, 3, 4)))%>%
    select(case2019, practice, HF, pt, covidperiod)%>%
    distinct()%>%
    ungroup()
})

#Just want incidence so stratify completely

rates<- lapply(Pooled, function(df){
  lapply(split(df, df$covidperiod), function(dat) {
  fit<- glm(HF ~ case2019,
      offset = log(pt),
      family = poisson(),
      data = dat)
  
  Vcov <- vcovCL(
    fit,
    cluster = dat[, c("practice")])

as.data.frame(summary(
    emmeans(fit, ~ case2019, offset = 0), vcov. = Vcov, type = "response"))
})
})


names(rates)<-outcome

model_1 <- bind_rows(rates$anyhf_13, .id = "Period")%>%
  mutate(outcome = "Any")
model_2 <- bind_rows(rates$hfgp, .id = "Period")%>%
  mutate(outcome = "GP")
model_3 <- bind_rows(rates$hfhes_onethree, .id = "Period")%>%
  mutate(outcome = "HES")
model_4 <- bind_rows(rates$hfnhfa, .id = "Period")%>%
  mutate(outcome = "NHFA")
model_5 <- bind_rows(rates$hfdeath, .id = "Period")%>%
  mutate(outcome = "death")

Strat<-rbind(model_1, model_2, model_3, model_4, model_5)

Strat$rate<-round(Strat$rate*1000, 2)
Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)

CaseAnnual<-select(Strat, outcome, Period, case2019, rate, lowerrate, upperrate)

save(CaseAnnual, file="outputs/CaseControlIncidenceRates_annual.Rdata")
write.csv(CaseAnnual, "outputs/CaseControlIncidenceRates_annual.csv")

## Annual incidence by MH group ##

Pooled<-lapply(Results, function(df) {
  df<-df%>%
    group_by(mh2019, practice, covidperiod)%>%
    mutate(HF = sum(HF),
           pt = sum(pt),
           covidperiod =  factor(covidperiod, levels = c(5, 1, 2, 3, 4)))%>%
    select(mh2019, practice, HF, pt, covidperiod)%>%
    distinct()%>%
    ungroup()
})

#Just want incidence so stratify completely

rates<- lapply(Pooled, function(df){
  lapply(split(df, df$covidperiod), function(dat) {
    fit<- glm(HF ~ mh2019,
              offset = log(pt),
              family = poisson(),
              data = dat)
    
    Vcov <- vcovCL(
      fit,
      cluster = dat[, c("practice")])
    
    as.data.frame(summary(
      emmeans(fit, ~ mh2019, offset = 0), vcov. = Vcov, type = "response"))
  })
})

names(rates)<-outcome

model_1 <- bind_rows(rates$anyhf_13, .id = "Period")%>%
  mutate(outcome = "Any")
model_2 <- bind_rows(rates$hfgp, .id = "Period")%>%
  mutate(outcome = "GP")
model_3 <- bind_rows(rates$hfhes_onethree, .id = "Period")%>%
  mutate(outcome = "HES")
model_4 <- bind_rows(rates$hfnhfa, .id = "Period")%>%
  mutate(outcome = "NHFA")
model_5 <- bind_rows(rates$hfdeath, .id = "Period")%>%
  mutate(outcome = "death")

Strat<-rbind(model_1, model_2, model_3, model_4, model_5)

Strat$rate<-round(Strat$rate*1000, 2)
Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)

MHAnnual<-select(Strat, outcome, Period, mh2019, rate, lowerrate, upperrate)

save(MHAnnual, file="outputs/IncidenceRates_annualMH.Rdata")
write.csv(MHAnnual, "outputs/IncidenceRates_annualMH.csv")

## Re-do with HES diagnoses grouped as other ##
Pooled<-lapply(Results, function(df) {
  df<-df%>%
    mutate(mh2019 = case_when(mh2019=="ocd" |mh2019=="ptsd"|mh2019=="personality disorder"|mh2019=="eating disorder"| mh2019=="dissociative disorder" ~ "other",
                       TRUE ~ mh2019),
           mh2019 = relevel(factor(mh2019), ref = "none"))%>%
    group_by(mh2019, practice, covidperiod)%>%
    mutate(HF = sum(HF),
           pt = sum(pt),
           covidperiod =  factor(covidperiod, levels = c(5, 1, 2, 3, 4)))%>%
    select(mh2019, practice, HF, pt, covidperiod)%>%
    distinct()%>%
    ungroup()
})

#Just want incidence so stratify completely

rates<- lapply(Pooled, function(df){
  lapply(split(df, df$covidperiod), function(dat) {
    fit<- glm(HF ~ mh2019,
              offset = log(pt),
              family = poisson(),
              data = dat)
    
    Vcov <- vcovCL(
      fit,
      cluster = dat[, c("practice")])
    
    as.data.frame(summary(
      emmeans(fit, ~ mh2019, offset = 0), vcov. = Vcov, type = "response"))
  })
})

names(rates)<-outcome

model_1 <- bind_rows(rates$anyhf_13, .id = "Period")%>%
  mutate(outcome = "Any")
model_2 <- bind_rows(rates$hfgp, .id = "Period")%>%
  mutate(outcome = "GP")
model_3 <- bind_rows(rates$hfhes_onethree, .id = "Period")%>%
  mutate(outcome = "HES")
model_4 <- bind_rows(rates$hfnhfa, .id = "Period")%>%
  mutate(outcome = "NHFA")
model_5 <- bind_rows(rates$hfdeath, .id = "Period")%>%
  mutate(outcome = "death")

Strat<-rbind(model_1, model_2, model_3, model_4, model_5)

Strat$rate<-round(Strat$rate*1000, 2)
Strat$lowerrate<-round(Strat$asymp.LCL*1000, 2)
Strat$upperrate<-round(Strat$asymp.UCL*1000, 2)

MHAnnualGrouped<-select(Strat, outcome, Period, mh2019, rate, lowerrate, upperrate)

save(MHAnnualGrouped, file="outputs/IncidenceRates_annualMH_grouped.Rdata")
write.csv(MHAnnualGrouped, "outputs/IncidenceRates_annualMH_grouped.csv")

## Graphs of incidence ####

#Graph labels
load("outputs/CaseControlIncidenceRates_annual.Rdata")
CaseAnnualGraph<-CaseAnnual%>%
  mutate(case = case_when(case2019==1 ~ "SCMI",
                          TRUE ~ "No SCMI"),
         Period_lab = case_when(Period == "1" ~ "Nov 19 - Mar 20",
                             Period == "2" ~ "Mar 20 - Mar 21",
                             Period == "3" ~ "Apr 21 - Mar 22",
                             Period == "4" ~ "Apr 22 - Mar 23",
                             Period == "5" ~ "Apr 23 - Mar 24",
                             TRUE ~ Period),
         Period_lab = factor(Period_lab, levels = c("Nov 19 - Mar 20",  "Mar 20 - Mar 21","Apr 21 - Mar 22","Apr 22 - Mar 23","Apr 23 - Mar 24")))

Any<-CaseAnnualGraph%>%
  filter(outcome =="Any")

Any<-ggplot()+
  geom_line(data = Any, stat="identity", aes(x=Period_lab, y=rate, colour=case, group=case))+
  geom_ribbon(data = Any, aes(x=Period_lab, ymin=lowerrate, ymax=upperrate, group=case, fill=case), alpha=0.5)+
  theme_classic()+
  guides(color="none")+
  theme(legend.position = c(0.2, 0.9),  legend.text = element_text(colour = "black", size = 16), legend.title = element_text(colour = "black", size = 18))+
  scale_y_continuous(limits = c(0, 10), breaks = seq(0,10,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Period", y = "Incidence per 1,000 PYAR", fill="SCMI status")
Any
ggsave("outputs/AnyIncidence_SCMI.pdf",plot = Any)

## SCMI vs no SCMI by source####
SCMI<-ggplot()+
  geom_line(data = CaseAnnualGraph, stat="identity", aes(x=Period_lab, y=rate, colour=outcome, group=outcome))+
  geom_ribbon(data = CaseAnnualGraph, aes(x=Period_lab, ymin=lowerrate, ymax=upperrate, group=outcome, fill=outcome), alpha=0.5)+
  theme_classic()+
  guides(color="none")+
  theme(legend.position = c(0.1, 0.78),  legend.text = element_text(colour = "black", size = 8), legend.title = element_text(colour = "black", size = 10))+
  scale_y_continuous(limits = c(0, 10), breaks = seq(0,10,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Period", y = "Incidence per 1,000 PYAR", fill="source")+
  facet_wrap( ~ case, scales = "free")

SCMI
ggsave("outputs/IncidenceBySource.pdf",plot = SCMI)


# By diagnosis
load("outputs/IncidenceRates_annualMH.Rdata")

MHAnnualGraph<-MHAnnual%>%
  mutate(Period_lab = case_when(Period == "1" ~ "Nov 19 - Mar 20",
                                Period == "2" ~ "Mar 20 - Mar 21",
                                Period == "3" ~ "Apr 21 - Mar 22",
                                Period == "4" ~ "Apr 22 - Mar 23",
                                Period == "5" ~ "Apr 23 - Mar 24",
                                TRUE ~ Period),
         Period_lab = factor(Period_lab, levels = c("Nov 19 - Mar 20",  "Mar 20 - Mar 21","Apr 21 - Mar 22","Apr 22 - Mar 23","Apr 23 - Mar 24")),
         case = case_when(mh2019 == "bipolar" ~ "Bipolar",
                          mh2019 == "depression" ~ "C depression",
                          mh2019 == "mhsds contact" ~ "MHS contact",
                          mh2019 == "psychosis" ~ "Psychosis",
                          mh2019 == "schizophrenia" ~ "Schizophrenia",
                          mh2019 == "none" ~ "None",
                          mh2019 == "personality disorder" ~ "PD",
                          mh2019 == "ocd" ~ "OCD",
                          mh2019 == "eating disorder" ~ "ED",
                          mh2019 == "dissociative disorder" ~ "DD",
                          mh2019 == "ptsd" ~ "PTSD",
                          TRUE ~ mh2019),
         case = factor(case, levels =c("Schizophrenia", "Bipolar", "Psychosis", "C depression", "MHS contact", "PD", "OCD", "ED", "DD", "PTSD", "None")))


AnyT<-MHAnnualGraph%>%
  filter(outcome=="Any" & mh2019!="ocd" &mh2019!="ptsd" & mh2019!="ptsd")

AnyDiag<-ggplot()+
  geom_line(data = AnyT, stat="identity", aes(x=Period_lab, y=rate, colour=case, group=case))+
  geom_ribbon(data = AnyT, aes(x=Period_lab, ymin=lowerrate, ymax=upperrate, group=case, fill=case), alpha=0.5)+
  theme_classic()+
  guides(color="none")+
  guides(fill = guide_legend(nrow = 1, byrow = TRUE))+
  theme(legend.position = c(0.4, 0.95),  legend.text = element_text(colour = "black", size = 8), legend.title = element_text(colour = "black", size = 10))+
  scale_y_continuous(limits = c(0, 12), breaks = seq(0,10,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Period", y = "Incidence per 1,000 PYAR", fill="SCMI diagnosis")
AnyDiag

load("outputs/IncidenceRates_annualMH_grouped.Rdata")
MHAnnualGraph1<-MHAnnualGrouped%>%
  mutate(Period_lab = case_when(Period == "1" ~ "Nov 19 - Mar 20",
                                Period == "2" ~ "Mar 20 - Mar 21",
                                Period == "3" ~ "Apr 21 - Mar 22",
                                Period == "4" ~ "Apr 22 - Mar 23",
                                Period == "5" ~ "Apr 23 - Mar 24",
                                TRUE ~ Period),
         Period_lab = factor(Period_lab, levels = c("Nov 19 - Mar 20",  "Mar 20 - Mar 21","Apr 21 - Mar 22","Apr 22 - Mar 23","Apr 23 - Mar 24")),
         case = case_when(mh2019 == "bipolar" ~ "Bipolar",
                          mh2019 == "depression" ~ "Complex depression",
                          mh2019 == "mhsds contact" ~ "MHS contact",
                          mh2019 == "psychosis" ~ "Psychosis",
                          mh2019 == "schizophrenia" ~ "Schizophrenia",
                          mh2019 == "none" ~ "None",
                          mh2019 == "other" ~ "Other",
                          TRUE ~ mh2019),
         case = factor(case, levels =c("Schizophrenia", "Bipolar", "Psychosis", "Complex depression", "MHS contact", "Other", "None")))


AnyT1<-MHAnnualGraph1%>%
  filter(outcome=="Any")

AnyDiag<-ggplot()+
  geom_line(data = AnyT1, stat="identity", aes(x=Period_lab, y=rate, colour=case, group=case))+
  geom_ribbon(data = AnyT1, aes(x=Period_lab, ymin=lowerrate, ymax=upperrate, group=case, fill=case), alpha=0.5)+
  theme_classic()+
  guides(color="none")+
  guides(fill = guide_legend(nrow = 1, byrow = TRUE))+
  theme(legend.position = c(0.4, 0.9),  legend.text = element_text(colour = "black", size = 8), legend.title = element_text(colour = "black", size = 10))+
  scale_y_continuous(limits = c(0, 10), breaks = seq(0,10,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Period", y = "Incidence per 1,000 PYAR", fill="SCMI diagnosis")
AnyDiag
ggsave("outputs/AnyDiag.pdf",plot = AnyDiag)

GPT<-MHAnnualGraph1%>%
  filter(outcome=="GP")

GPDiag<-ggplot()+
  geom_line(data = GPT, stat="identity", aes(x=Period_lab, y=rate, colour=case, group=case))+
  geom_ribbon(data = GPT, aes(x=Period_lab, ymin=lowerrate, ymax=upperrate, group=case, fill=case), alpha=0.5)+
  theme_classic()+
  guides(color="none")+
  guides(fill = guide_legend(nrow = 1, byrow = TRUE))+
  theme(legend.position = c(0.4, 0.9),  legend.text = element_text(colour = "black", size = 8), legend.title = element_text(colour = "black", size = 10))+
  scale_y_continuous(limits = c(0, 10), breaks = seq(0,10,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Period", y = "Incidence per 1,000 PYAR", fill="SCMI diagnosis")

GPDiag
ggsave("outputs/GPDiagGraph.pdf",plot = GPDiag)

HEST<-MHAnnualGraph1%>%
  filter(outcome=="HES")

HESDiag<-ggplot()+
  geom_line(data = HEST, stat="identity", aes(x=Period_lab, y=rate, colour=case, group=case))+
  geom_ribbon(data = HEST, aes(x=Period_lab, ymin=lowerrate, ymax=upperrate, group=case, fill=case), alpha=0.5)+
  theme_classic()+
  guides(color="none")+
  guides(fill = guide_legend(nrow = 1, byrow = TRUE))+
  theme(legend.position = c(0.4, 0.9),  legend.text = element_text(colour = "black", size = 8), legend.title = element_text(colour = "black", size = 10))+
  scale_y_continuous(limits = c(0, 10), breaks = seq(0,10,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Period", y = "Incidence per 1,000 PYAR", fill="SCMI diagnosis")
HESDiag
ggsave("outputs/HESDiagGraph.pdf",plot = HESDiag)

NHFAT<-MHAnnualGraph1%>%
  filter(outcome=="NHFA")

NHFADiag<-ggplot()+
  geom_line(data = NHFAT, stat="identity", aes(x=Period_lab, y=rate, colour=case, group=case))+
  geom_ribbon(data = NHFAT, aes(x=Period_lab, ymin=lowerrate, ymax=upperrate, group=case, fill=case), alpha=0.5)+
  theme_classic()+
  guides(color="none")+
  guides(fill = guide_legend(nrow = 1, byrow = TRUE))+
  theme(legend.position = c(0.4, 0.9),  legend.text = element_text(colour = "black", size = 8), legend.title = element_text(colour = "black", size = 10))+
  scale_y_continuous(limits = c(0, 10), breaks = seq(0,10,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Period", y = "Incidence per 1,000 PYAR", fill="SCMI diagnosis")
NHFADiag
ggsave("outputs/NHFADiagGraph.pdf",plot = NHFADiag)

DeathT<-MHAnnualGraph1%>%
  filter(outcome=="death")

DeathDiag<-ggplot()+
  geom_line(data = DeathT, stat="identity", aes(x=Period_lab, y=rate, colour=case, group=case))+
  geom_ribbon(data = DeathT, aes(x=Period_lab, ymin=lowerrate, ymax=upperrate, group=case, fill=case), alpha=0.5)+
  theme_classic()+
  guides(color="none")+
  guides(fill = guide_legend(nrow = 1, byrow = TRUE))+
  theme(legend.position = c(0.4, 0.9),  legend.text = element_text(colour = "black", size = 8), legend.title = element_text(colour = "black", size = 10))+
  scale_y_continuous(limits = c(0, 10), breaks = seq(0,10,by = 1))+
  theme(axis.text.x = element_text(size = 14, angle = 90, vjust = 0.5, hjust=1))+
  theme(axis.text.y = element_text(size = 14))+
  theme(axis.title.x=element_text(size=16))+
  theme(axis.title.y=element_text(size=16))+
  labs( x="Period", y = "Incidence per 1,000 PYAR", fill="SCMI diagnosis")
DeathDiag
ggsave("outputs/DeathDiagGraph.pdf",plot = DeathDiag)

####Check matched pairs####

AnyHF<-Results[[1]]

save(AnyHF, file ="data/AnyHF.Rdata")

load("data/AnyHF.Rdata")

#Select pairs that have at least one incidence of HF
HF<-AnyHF%>%
  group_by(pair_id)%>%
  mutate(PairHF = sum(HF))%>%
  filter(PairHF>0)

HFPeriod<-HF%>%
  group_by(pair_id, case2019, covidperiod)%>%
  summarise(PeriodHF = sum(HF),
         PeriodPT = sum(pt))

SMIRate<-HFPeriod%>%
  ungroup()%>%
  group_by(case2019, covidperiod)%>%
  summarise(countHF = sum(PeriodHF),
            countPT = sum(PeriodPT),
    rate = sum(PeriodHF)/sum(PeriodPT))

SMIRatio<-SMIRate%>%
  select(-rate)%>%
  group_by(covidperiod)%>%
  pivot_wider(names_from= "case2019", values_from= c("countHF", "countPT"))%>%
  summarise(PTratio = countPT_1/countPT_0,
            HFratio = countHF_1/countHF_0)

NoHFPT<-HFPeriod%>%
  ungroup()%>%
  filter(PeriodHF==0)%>%
  group_by(case2019, covidperiod)%>%
  summarise(countPT = sum(PeriodPT))%>%
  group_by(covidperiod)%>%
  pivot_wider(names_from= "case2019", values_from= "countPT", names_prefix = "countPT_")%>%
  summarise(PTratio = countPT_1/countPT_0)
  

  


