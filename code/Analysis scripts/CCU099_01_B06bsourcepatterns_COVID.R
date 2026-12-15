############### Source patterns and sensitivity/specificity: main cohort################

rm(list = ls(all.names = TRUE))

source("<FILE PATH>/CCU099_01_Functs.R")

load("data/completecase.Rdata")
load("data/source_13.Rdata")

source<-source_13%>%
  filter(person_id %in% completecase$person_id)%>%
  group_by(person_id)%>%
  mutate(timepoint = row_number())

## Delay to diagnosis ####
diag<-select(completecase, person_id, mh2019)
source<-merge(x=source, y=diag, by="person_id", all.x=TRUE, all.y=FALSE)

source_first<-source%>%
  group_by(person_id)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date == mindate)%>%
  select(-source, -diff, -mindate, -timepoint)%>%
  pivot_wider(names_from = value, values_from = value)%>%
  mutate(source_1 = paste0(GP, HES, NHFA, Death))%>%
  mutate(source_1 = gsub("NA", "", source_1))%>%
  select(-GP, -HES, -NHFA, -Death)%>%
  rename(date_1 = date)%>%
  distinct()

source_second<-source%>%
  group_by(person_id)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date != mindate)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date == mindate)%>%
  select(-source, -diff, -mindate, -timepoint)%>%
  pivot_wider(names_from = value, values_from = value)%>%
  mutate(source_2 = paste0(GP, HES, NHFA, Death))%>%
  mutate(source_2 = gsub("NA", "", source_2))%>%
  select(-GP, -HES, -NHFA, -Death, -case2019, -mh2019)%>%
  rename(date_2 = date)%>%
  distinct()

source_third<-source%>%
  group_by(person_id)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date != mindate)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date != mindate)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date == mindate)%>%
  select(-source, -diff, -mindate, -timepoint)%>%
  pivot_wider(names_from = value, values_from = value)%>%
  mutate(source_3 = paste0(GP, HES, NHFA, Death))%>%
  mutate(source_3 = gsub("NA", "", source_3))%>%
  select(-GP, -HES, -NHFA, -Death, -case2019, -mh2019)%>%
  rename(date_3 = date)%>%
  distinct()


source_fourth<-source%>%
  group_by(person_id)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date != mindate)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date != mindate)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date != mindate)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date == mindate)%>%
  select(-source, -diff, -mindate, -timepoint)%>%
  pivot_wider(names_from = value, values_from = value)%>%
  mutate(source_4 = paste0(Death))%>%
  mutate(source_4 = gsub("NA", "", source_4))%>%
  select(-Death, -case2019, -mh2019)%>%
  rename(date_4 = date)%>%
  distinct()

source_all <-merge(x=source_first, y=source_second, by="person_id", all.x=TRUE, all.y=FALSE)
source_all <-merge(x=source_all, y=source_third, by="person_id", all.x=TRUE, all.y=FALSE)
source_all <-merge(x=source_all, y=source_fourth, by="person_id", all.x=TRUE, all.y=FALSE)

source_all<-source_all%>%
  mutate(diff_1 = date_2 - date_1,
         diff_2 = date_3 - date_2,
         diff_3 = date_4 - date_3)

save(source_all, file="data/source_all.Rdata")

#Calculate primary source by COVID period
source_all$period<-case_when(source_all$date_1<=as.Date("2020-03-22") ~ "pre-covid",
                             source_all$date_1<=as.Date("2021-03-31") ~ "covid",
                             TRUE ~ "post-covid")

PrimaryCase<-source_all%>%
  select(case2019, source_1)%>%
  mutate(FirstGP = case_when(grepl("GP", source_1) ~ 1,
                             TRUE ~ 0),
         FirstHES = case_when(grepl("HES", source_1) ~ 1,
                             TRUE ~ 0),
         FirstNHFA = case_when(grepl("NHFA", source_1) ~ 1,
                             TRUE ~ 0),
         FirstDeath = case_when(grepl("Death", source_1) ~ 1,
                             TRUE ~ 0))%>%
  group_by(case2019)%>%
  mutate(CaseTotal = round5(n()),
         FirstGP = round5(sum(FirstGP)),
         FirstHES = round5(sum(FirstHES)),
         FirstNHFA = round5(sum(FirstNHFA)),
         FirstDeath = round5(sum(FirstDeath)),
         GPPerc = round(FirstGP/CaseTotal*100, 2),
         HESPerc = round(FirstHES/CaseTotal*100, 2),
         NHFAPerc = round(FirstNHFA/CaseTotal*100, 2),
         DeathPerc = round(FirstDeath/CaseTotal*100, 2),
         )%>%
  select(-source_1)%>%
  distinct()

PrimaryMH<-source_all%>%
  select(mh2019, source_1)%>%
  mutate(mhcomb = case_when(mh2019=="dissociative disorder" | mh2019=="eating disorder" |mh2019=="ocd" |mh2019=="personality disorder" |mh2019=="ptsd" ~ "Other",
                            TRUE ~ mh2019))%>%
  select(-mh2019)%>%
  mutate(FirstGP = case_when(grepl("GP", source_1) ~ 1,
                             TRUE ~ 0),
         FirstHES = case_when(grepl("HES", source_1) ~ 1,
                              TRUE ~ 0),
         FirstNHFA = case_when(grepl("NHFA", source_1) ~ 1,
                               TRUE ~ 0),
         FirstDeath = case_when(grepl("Death", source_1) ~ 1,
                                TRUE ~ 0))%>%
  group_by(mhcomb)%>%
  mutate(CaseTotal = round5(n()),
         FirstGP = round5(sum(FirstGP)),
         FirstHES = round5(sum(FirstHES)),
         FirstNHFA = round5(sum(FirstNHFA)),
         FirstDeath = round5(sum(FirstDeath)),
         GPPerc = round(FirstGP/CaseTotal*100, 2),
         HESPerc = round(FirstHES/CaseTotal*100, 2),
         NHFAPerc = round(FirstNHFA/CaseTotal*100, 2),
         DeathPerc = round(FirstDeath/CaseTotal*100, 2),
  )%>%
  select(-source_1)%>%
  distinct()
  

PrimaryCaseCovid<-source_all%>%
  select(case2019, source_1, period)%>%
  mutate(FirstGP = case_when(grepl("GP", source_1) ~ 1,
                             TRUE ~ 0),
         FirstHES = case_when(grepl("HES", source_1) ~ 1,
                              TRUE ~ 0),
         FirstNHFA = case_when(grepl("NHFA", source_1) ~ 1,
                               TRUE ~ 0),
         FirstDeath = case_when(grepl("Death", source_1) ~ 1,
                                TRUE ~ 0))%>%
  group_by(period, case2019)%>%
  mutate(CaseTotal = round5(n()),
         FirstGP = round5(sum(FirstGP)),
         FirstHES = round5(sum(FirstHES)),
         FirstNHFA = round5(sum(FirstNHFA)),
         FirstDeath = round5(sum(FirstDeath)),
         GPPerc = round(FirstGP/CaseTotal*100, 2),
         HESPerc = round(FirstHES/CaseTotal*100, 2),
         NHFAPerc = round(FirstNHFA/CaseTotal*100, 2),
         DeathPerc = round(FirstDeath/CaseTotal*100, 2),
  )%>%
  select(-source_1)%>%
  distinct()

PrimaryMHCovid<-source_all%>%
  mutate(mhcomb = case_when(mh2019=="dissociative disorder" | mh2019=="eating disorder" |mh2019=="ocd" |mh2019=="personality disorder" |mh2019=="ptsd" ~ "Other",
                            TRUE ~ mh2019))%>%
  mutate(source_1 = case_when(grepl("GP", source_1) ~ "GP",
                              grepl("HES", source_1) ~ "HES",
                              grepl("NHFA", source_1) ~ "NHFA",
                              grepl("Death", source_1) ~ "Death",
                              TRUE ~ "Other"
  ))%>%
  select(mhcomb, source_1, period)%>%
  mutate(FirstGP = case_when(grepl("GP", source_1) ~ 1,
                             TRUE ~ 0),
         FirstHES = case_when(grepl("HES", source_1) ~ 1,
                              TRUE ~ 0),
         FirstNHFA = case_when(grepl("NHFA", source_1) ~ 1,
                               TRUE ~ 0),
         FirstDeath = case_when(grepl("Death", source_1) ~ 1,
                                TRUE ~ 0))%>%
  group_by(period, mhcomb)%>%
  mutate(CaseTotal = round5(n()),
         FirstGP = round5(sum(FirstGP)),
         FirstHES = round5(sum(FirstHES)),
         FirstNHFA = round5(sum(FirstNHFA)),
         FirstDeath = round5(sum(FirstDeath)),
         GPPerc = round(FirstGP/CaseTotal*100, 2),
         HESPerc = round(FirstHES/CaseTotal*100, 2),
         NHFAPerc = round(FirstNHFA/CaseTotal*100, 2),
         DeathPerc = round(FirstDeath/CaseTotal*100, 2),
  )%>%
  select(-source_1)%>%
  distinct()

write.csv(PrimaryCase, "outputs/PrimaryCase.csv")
write.csv(PrimaryMH, "outputs/PrimaryMH.csv")
write.csv(PrimaryCaseCovid, "outputs/PrimaryCaseCovid.csv")
write.csv(PrimaryMHCovid, "outputs/PrimaryMHCovid.csv")


Sankey<-source_all%>%
  group_by(source_1)%>%
  mutate(count_1 = n())%>%
  group_by(source_1, source_2)%>%
  mutate(count_2 = n())%>%
  group_by(source_1, source_2, source_3)%>%
  mutate(count_3 = n())%>%
  group_by(source_1, source_2, source_3, source_4)%>%
  mutate(count_4 = n())%>%
  select(source_1, source_2, source_3, source_4, count_1, count_2, count_3, count_4)%>%
  distinct()%>%
  filter(count_1 >9 & count_2>9 & count_3>9 & count_4>9)%>%
  mutate(count_1 = round5(count_1),
         count_2 = round5(count_2),
         count_3 = round5(count_3),
         count_4 = round5(count_4))

Sankeycase<-source_all%>%
  group_by(source_1, case2019)%>%
  mutate(count_1 = n())%>%
  group_by(source_1, source_2, case2019)%>%
  mutate(count_2 = n())%>%
  group_by(source_1, source_2, source_3, case2019)%>%
  mutate(count_3 = n())%>%
  group_by(source_1, source_2, source_3, source_4, case2019)%>%
  mutate(count_4 = n())%>%
  select(source_1, source_2, source_3, source_4, count_1, count_2, count_3, count_4, case2019)%>%
  distinct()%>%
  filter(count_1 >9 & count_2>9 & count_3>9 & count_4>9)%>%
  mutate(count_1 = round5(count_1),
         count_2 = round5(count_2),
         count_3 = round5(count_3),
         count_4 = round5(count_4))

SankeySchiz<-source_all%>%
  filter(mh2019=="schizophrenia")%>%
  group_by(source_1)%>%
  mutate(count_1 = n())%>%
  group_by(source_1, source_2)%>%
  mutate(count_2 = n())%>%
  group_by(source_1, source_2, source_3)%>%
  mutate(count_3 = n())%>%
  group_by(source_1, source_2, source_3, source_4)%>%
  mutate(count_4 = n())%>%
  select(source_1, source_2, source_3, source_4, count_1, count_2, count_3, count_4)%>%
  distinct()%>%
  filter(count_1 >9 & count_2>9 & count_3>9 & count_4>9)%>%
  mutate(count_1 = round5(count_1),
         count_2 = round5(count_2),
         count_3 = round5(count_3),
         count_4 = round5(count_4))

SankeyPre
SankeyCov
SankeyPost

write.csv(Sankey, "outputs/Sankey.csv")
write.csv(Sankeycase, "outputs/SankeyCase.csv")
write.csv(SankeySchiz, "outputs/SankeySchiz.csv")

#HES GP
#HES death
#HES NHFA
#GP death
#GP NHFA
#death nhfa

SCMIHESGP<-source_13%>%
  filter(value == "GP" | value == "HES")%>%
  select(-diff, -source)%>%
  pivot_wider(names_from = value, values_from = date)%>%
  group_by(person_id)%>%
  arrange(person_id, GP, HES)%>%
  mutate(Backward = as.numeric(GP - HES),
         Forward = as.numeric(HES - GP),
         Backward = case_when(Backward<0 ~ NA,
                              Backward<1 ~ 0,
                             TRUE ~ Backward),
         Forward = case_when(Forward<0 ~ NA, 
                             Forward<1 ~ 0,
                             TRUE ~ Forward))%>%
  group_by(person_id)%>%
  mutate(n_forward  = case_when(Forward > 0 ~ 1, TRUE ~ 0),
         n_backward = case_when(Backward > 0 ~ 1, TRUE ~ 0))%>%
  group_by(case2019)%>%
  summarise(med_backward_any = median(Backward, na.rm=TRUE),
            low_backward_any = quantile(Backward, probs=0.25, na.rm=TRUE),
            hi_backward_any = quantile(Backward, probs=0.75, na.rm=TRUE),
            med_forward_any = median(Forward, na.rm=TRUE),
            low_forward_any = quantile(Forward, probs=0.25, na.rm=TRUE),
            hi_forward_any = quantile(Forward, probs=0.75, na.rm=TRUE),
            med_backward_ifdel = median(Backward[Backward!=0], na.rm=TRUE),
            low_backward_ifdel = quantile(Backward[Backward!=0], probs=0.25, na.rm=TRUE),
            hi_backward_ifdel = quantile(Backward[Backward!=0], probs=0.75, na.rm=TRUE),
            med_forward_ifdel = median(Forward[Forward!=0], na.rm=TRUE),
            low_forward_ifdel = quantile(Forward[Forward!=0], probs=0.25, na.rm=TRUE),
            hi_forward_ifdel = quantile(Forward[Forward!=0], probs=0.75, na.rm=TRUE),
            no_first = sum(is.na(GP)),
            no_second = sum(is.na(HES)),
            n_forward = sum(n_forward),
            n_backward = sum(n_backward),
            Total = n(),
            Group = "GPtoHES")

SCMIHESDeath<-source_13%>%
  filter(value == "HES" | value == "Death")%>%
  select(-diff, -source)%>%
  pivot_wider(names_from = value, values_from = date)%>%
  group_by(person_id)%>%
  arrange(person_id, HES, Death)%>%
  mutate(Backward = as.numeric(HES - Death),
         Forward = as.numeric(Death - HES),
         Backward = case_when(Backward<0 ~ NA,
                              Backward<1 ~ 0,
                              TRUE ~ Backward),
         Forward = case_when(Forward<0 ~ NA, 
                             Forward<1 ~ 0,
                             TRUE ~ Forward))%>%
  group_by(person_id)%>%
  mutate(n_forward  = case_when(Forward > 0 ~ 1, TRUE ~ 0),
         n_backward = case_when(Backward > 0 ~ 1, TRUE ~ 0))%>%
  group_by(case2019)%>%
  summarise(med_backward_any = median(Backward, na.rm=TRUE),
            low_backward_any = quantile(Backward, probs=0.25, na.rm=TRUE),
            hi_backward_any = quantile(Backward, probs=0.75, na.rm=TRUE),
            med_forward_any = median(Forward, na.rm=TRUE),
            low_forward_any = quantile(Forward, probs=0.25, na.rm=TRUE),
            hi_forward_any = quantile(Forward, probs=0.75, na.rm=TRUE),
            med_backward_ifdel = median(Backward[Backward!=0], na.rm=TRUE),
            low_backward_ifdel = quantile(Backward[Backward!=0], probs=0.25, na.rm=TRUE),
            hi_backward_ifdel = quantile(Backward[Backward!=0], probs=0.75, na.rm=TRUE),
            med_forward_ifdel = median(Forward[Forward!=0], na.rm=TRUE),
            low_forward_ifdel = quantile(Forward[Forward!=0], probs=0.25, na.rm=TRUE),
            hi_forward_ifdel = quantile(Forward[Forward!=0], probs=0.75, na.rm=TRUE),
            no_first = sum(is.na(HES)),
            no_second = sum(is.na(Death)),
            n_forward = sum(n_forward),
            n_backward = sum(n_backward),
            Total = n(),
            Group = "HEStoDeath")

SCMIHESNHFA<-source_13%>%
  filter(value == "HES" | value == "NHFA")%>%
  select(-diff, -source)%>%
  pivot_wider(names_from = value, values_from = date)%>%
  group_by(person_id)%>%
  arrange(person_id, HES, NHFA)%>%
  mutate(Backward = as.numeric(HES - NHFA),
         Forward = as.numeric(NHFA - HES),
         Backward = case_when(Backward<0 ~ NA,
                              Backward<1 ~ 0,
                              TRUE ~ Backward),
         Forward = case_when(Forward<0 ~ NA, 
                             Forward<1 ~ 0,
                             TRUE ~ Forward))%>%
  group_by(person_id)%>%
  mutate(n_forward  = case_when(Forward > 0 ~ 1, TRUE ~ 0),
         n_backward = case_when(Backward > 0 ~ 1, TRUE ~ 0))%>%
  group_by(case2019)%>%
  summarise(med_backward_any = median(Backward, na.rm=TRUE),
            low_backward_any = quantile(Backward, probs=0.25, na.rm=TRUE),
            hi_backward_any = quantile(Backward, probs=0.75, na.rm=TRUE),
            med_forward_any = median(Forward, na.rm=TRUE),
            low_forward_any = quantile(Forward, probs=0.25, na.rm=TRUE),
            hi_forward_any = quantile(Forward, probs=0.75, na.rm=TRUE),
            med_backward_ifdel = median(Backward[Backward!=0], na.rm=TRUE),
            low_backward_ifdel = quantile(Backward[Backward!=0], probs=0.25, na.rm=TRUE),
            hi_backward_ifdel = quantile(Backward[Backward!=0], probs=0.75, na.rm=TRUE),
            med_forward_ifdel = median(Forward[Forward!=0], na.rm=TRUE),
            low_forward_ifdel = quantile(Forward[Forward!=0], probs=0.25, na.rm=TRUE),
            hi_forward_ifdel = quantile(Forward[Forward!=0], probs=0.75, na.rm=TRUE),
            no_first = sum(is.na(HES)),
            no_second = sum(is.na(NHFA)),
            n_forward = sum(n_forward),
            n_backward = sum(n_backward),
            Total = n(),
            Group = "HEStoNHFA")

SCMIGPDeath<-source_13%>%
  filter(value == "GP" | value == "Death")%>%
  select(-diff, -source)%>%
  pivot_wider(names_from = value, values_from = date)%>%
  group_by(person_id)%>%
  arrange(person_id, GP, Death)%>%
  mutate(Backward = as.numeric(GP - Death),
         Forward = as.numeric(Death - GP),
         Backward = case_when(Backward<0 ~ NA,
                              Backward<1 ~ 0,
                              TRUE ~ Backward),
         Forward = case_when(Forward<0 ~ NA, 
                             Forward<1 ~ 0,
                             TRUE ~ Forward))%>%
  group_by(person_id)%>%
  mutate(n_forward  = case_when(Forward > 0 ~ 1, TRUE ~ 0),
         n_backward = case_when(Backward > 0 ~ 1, TRUE ~ 0))%>%
  group_by(case2019)%>%
  summarise(med_backward_any = median(Backward, na.rm=TRUE),
            low_backward_any = quantile(Backward, probs=0.25, na.rm=TRUE),
            hi_backward_any = quantile(Backward, probs=0.75, na.rm=TRUE),
            med_forward_any = median(Forward, na.rm=TRUE),
            low_forward_any = quantile(Forward, probs=0.25, na.rm=TRUE),
            hi_forward_any = quantile(Forward, probs=0.75, na.rm=TRUE),
            med_backward_ifdel = median(Backward[Backward!=0], na.rm=TRUE),
            low_backward_ifdel = quantile(Backward[Backward!=0], probs=0.25, na.rm=TRUE),
            hi_backward_ifdel = quantile(Backward[Backward!=0], probs=0.75, na.rm=TRUE),
            med_forward_ifdel = median(Forward[Forward!=0], na.rm=TRUE),
            low_forward_ifdel = quantile(Forward[Forward!=0], probs=0.25, na.rm=TRUE),
            hi_forward_ifdel = quantile(Forward[Forward!=0], probs=0.75, na.rm=TRUE),
            no_first = sum(is.na(GP)),
            no_second = sum(is.na(Death)),
            n_forward = sum(n_forward),
            n_backward = sum(n_backward),
            Total = n(),
            Group = "GPtoDeath")

SCMIGPNHFA<-source_13%>%
  filter(value == "GP" | value == "NHFA")%>%
  select(-diff, -source)%>%
  pivot_wider(names_from = value, values_from = date)%>%
  group_by(person_id)%>%
  arrange(person_id, GP, NHFA)%>%
  mutate(Backward = as.numeric(GP - NHFA),
         Forward = as.numeric(NHFA - GP),
         Backward = case_when(Backward<0 ~ NA,
                              Backward<1 ~ 0,
                              TRUE ~ Backward),
         Forward = case_when(Forward<0 ~ NA, 
                             Forward<1 ~ 0,
                             TRUE ~ Forward))%>%
  group_by(person_id)%>%
  mutate(n_forward  = case_when(Forward > 0 ~ 1, TRUE ~ 0),
         n_backward = case_when(Backward > 0 ~ 1, TRUE ~ 0))%>%
  group_by(case2019)%>%
  summarise(med_backward_any = median(Backward, na.rm=TRUE),
            low_backward_any = quantile(Backward, probs=0.25, na.rm=TRUE),
            hi_backward_any = quantile(Backward, probs=0.75, na.rm=TRUE),
            med_forward_any = median(Forward, na.rm=TRUE),
            low_forward_any = quantile(Forward, probs=0.25, na.rm=TRUE),
            hi_forward_any = quantile(Forward, probs=0.75, na.rm=TRUE),
            med_backward_ifdel = median(Backward[Backward!=0], na.rm=TRUE),
            low_backward_ifdel = quantile(Backward[Backward!=0], probs=0.25, na.rm=TRUE),
            hi_backward_ifdel = quantile(Backward[Backward!=0], probs=0.75, na.rm=TRUE),
            med_forward_ifdel = median(Forward[Forward!=0], na.rm=TRUE),
            low_forward_ifdel = quantile(Forward[Forward!=0], probs=0.25, na.rm=TRUE),
            hi_forward_ifdel = quantile(Forward[Forward!=0], probs=0.75, na.rm=TRUE),
            no_first = sum(is.na(GP)),
            no_second = sum(is.na(NHFA)),
            n_forward = sum(n_forward),
            n_backward = sum(n_backward),
            Total = n(),
            Group = "GPtoNHFA")

SCMIDeathNHFA<-source_13%>%
  filter(value == "NHFA" | value == "Death")%>%
  select(-diff, -source)%>%
  pivot_wider(names_from = value, values_from = date)%>%
  group_by(person_id)%>%
  arrange(person_id, NHFA, Death)%>%
  mutate(Backward = as.numeric(NHFA - Death),
         Forward = as.numeric(Death - NHFA),
         Backward = case_when(Backward<0 ~ NA,
                              Backward<1 ~ 0,
                              TRUE ~ Backward),
         Forward = case_when(Forward<0 ~ NA, 
                             Forward<1 ~ 0,
                             TRUE ~ Forward))%>%
  group_by(person_id)%>%
  mutate(n_forward  = case_when(Forward > 0 ~ 1, TRUE ~ 0),
         n_backward = case_when(Backward > 0 ~ 1, TRUE ~ 0))%>%
  group_by(case2019)%>%
  summarise(med_backward_any = median(Backward, na.rm=TRUE),
            low_backward_any = quantile(Backward, probs=0.25, na.rm=TRUE),
            hi_backward_any = quantile(Backward, probs=0.75, na.rm=TRUE),
            med_forward_any = median(Forward, na.rm=TRUE),
            low_forward_any = quantile(Forward, probs=0.25, na.rm=TRUE),
            hi_forward_any = quantile(Forward, probs=0.75, na.rm=TRUE),
            med_backward_ifdel = median(Backward[Backward!=0], na.rm=TRUE),
            low_backward_ifdel = quantile(Backward[Backward!=0], probs=0.25, na.rm=TRUE),
            hi_backward_ifdel = quantile(Backward[Backward!=0], probs=0.75, na.rm=TRUE),
            med_forward_ifdel = median(Forward[Forward!=0], na.rm=TRUE),
            low_forward_ifdel = quantile(Forward[Forward!=0], probs=0.25, na.rm=TRUE),
            hi_forward_ifdel = quantile(Forward[Forward!=0], probs=0.75, na.rm=TRUE),
            no_first = sum(is.na(NHFA)),
            no_second = sum(is.na(Death)),
            n_forward = sum(n_forward),
            n_backward = sum(n_backward),
            Total = n(),
            Group = "NHFAtoDeath")
  
SCMIDelay<-rbind(SCMIHESGP, SCMIHESDeath, SCMIHESNHFA, SCMIGPDeath, SCMIGPNHFA, SCMIDeathNHFA)  
SCMIDelay<-SCMIDelay%>%
  mutate(no_first = round5(no_first),
         no_second = round5(no_second),
         n_forward = round5(n_forward),
         n_backward = round5(n_backward),
         Total = round5(Total))
         
write.csv(SCMIDelay, "outputs/SCMIDelay.csv")

## Time until GP aware ####

SCMIGP<-source_all%>%
  filter(!grepl("GP", source_1))%>%
  mutate(GP = case_when(grepl("GP", source_2)|grepl("GP", source_3)|grepl("GP", source_4) ~ 1,
                        TRUE ~ 0),
         GPDate = case_when(grepl("GP", source_2) ~ date_2,
                            grepl("GP", source_3) ~ date_3,
                            grepl("GP", source_4) ~ date_4,
                            TRUE ~ NA_Date_),
         GPDiff = GPDate - date_1)%>%
  group_by(case2019, source_1)%>%
  summarise(medGPDiff = median(GPDiff, na.rm=TRUE),
            lowdGPDiff = quantile(GPDiff, probs=0.25, na.rm=TRUE),
            hiGPDiff = quantile(GPDiff, probs=0.75, na.rm=TRUE),
            Total = n(),
            NoGP = sum(is.na(GPDate)),
            GP = Total - NoGP)%>%
  mutate(Total = round5(Total),
         NoGP = round5(NoGP),
         GP = round5(GP))

DiagGP<-source_all%>%
  mutate(mhcomb = case_when(mh2019=="dissociative disorder" | mh2019=="eating disorder" |mh2019=="ocd" |mh2019=="personality disorder" |mh2019=="ptsd" ~ "Other",
                            TRUE ~ mh2019))%>%
  filter(!grepl("GP", source_1))%>%
  mutate(GP = case_when(grepl("GP", source_2)|grepl("GP", source_3)|grepl("GP", source_4) ~ 1,
                        TRUE ~ 0),
         GPDate = case_when(grepl("GP", source_2) ~ date_2,
                            grepl("GP", source_3) ~ date_3,
                            grepl("GP", source_4) ~ date_4,
                            TRUE ~ NA_Date_),
         GPDiff = GPDate - date_1)%>%
  group_by(mhcomb, source_1)%>%
  summarise(medGPDiff = median(GPDiff, na.rm=TRUE),
            lowdGPDiff = quantile(GPDiff, probs=0.25, na.rm=TRUE),
            hiGPDiff = quantile(GPDiff, probs=0.75, na.rm=TRUE),
            Total = n(),
            NoGP = sum(is.na(GPDate)),
            GP = Total - NoGP)%>%
  mutate(Total = round5(Total),
         NoGP = round5(NoGP),
         GP = round5(GP))

write.csv(SCMIGP, "outputs/SCMIGP.csv")
write.csv(DiagGP, "outputs/DiagGP.csv")

## Sensitivity and specificity ####

Sens<-source_all%>%
  mutate(EverGP = case_when(grepl("GP", source_1) |grepl("GP", source_2) |grepl("GP", source_3)|grepl("GP", source_4) ~ 1,
                            TRUE ~ 0),
         EverHES = case_when(grepl("HES", source_1) |grepl("HES", source_2) |grepl("HES", source_3)|grepl("HES", source_4) ~ 1,
                            TRUE ~ 0),
         EverNHFA = case_when(grepl("NHFA", source_1) |grepl("NHFA", source_2) |grepl("NHFA", source_3)|grepl("NHFA", source_4) ~ 1,
                              TRUE ~ 0),
         EverDeath = case_when(grepl("Death", source_1) |grepl("Death", source_2) |grepl("Death", source_3)|grepl("Death", source_4) ~ 1,
                            TRUE ~ 0),
         mhcomb = case_when(mh2019=="dissociative disorder" | mh2019=="eating disorder" |mh2019=="ocd" |mh2019=="personality disorder" |mh2019=="ptsd" ~ "Other",
                            TRUE ~ mh2019))

#For the covid period, limit it to events happening in the two years after, and just the one year after COVID
CovidSens<-source_all%>%
  filter(date_1<=as.Date("2022-03-31"))%>%
  mutate(EverGP = case_when(grepl("GP", source_1) |(grepl("GP", source_2) & date_2<=date_1+(365.25*2)) |(grepl("GP", source_3)& date_3<=date_1+(365.25*2))|(grepl("GP", source_4)& date_4<=date_1+(365.25*2)) ~ 1,
                            TRUE ~ 0), 
         EverHES = case_when(grepl("HES", source_1) |(grepl("HES", source_2) & date_2<=date_1+(365.25*2)) |(grepl("HES", source_3)& date_3<=date_1+(365.25*2))|(grepl("HES", source_4)& date_4<=date_1+(365.25*2)) ~ 1,
                             TRUE ~ 0),
         EverNHFA = case_when(grepl("NHFA", source_1) |(grepl("NHFA", source_2) & date_2<=date_1+(365.25*2)) |(grepl("NHFA", source_3)& date_3<=date_1+(365.25*2))|(grepl("NHFA", source_4)& date_4<=date_1+(365.25*2)) ~ 1,
                              TRUE ~ 0),
         EverDeath = case_when(grepl("Death", source_1) |(grepl("Death", source_2) & date_2<=date_1+(365.25*2)) |(grepl("Death", source_3)& date_3<=date_1+(365.25*2))|(grepl("Death", source_4)& date_4<=date_1+(365.25*2)) ~ 1,
                               TRUE ~ 0),
         mhcomb = case_when(mh2019=="dissociative disorder" | mh2019=="eating disorder" |mh2019=="ocd" |mh2019=="personality disorder" |mh2019=="ptsd" ~ "Other",
                            TRUE ~ mh2019))


SensCase<-Sens%>%
  mutate(GPPosHESNeg = case_when(EverGP == 1 & EverHES==0 ~1,
                                 TRUE ~ 0),
         GPNegHESPos = case_when(EverGP == 0 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPPosHESPos = case_when(EverGP == 1 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPNegHESNeg = case_when(EverGP == 0 & EverHES==0 ~1,
                                 TRUE ~ 0),
         NHFAPosHESNeg = case_when(EverNHFA == 1 & EverHES==0 ~1,
                                   TRUE ~ 0),
         NHFANegHESPos = case_when(EverNHFA == 0 & EverHES==1 ~1,
                                   TRUE ~ 0),
         NHFAPosHESPos = case_when(EverNHFA == 1 & EverHES==1 ~1,
                                   TRUE ~ 0),
         NHFANegHESNeg = case_when(EverNHFA == 0 & EverHES==0 ~1,
                                   TRUE ~ 0)
  )%>%
  group_by(case2019)%>%
  summarise(EverGP = sum(EverGP),
            EverHES = sum(EverHES),
            EverNHFA = sum(EverNHFA),
            EverDeath = sum(EverDeath),
            Total=n(),
            GPsens = round5(sum(GPPosHESPos)) / round5((sum(GPPosHESPos)+sum(GPNegHESPos)))*100,
            GPspec = round5(sum(GPNegHESNeg)) / round5((sum(GPNegHESNeg)+sum(GPPosHESNeg)))*100,
            NHFAsens = round5(sum(NHFAPosHESPos)) / round5((sum(NHFAPosHESPos)+sum(NHFANegHESPos)))*100,
            NHFAspec = round5(sum(NHFANegHESNeg)) / round5((sum(NHFANegHESNeg)+sum(NHFAPosHESNeg)))*100)%>%
  mutate(EverGP = round5(EverGP),
         EverHES = round5(EverHES),
         EverNHFA = round5(EverNHFA),
         EverDeath = round5(EverDeath),
         Total=round5(Total))

SensDiag<-Sens%>%
  mutate(GPPosHESNeg = case_when(EverGP == 1 & EverHES==0 ~1,
                                 TRUE ~ 0),
         GPNegHESPos = case_when(EverGP == 0 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPPosHESPos = case_when(EverGP == 1 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPNegHESNeg = case_when(EverGP == 0 & EverHES==0 ~1,
                                 TRUE ~ 0),
         NHFAPosHESNeg = case_when(EverNHFA == 1 & EverHES==0 ~1,
                                 TRUE ~ 0),
         NHFANegHESPos = case_when(EverNHFA == 0 & EverHES==1 ~1,
                                 TRUE ~ 0),
         NHFAPosHESPos = case_when(EverNHFA == 1 & EverHES==1 ~1,
                                 TRUE ~ 0),
         NHFANegHESNeg = case_when(EverNHFA == 0 & EverHES==0 ~1,
                                 TRUE ~ 0)
         )%>%
  group_by(mhcomb)%>%
  summarise(EverGP = sum(EverGP),
            EverHES = sum(EverHES),
            EverNHFA = sum(EverNHFA),
            EverDeath = sum(EverDeath),
            Total=n(),
            GPsens = round5(sum(GPPosHESPos)) / round5((sum(GPPosHESPos)+sum(GPNegHESPos)))*100,
            GPspec = round5(sum(GPNegHESNeg)) / round5((sum(GPNegHESNeg)+sum(GPPosHESNeg)))*100,
            NHFAsens = round5(sum(NHFAPosHESPos)) / round5((sum(NHFAPosHESPos)+sum(NHFANegHESPos)))*100,
            NHFAspec = round5(sum(NHFANegHESNeg)) / round5((sum(NHFANegHESNeg)+sum(NHFAPosHESNeg)))*100)%>%
  mutate(EverGP = round5(EverGP),
         EverHES = round5(EverHES),
         EverNHFA = round5(EverNHFA),
         EverDeath = round5(EverDeath),
         Total=round5(Total))

#Sensitivity during COVID
SensPreCovid<-CovidSens%>%
  filter(date_1<=as.Date("2020-03-22"))%>%
  mutate(GPPosHESNeg = case_when(EverGP == 1 & EverHES==0 ~1,
                                 TRUE ~ 0),
         GPNegHESPos = case_when(EverGP == 0 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPPosHESPos = case_when(EverGP == 1 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPNegHESNeg = case_when(EverGP == 0 & EverHES==0 ~1,
                                 TRUE ~ 0),
         NHFAPosHESNeg = case_when(EverNHFA == 1 & EverHES==0 ~1,
                                   TRUE ~ 0),
         NHFANegHESPos = case_when(EverNHFA == 0 & EverHES==1 ~1,
                                   TRUE ~ 0),
         NHFAPosHESPos = case_when(EverNHFA == 1 & EverHES==1 ~1,
                                   TRUE ~ 0),
         NHFANegHESNeg = case_when(EverNHFA == 0 & EverHES==0 ~1,
                                   TRUE ~ 0)
  )%>%
  group_by(case2019)%>%
  summarise(EverGP = sum(EverGP),
            EverHES = sum(EverHES),
            EverNHFA = sum(EverNHFA),
            EverDeath = sum(EverDeath),
            Total=n(),
            GPsens = round5(sum(GPPosHESPos)) / round5((sum(GPPosHESPos)+sum(GPNegHESPos)))*100,
            GPspec = round5(sum(GPNegHESNeg)) / round5((sum(GPNegHESNeg)+sum(GPPosHESNeg)))*100,
            NHFAsens = round5(sum(NHFAPosHESPos)) / round5((sum(NHFAPosHESPos)+sum(NHFANegHESPos)))*100,
            NHFAspec = round5(sum(NHFANegHESNeg)) / round5((sum(NHFANegHESNeg)+sum(NHFAPosHESNeg)))*100)%>%
  mutate(EverGP = round5(EverGP),
         EverHES = round5(EverHES),
         EverNHFA = round5(EverNHFA),
         EverDeath = round5(EverDeath),
         Total=round5(Total))

SensCovid<-CovidSens%>%
  filter(date_1>as.Date("2020-03-22") & date_1<=as.Date("2021-03-31"))%>%
  mutate(GPPosHESNeg = case_when(EverGP == 1 & EverHES==0 ~1,
                                 TRUE ~ 0),
         GPNegHESPos = case_when(EverGP == 0 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPPosHESPos = case_when(EverGP == 1 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPNegHESNeg = case_when(EverGP == 0 & EverHES==0 ~1,
                                 TRUE ~ 0),
         NHFAPosHESNeg = case_when(EverNHFA == 1 & EverHES==0 ~1,
                                   TRUE ~ 0),
         NHFANegHESPos = case_when(EverNHFA == 0 & EverHES==1 ~1,
                                   TRUE ~ 0),
         NHFAPosHESPos = case_when(EverNHFA == 1 & EverHES==1 ~1,
                                   TRUE ~ 0),
         NHFANegHESNeg = case_when(EverNHFA == 0 & EverHES==0 ~1,
                                   TRUE ~ 0)
  )%>%
  group_by(case2019)%>%
  summarise(EverGP = sum(EverGP),
            EverHES = sum(EverHES),
            EverNHFA = sum(EverNHFA),
            EverDeath = sum(EverDeath),
            Total=n(),
            GPsens = round5(sum(GPPosHESPos)) / round5((sum(GPPosHESPos)+sum(GPNegHESPos)))*100,
            GPspec = round5(sum(GPNegHESNeg)) / round5((sum(GPNegHESNeg)+sum(GPPosHESNeg)))*100,
            NHFAsens = round5(sum(NHFAPosHESPos)) / round5((sum(NHFAPosHESPos)+sum(NHFANegHESPos)))*100,
            NHFAspec = round5(sum(NHFANegHESNeg)) / round5((sum(NHFANegHESNeg)+sum(NHFAPosHESNeg)))*100)%>%
  mutate(EverGP = round5(EverGP),
         EverHES = round5(EverHES),
         EverNHFA = round5(EverNHFA),
         EverDeath = round5(EverDeath),
         Total=round5(Total))

SensPostCovid<-CovidSens%>%
  filter(date_1>as.Date("2021-03-31"))%>%
  mutate(GPPosHESNeg = case_when(EverGP == 1 & EverHES==0 ~1,
                                 TRUE ~ 0),
         GPNegHESPos = case_when(EverGP == 0 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPPosHESPos = case_when(EverGP == 1 & EverHES==1 ~1,
                                 TRUE ~ 0),
         GPNegHESNeg = case_when(EverGP == 0 & EverHES==0 ~1,
                                 TRUE ~ 0),
         NHFAPosHESNeg = case_when(EverNHFA == 1 & EverHES==0 ~1,
                                   TRUE ~ 0),
         NHFANegHESPos = case_when(EverNHFA == 0 & EverHES==1 ~1,
                                   TRUE ~ 0),
         NHFAPosHESPos = case_when(EverNHFA == 1 & EverHES==1 ~1,
                                   TRUE ~ 0),
         NHFANegHESNeg = case_when(EverNHFA == 0 & EverHES==0 ~1,
                                   TRUE ~ 0)
  )%>%
  group_by(case2019)%>%
  summarise(EverGP = sum(EverGP),
            EverHES = sum(EverHES),
            EverNHFA = sum(EverNHFA),
            EverDeath = sum(EverDeath),
            Total=n(),
            GPsens = round5(sum(GPPosHESPos)) / round5((sum(GPPosHESPos)+sum(GPNegHESPos)))*100,
            GPspec = round5(sum(GPNegHESNeg)) / round5((sum(GPNegHESNeg)+sum(GPPosHESNeg)))*100,
            NHFAsens = round5(sum(NHFAPosHESPos)) / round5((sum(NHFAPosHESPos)+sum(NHFANegHESPos)))*100,
            NHFAspec = round5(sum(NHFANegHESNeg)) / round5((sum(NHFANegHESNeg)+sum(NHFAPosHESNeg)))*100)%>%
  mutate(EverGP = round5(EverGP),
         EverHES = round5(EverHES),
         EverNHFA = round5(EverNHFA),
         EverDeath = round5(EverDeath),
         Total=round5(Total))

#Venn diagrams

VennCase<-Sens%>%
  group_by(case2019)%>%
  mutate(GP = case_when(EverGP==1 & EverHES==0 & EverNHFA==0 & EverDeath==0 ~ 1,
                        TRUE ~ 0),
         HES = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                         TRUE ~ 0),
         NHFA = case_when(EverGP==0 & EverHES==0 &EverNHFA ==1 & EverDeath==0  ~ 1,
                          TRUE ~ 0),
         Death = case_when(EverGP==0 & EverHES==0 &EverNHFA ==0 &EverDeath==1 ~ 1,
                           TRUE ~ 0),
         GPHES = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                           TRUE ~ 0),
         GPNHFA = case_when(EverGP==1 &  EverHES==0 & EverNHFA ==1 & EverDeath==0  ~ 1,
                            TRUE ~ 0),
         GPDeath = case_when(EverGP==1 & EverHES==0 &  EverNHFA==0 & EverDeath==1 ~ 1,
                             TRUE ~ 0),
         HESNHFA = case_when( EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==0 ~ 1,
                              TRUE ~ 0),
         HESDeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         NHFADeath = case_when(EverGP==0 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         GPNHFADeath = case_when(EverGP==1 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                                 TRUE ~ 0),
         GPHESNHFA = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==0  ~ 1,
                               TRUE ~ 0),
         GPHESDeath = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                                TRUE ~ 0),
         HESNHFADeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                                  TRUE ~ 0),
         All = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                         TRUE ~ 0))%>%
  summarise(EverGP = round5(sum(GP)),
            EverHES = round5(sum(HES)),
            EverNHFA = round5(sum(NHFA)),
            EverDeath = round5(sum(Death)),
            EverGPHES = round5(sum(GPHES)),
            EverGPNHFA = round5(sum(GPNHFA)),
            EverGPDeath = round5(sum(GPDeath)),
            EverHESNHFA = round5(sum(HESNHFA)),
            EverHESDeath = round5(sum(HESDeath)),
            EverNHFADeath = round5(sum(NHFADeath)),
            EverGPHESNHFA = round5(sum(GPHESNHFA)),
            EverGPHESDeath = round5(sum(GPHESDeath)),
            EverGPNHFADeath = round5(sum(GPNHFADeath)),
            EverHESNHFADeath = round5(sum(HESNHFADeath)),
            EverAll = round5(sum(All)),
            percGP = round(EverGP/round5(n())*100, 1),
            percHES = round(EverHES/round5(n())*100, 1),
            percNHFA = round(EverNHFA/round5(n())*100, 1),
            percDeath = round(EverDeath/round5(n())*100, 1),
            percGPHES = round(EverGPHES/round5(n())*100, 1),
            percGPNHFA = round(EverGPNHFA/round5(n())*100, 1),
            percGPDeath = round(EverGPDeath/round5(n())*100, 1),
            percHESNHFA = round(EverHESNHFA/round5(n())*100, 1),
            percHESDeath = round(EverHESDeath/round5(n())*100, 1),
            percNHFADeath = round(EverNHFADeath/round5(n())*100, 1),
            percGPHESNHFA = round(EverGPHESNHFA/round5(n())*100, 1),
            percGPHESDeath = round(EverGPHESDeath/round5(n())*100, 1),
            percGPNHFADeath = round(EverGPNHFADeath/round5(n())*100, 1),
            percHESNHFADeath = round(EverHESNHFADeath/round5(n())*100, 1),
            percAll = round(EverAll/round5(n())*100, 1))


VennPreCovid<-CovidSens%>%
  filter(date_1<=as.Date("2020-03-22"))%>%
  group_by(case2019)%>%
  mutate(GP = case_when(EverGP==1 & EverHES==0 & EverNHFA==0 & EverDeath==0 ~ 1,
                        TRUE ~ 0),
         HES = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                         TRUE ~ 0),
         NHFA = case_when(EverGP==0 & EverHES==0 &EverNHFA ==1 & EverDeath==0  ~ 1,
                          TRUE ~ 0),
         Death = case_when(EverGP==0 & EverHES==0 &EverNHFA ==0 &EverDeath==1 ~ 1,
                           TRUE ~ 0),
         GPHES = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                           TRUE ~ 0),
         GPNHFA = case_when(EverGP==1 &  EverHES==0 & EverNHFA ==1 & EverDeath==0  ~ 1,
                            TRUE ~ 0),
         GPDeath = case_when(EverGP==1 & EverHES==0 &  EverNHFA==0 & EverDeath==1 ~ 1,
                             TRUE ~ 0),
         HESNHFA = case_when( EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==0 ~ 1,
                              TRUE ~ 0),
         HESDeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                              TRUE ~ 0),
         NHFADeath = case_when(EverGP==0 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         GPNHFADeath = case_when(EverGP==1 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                                 TRUE ~ 0),
         GPHESNHFA = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==0  ~ 1,
                               TRUE ~ 0),
         GPHESDeath = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                                TRUE ~ 0),
         HESNHFADeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                                  TRUE ~ 0),
         All = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                         TRUE ~ 0))%>%
  summarise(EverGP = round5(sum(GP)),
            EverHES = round5(sum(HES)),
            EverNHFA = round5(sum(NHFA)),
            EverDeath = round5(sum(Death)),
            EverGPHES = round5(sum(GPHES)),
            EverGPNHFA = round5(sum(GPNHFA)),
            EverGPDeath = round5(sum(GPDeath)),
            EverHESNHFA = round5(sum(HESNHFA)),
            EverHESDeath = round5(sum(HESDeath)),
            EverNHFADeath = round5(sum(NHFADeath)),
            EverGPHESNHFA = round5(sum(GPHESNHFA)),
            EverGPHESDeath = round5(sum(GPHESDeath)),
            EverGPNHFADeath = round5(sum(GPNHFADeath)),
            EverHESNHFADeath = round5(sum(HESNHFADeath)),
            EverAll = round5(sum(All)),
            percGP = round(EverGP/round5(n())*100, 1),
            percHES = round(EverHES/round5(n())*100, 1),
            percNHFA = round(EverNHFA/round5(n())*100, 1),
            percDeath = round(EverDeath/round5(n())*100, 1),
            percGPHES = round(EverGPHES/round5(n())*100, 1),
            percGPNHFA = round(EverGPNHFA/round5(n())*100, 1),
            percGPDeath = round(EverGPDeath/round5(n())*100, 1),
            percHESNHFA = round(EverHESNHFA/round5(n())*100, 1),
            percHESDeath = round(EverHESDeath/round5(n())*100, 1),
            percNHFADeath = round(EverNHFADeath/round5(n())*100, 1),
            percGPHESNHFA = round(EverGPHESNHFA/round5(n())*100, 1),
            percGPHESDeath = round(EverGPHESDeath/round5(n())*100, 1),
            percGPNHFADeath = round(EverGPNHFADeath/round5(n())*100, 1),
            percHESNHFADeath = round(EverHESNHFADeath/round5(n())*100, 1),
            percAll = round(EverAll/round5(n())*100, 1))
VennCovid<-CovidSens%>%
  filter(date_1>as.Date("2020-03-22") & date_1<=as.Date("2021-03-31"))%>%
  group_by(case2019)%>%
  mutate(GP = case_when(EverGP==1 & EverHES==0 & EverNHFA==0 & EverDeath==0 ~ 1,
                        TRUE ~ 0),
         HES = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                         TRUE ~ 0),
         NHFA = case_when(EverGP==0 & EverHES==0 &EverNHFA ==1 & EverDeath==0  ~ 1,
                          TRUE ~ 0),
         Death = case_when(EverGP==0 & EverHES==0 &EverNHFA ==0 &EverDeath==1 ~ 1,
                           TRUE ~ 0),
         GPHES = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                           TRUE ~ 0),
         GPNHFA = case_when(EverGP==1 &  EverHES==0 & EverNHFA ==1 & EverDeath==0  ~ 1,
                            TRUE ~ 0),
         GPDeath = case_when(EverGP==1 & EverHES==0 &  EverNHFA==0 & EverDeath==1 ~ 1,
                             TRUE ~ 0),
         HESNHFA = case_when( EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==0 ~ 1,
                              TRUE ~ 0),
         HESDeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                              TRUE ~ 0),
         NHFADeath = case_when(EverGP==0 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         GPNHFADeath = case_when(EverGP==1 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                                 TRUE ~ 0),
         GPHESNHFA = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==0  ~ 1,
                               TRUE ~ 0),
         GPHESDeath = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                                TRUE ~ 0),
         HESNHFADeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                                  TRUE ~ 0),
         All = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                         TRUE ~ 0))%>%
  summarise(EverGP = round5(sum(GP)),
            EverHES = round5(sum(HES)),
            EverNHFA = round5(sum(NHFA)),
            EverDeath = round5(sum(Death)),
            EverGPHES = round5(sum(GPHES)),
            EverGPNHFA = round5(sum(GPNHFA)),
            EverGPDeath = round5(sum(GPDeath)),
            EverHESNHFA = round5(sum(HESNHFA)),
            EverHESDeath = round5(sum(HESDeath)),
            EverNHFADeath = round5(sum(NHFADeath)),
            EverGPHESNHFA = round5(sum(GPHESNHFA)),
            EverGPHESDeath = round5(sum(GPHESDeath)),
            EverGPNHFADeath = round5(sum(GPNHFADeath)),
            EverHESNHFADeath = round5(sum(HESNHFADeath)),
            EverAll = round5(sum(All)),
            percGP = round(EverGP/round5(n())*100, 1),
            percHES = round(EverHES/round5(n())*100, 1),
            percNHFA = round(EverNHFA/round5(n())*100, 1),
            percDeath = round(EverDeath/round5(n())*100, 1),
            percGPHES = round(EverGPHES/round5(n())*100, 1),
            percGPNHFA = round(EverGPNHFA/round5(n())*100, 1),
            percGPDeath = round(EverGPDeath/round5(n())*100, 1),
            percHESNHFA = round(EverHESNHFA/round5(n())*100, 1),
            percHESDeath = round(EverHESDeath/round5(n())*100, 1),
            percNHFADeath = round(EverNHFADeath/round5(n())*100, 1),
            percGPHESNHFA = round(EverGPHESNHFA/round5(n())*100, 1),
            percGPHESDeath = round(EverGPHESDeath/round5(n())*100, 1),
            percGPNHFADeath = round(EverGPNHFADeath/round5(n())*100, 1),
            percHESNHFADeath = round(EverHESNHFADeath/round5(n())*100, 1),
            percAll = round(EverAll/round5(n())*100, 1))
VennPostCovid<-CovidSens%>%
  filter(date_1>as.Date("2021-03-31"))%>%
  group_by(case2019)%>%
  mutate(GP = case_when(EverGP==1 & EverHES==0 & EverNHFA==0 & EverDeath==0 ~ 1,
                        TRUE ~ 0),
         HES = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                         TRUE ~ 0),
         NHFA = case_when(EverGP==0 & EverHES==0 &EverNHFA ==1 & EverDeath==0  ~ 1,
                          TRUE ~ 0),
         Death = case_when(EverGP==0 & EverHES==0 &EverNHFA ==0 &EverDeath==1 ~ 1,
                           TRUE ~ 0),
         GPHES = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                           TRUE ~ 0),
         GPNHFA = case_when(EverGP==1 &  EverHES==0 & EverNHFA ==1 & EverDeath==0  ~ 1,
                            TRUE ~ 0),
         GPDeath = case_when(EverGP==1 & EverHES==0 &  EverNHFA==0 & EverDeath==1 ~ 1,
                             TRUE ~ 0),
         HESNHFA = case_when( EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==0 ~ 1,
                              TRUE ~ 0),
         HESDeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                              TRUE ~ 0),
         NHFADeath = case_when(EverGP==0 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         GPNHFADeath = case_when(EverGP==1 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                                 TRUE ~ 0),
         GPHESNHFA = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==0  ~ 1,
                               TRUE ~ 0),
         GPHESDeath = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                                TRUE ~ 0),
         HESNHFADeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                                  TRUE ~ 0),
         All = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                         TRUE ~ 0))%>%
  summarise(EverGP = round5(sum(GP)),
            EverHES = round5(sum(HES)),
            EverNHFA = round5(sum(NHFA)),
            EverDeath = round5(sum(Death)),
            EverGPHES = round5(sum(GPHES)),
            EverGPNHFA = round5(sum(GPNHFA)),
            EverGPDeath = round5(sum(GPDeath)),
            EverHESNHFA = round5(sum(HESNHFA)),
            EverHESDeath = round5(sum(HESDeath)),
            EverNHFADeath = round5(sum(NHFADeath)),
            EverGPHESNHFA = round5(sum(GPHESNHFA)),
            EverGPHESDeath = round5(sum(GPHESDeath)),
            EverGPNHFADeath = round5(sum(GPNHFADeath)),
            EverHESNHFADeath = round5(sum(HESNHFADeath)),
            EverAll = round5(sum(All)),
            percGP = round(EverGP/round5(n())*100, 1),
            percHES = round(EverHES/round5(n())*100, 1),
            percNHFA = round(EverNHFA/round5(n())*100, 1),
            percDeath = round(EverDeath/round5(n())*100, 1),
            percGPHES = round(EverGPHES/round5(n())*100, 1),
            percGPNHFA = round(EverGPNHFA/round5(n())*100, 1),
            percGPDeath = round(EverGPDeath/round5(n())*100, 1),
            percHESNHFA = round(EverHESNHFA/round5(n())*100, 1),
            percHESDeath = round(EverHESDeath/round5(n())*100, 1),
            percNHFADeath = round(EverNHFADeath/round5(n())*100, 1),
            percGPHESNHFA = round(EverGPHESNHFA/round5(n())*100, 1),
            percGPHESDeath = round(EverGPHESDeath/round5(n())*100, 1),
            percGPNHFADeath = round(EverGPNHFADeath/round5(n())*100, 1),
            percHESNHFADeath = round(EverHESNHFADeath/round5(n())*100, 1),
            percAll = round(EverAll/round5(n())*100, 1))

VennDiag<-Sens%>%
  group_by(mhcomb)%>%
  mutate(GP = case_when(EverGP==1 & EverHES==0 & EverNHFA==0 & EverDeath==0 ~ 1,
                        TRUE ~ 0),
         HES = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                         TRUE ~ 0),
         NHFA = case_when(EverGP==0 & EverHES==0 &EverNHFA ==1 & EverDeath==0  ~ 1,
                          TRUE ~ 0),
         Death = case_when(EverGP==0 & EverHES==0 &EverNHFA ==0 &EverDeath==1 ~ 1,
                           TRUE ~ 0),
         GPHES = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==0 ~ 1,
                           TRUE ~ 0),
         GPNHFA = case_when(EverGP==1 &  EverHES==0 & EverNHFA ==1 & EverDeath==0  ~ 1,
                            TRUE ~ 0),
         GPDeath = case_when(EverGP==1 & EverHES==0 &  EverNHFA==0 & EverDeath==1 ~ 1,
                             TRUE ~ 0),
         HESNHFA = case_when( EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==0 ~ 1,
                              TRUE ~ 0),
         HESDeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                              TRUE ~ 0),
         NHFADeath = case_when(EverGP==0 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         GPNHFADeath = case_when(EverGP==1 & EverHES==0 & EverNHFA==1 & EverDeath==1 ~ 1,
                                 TRUE ~ 0),
         GPHESNHFA = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==0  ~ 1,
                               TRUE ~ 0),
         GPHESDeath = case_when(EverGP==1 & EverHES==1 & EverNHFA==0 & EverDeath==1 ~ 1,
                                TRUE ~ 0),
         HESNHFADeath = case_when(EverGP==0 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                                  TRUE ~ 0),
         All = case_when(EverGP==1 & EverHES==1 & EverNHFA==1 & EverDeath==1 ~ 1,
                         TRUE ~ 0))%>%
  summarise(EverGP = round5(sum(GP)),
            EverHES = round5(sum(HES)),
            EverNHFA = round5(sum(NHFA)),
            EverDeath = round5(sum(Death)),
            EverGPHES = round5(sum(GPHES)),
            EverGPNHFA = round5(sum(GPNHFA)),
            EverGPDeath = round5(sum(GPDeath)),
            EverHESNHFA = round5(sum(HESNHFA)),
            EverHESDeath = round5(sum(HESDeath)),
            EverNHFADeath = round5(sum(NHFADeath)),
            EverGPHESNHFA = round5(sum(GPHESNHFA)),
            EverGPHESDeath = round5(sum(GPHESDeath)),
            EverGPNHFADeath = round5(sum(GPNHFADeath)),
            EverHESNHFADeath = round5(sum(HESNHFADeath)),
            EverAll = round5(sum(All)),
            percGP = round(EverGP/round5(n())*100, 1),
            percHES = round(EverHES/round5(n())*100, 1),
            percNHFA = round(EverNHFA/round5(n())*100, 1),
            percDeath = round(EverDeath/round5(n())*100, 1),
            percGPHES = round(EverGPHES/round5(n())*100, 1),
            percGPNHFA = round(EverGPNHFA/round5(n())*100, 1),
            percGPDeath = round(EverGPDeath/round5(n())*100, 1),
            percHESNHFA = round(EverHESNHFA/round5(n())*100, 1),
            percHESDeath = round(EverHESDeath/round5(n())*100, 1),
            percNHFADeath = round(EverNHFADeath/round5(n())*100, 1),
            percGPHESNHFA = round(EverGPHESNHFA/round5(n())*100, 1),
            percGPHESDeath = round(EverGPHESDeath/round5(n())*100, 1),
            percGPNHFADeath = round(EverGPNHFADeath/round5(n())*100, 1),
            percHESNHFADeath = round(EverHESNHFADeath/round5(n())*100, 1),
            percAll = round(EverAll/round5(n())*100, 1))

write.csv(SensCase, "outputs/SensCase.csv")
write.csv(VennCase, "outputs/VennCase.csv")
write.csv(SensDiag, "outputs/SensDiag.csv")
write.csv(VennDiag, "outputs/VennDiag.csv")
write.csv(SensPreCovid, "outputs/SensPreCovid.csv")
write.csv(SensCovid, "outputs/SensCovid.csv")
write.csv(SensPostCovid, "outputs/SensPostCovid.csv")
write.csv(VennPreCovid, "outputs/VennPreCovid.csv")
write.csv(VennCovid, "outputs/VennCovid.csv")
write.csv(VennPostCovid, "outputs/VennPostCovid.csv")

###Venn diagram - true numbers ###

VennCase<-Sens%>%
  group_by(case2019)%>%
  mutate(GP = case_when(EverGP==1 ~ 1,
                        TRUE ~ 0),
         HES = case_when(EverHES==1  ~ 1,
                         TRUE ~ 0),
         NHFA = case_when(EverNHFA ==1  ~ 1,
                          TRUE ~ 0),
         Death = case_when(EverDeath==1 ~ 1,
                           TRUE ~ 0),
         GPHES = case_when(EverGP==1 & EverHES==1 ~ 1,
                           TRUE ~ 0),
         GPNHFA = case_when(EverGP==1 & EverNHFA ==1  ~ 1,
                            TRUE ~ 0),
         GPDeath = case_when(EverGP==1 & EverDeath==1 ~ 1,
                             TRUE ~ 0),
         HESNHFA = case_when( EverHES==1 & EverNHFA ==1 ~ 1,
                             TRUE ~ 0),
         HESDeath = case_when( EverHES==1 & EverDeath==1 ~ 1,
                              TRUE ~ 0),
         NHFADeath = case_when(EverNHFA ==1 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         GPNHFADeath = case_when(EverGP==1 & EverNHFA ==1 & EverDeath==1 ~ 1,
                                 TRUE ~ 0),
         GPHESNHFA = case_when(EverGP==1 & EverHES==1 & EverNHFA ==1  ~ 1,
                               TRUE ~ 0),
         GPHESDeath = case_when(EverGP==1 & EverHES==1 & EverDeath==1 ~ 1,
                                TRUE ~ 0),
         HESNHFADeath = case_when(EverHES==1 & EverNHFA ==1 & EverDeath==1 ~ 1,
                                  TRUE ~ 0),
         All = case_when(EverGP==1 & EverHES==1 & EverNHFA ==1 & EverDeath==1 ~ 1,
                         TRUE ~ 0))%>%
  summarise(EverGP = sum(GP),
            EverHES = sum(HES),
            EverNHFA = sum(NHFA),
            EverDeath = sum(Death),
            EverGPHES = sum(GPHES),
            EverGPNHFA = sum(GPNHFA),
            EverGPDeath = sum(GPDeath),
            EverHESNHFA = sum(HESNHFA),
            EverHESDeath = sum(HESDeath),
            EverNHFADeath = sum(NHFADeath),
            EverGPHESNHFA = sum(GPHESNHFA),
            EverGPHESDeath = sum(GPHESDeath),
            EverGPNHFADeath = sum(GPNHFADeath),
            EverHESNHFADeath = sum(HESNHFADeath),
            EverAll = sum(All))

VennDiag<-Sens%>%
  group_by(mhcomb)%>%
  mutate(GP = case_when(EverGP==1 ~ 1,
                        TRUE ~ 0),
         HES = case_when(EverHES==1  ~ 1,
                         TRUE ~ 0),
         NHFA = case_when(EverNHFA ==1  ~ 1,
                          TRUE ~ 0),
         Death = case_when(EverDeath==1 ~ 1,
                           TRUE ~ 0),
         GPHES = case_when(EverGP==1 & EverHES==1 ~ 1,
                           TRUE ~ 0),
         GPNHFA = case_when(EverGP==1 & EverNHFA ==1  ~ 1,
                            TRUE ~ 0),
         GPDeath = case_when(EverGP==1 & EverDeath==1 ~ 1,
                             TRUE ~ 0),
         HESNHFA = case_when( EverHES==1 & EverNHFA ==1 ~ 1,
                              TRUE ~ 0),
         HESDeath = case_when( EverHES==1 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         NHFADeath = case_when(EverNHFA ==1 & EverDeath==1 ~ 1,
                               TRUE ~ 0),
         GPNHFADeath = case_when(EverGP==1 & EverNHFA ==1 & EverDeath==1 ~ 1,
                                 TRUE ~ 0),
         GPHESNHFA = case_when(EverGP==1 & EverHES==1 & EverNHFA ==1  ~ 1,
                               TRUE ~ 0),
         GPHESDeath = case_when(EverGP==1 & EverHES==1 & EverDeath==1 ~ 1,
                                TRUE ~ 0),
         HESNHFADeath = case_when(EverHES==1 & EverNHFA ==1 & EverDeath==1 ~ 1,
                                  TRUE ~ 0),
         All = case_when(EverGP==1 & EverHES==1 & EverNHFA ==1 & EverDeath==1 ~ 1,
                         TRUE ~ 0))%>%
  summarise(EverGP = (sum(GP)),
            EverHES = (sum(HES)),
            EverNHFA = (sum(NHFA)),
            EverDeath = (sum(Death)),
            EverGPHES = (sum(GPHES)),
            EverGPNHFA = (sum(GPNHFA)),
            EverGPDeath = (sum(GPDeath)),
            EverHESNHFA = (sum(HESNHFA)),
            EverHESDeath = (sum(HESDeath)),
            EverNHFADeath = (sum(NHFADeath)),
            EverGPHESNHFA = (sum(GPHESNHFA)),
            EverGPHESDeath = (sum(GPHESDeath)),
            EverGPNHFADeath = (sum(GPNHFADeath)),
            EverHESNHFADeath = (sum(HESNHFADeath)),
            EverAll = (sum(All)))


VennCaseSCMI<-filter(VennCase, case2019==1)
draw.quad.venn(
  area1 = VennCaseSCMI$EverGP,
  area2 = VennCaseSCMI$EverHES,
  area3  = VennCaseSCMI$EverNHFA,
  area4  = VennCaseSCMI$EverDeath,
  n12 = VennCaseSCMI$EverGPHES,
  n13= VennCaseSCMI$EverGPNHFA,
  n14 = VennCaseSCMI$EverGPDeath,
  n23= VennCaseSCMI$EverHESNHFA,
  n24 = VennCaseSCMI$EverHESDeath,
  n34= VennCaseSCMI$EverNHFADeath,
  n123 = VennCaseSCMI$EverGPHESNHFA,
  n124= VennCaseSCMI$EverGPHESDeath,
  n134 =  VennCaseSCMI$EverGPNHFADeath,,
  n234= VennCaseSCMI$EverHESNHFADeath,,
  n1234 = VennCaseSCMI$EverAll,
  category = c("GP", "HES", "NHFA", "Death"),
  fill = c("#1b9e77", "#d95f02", "#7570b3", "#e7298a"),
  cex=0,
  alpha = c(0.5, 0.5, 0.5, 0.5)
)

VennCaseNoSCMI<-filter(VennCase, case2019==0)
draw.quad.venn(
  area1 = VennCaseNoSCMI$EverGP,
  area2 = VennCaseNoSCMI$EverHES,
  area3  = VennCaseNoSCMI$EverNHFA,
  area4  = VennCaseNoSCMI$EverDeath,
  n12 = VennCaseNoSCMI$EverGPHES,
  n13= VennCaseNoSCMI$EverGPNHFA,
  n14 = VennCaseNoSCMI$EverGPDeath,
  n23= VennCaseNoSCMI$EverHESNHFA,
  n24 = VennCaseNoSCMI$EverHESDeath,
  n34= VennCaseNoSCMI$EverNHFADeath,
  n123 = VennCaseNoSCMI$EverGPHESNHFA,
  n124= VennCaseNoSCMI$EverGPHESDeath,
  n134 =  VennCaseNoSCMI$EverGPNHFADeath,,
  n234= VennCaseNoSCMI$EverHESNHFADeath,,
  n1234 = VennCaseNoSCMI$EverAll,
  category = c("GP", "HES", "NHFA", "Death"),
  fill = c("#1b9e77", "#d95f02", "#7570b3", "#e7298a"),
  cex=0,
  alpha = c(0.5, 0.5, 0.5, 0.5)
)







