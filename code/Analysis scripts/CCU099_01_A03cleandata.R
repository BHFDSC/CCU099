####################### Data cleaning file: main cohort#######################
source("<FILE PATH>/CCU099_01_Functs.R")

load("data/maincohort.Rdata")

## Create comorbidity variable #####
summary(maincohort$firstgp_asthma)
summary(maincohort$lastgp_asthma)

maincohort<-maincohort%>%
  mutate(afib = case_when(lastgp_afib>lastgp_afib_resolved | lasthes_afib>lastgp_afib_resolved | (is.na(lastgp_afib_resolved)& (!is.na(lasthes_afib)|!is.na(lastgp_afib))) ~ 1,
                          TRUE ~ 0),
         asthma = case_when(lastgp_asthma>lastgp_asthma_resolved | lasthes_asthma>lastgp_asthma_resolved | (is.na(lastgp_asthma_resolved)& (!is.na(lasthes_asthma)|!is.na(lastgp_asthma))) ~ 1,
                            TRUE ~ 0),
         cancer = case_when(!is.na(lasthes_cancer)|!is.na(lastgp_cancer) ~ 1,
                            TRUE ~ 0),
         chd = case_when(!is.na(lasthes_chd)|!is.na(lastgp_chd) ~ 1,
                       TRUE ~ 0),
         ckd = case_when(lastgp_ckd>lastgp_ckd_resolved | lasthes_ckd>lastgp_ckd_resolved | (is.na(lastgp_ckd_resolved)& (!is.na(lasthes_ckd)|!is.na(lastgp_ckd))) ~ 1,
                         TRUE ~ 0),
         copd = case_when(lastgp_copd>lastgp_copd_resolved | lasthes_copd>lastgp_copd_resolved | (is.na(lastgp_copd_resolved)& (!is.na(lasthes_copd)|!is.na(lastgp_copd))) ~ 1,
                        TRUE ~ 0),
         diabetes = case_when(lastgp_diabetes>lastgp_diabetes_resolved | lasthes_diabetes>lastgp_diabetes_resolved | (is.na(lastgp_diabetes_resolved)& (!is.na(lasthes_diabetes)|!is.na(lastgp_diabetes))) ~ 1,
                              TRUE ~ 0),
         epilepsy = case_when(lastgp_epilepsy>lastgp_epilepsy_resolved | lasthes_epilepsy>lastgp_epilepsy_resolved | (is.na(lastgp_epilepsy_resolved)& (!is.na(lasthes_epilepsy)|!is.na(lastgp_epilepsy))) ~ 1,
                              TRUE ~ 0),
         hypertension = case_when(lastgp_hypertension>lastgp_hypertension_resolved | lasthes_hypertension>lastgp_hypertension_resolved | (is.na(lastgp_hypertension_resolved)& (!is.na(lasthes_hypertension)|!is.na(lastgp_hypertension))) ~ 1,
                                TRUE ~ 0),
         pad = case_when(!is.na(lasthes_pad)|!is.na(lastgp_pad) ~ 1,
                         TRUE ~ 0),
         ra = case_when(!is.na(lasthes_ra)|!is.na(lastgp_ra) ~ 1,
                        TRUE ~ 0),
         stroke = case_when(!is.na(lasthes_stroke)|!is.na(lastgp_stroke) ~ 1,
                            TRUE ~ 0))

maincohort<-maincohort%>%
  mutate(mltc = rowSums(across(120:131), na.rm=TRUE))

## Sort out variables with NA where should be 0####
### dementia#####
maincohort$dementia<-case_when(is.na(maincohort$dementia) ~ 0,
                               TRUE ~ 1)

### death####
maincohort$follow_up_end_date[maincohort$follow_up_end_date>as.Date("2024-03-31")]<-as.Date("2024-03-31")

maincohort$death_flag<-case_when(is.na(maincohort$date_of_death) ~ 0,
                                 maincohort$date_of_death>maincohort$follow_up_end_date ~0,
                               TRUE ~ 1)

## Clean some NA variables ####

maincohort$hfgp[is.na(maincohort$hfgp)]<-0
maincohort$hfhes[is.na(maincohort$hfhes)]<-0
maincohort$hfhes_primary[is.na(maincohort$hfhes_primary)]<-0
maincohort$hfhes_onethree[is.na(maincohort$hfhes_onethree)]<-0
maincohort$hfnhfa[is.na(maincohort$hfnhfa)]<-0
maincohort$hfdeath[is.na(maincohort$hfdeath)]<-0
maincohort$loop[is.na(maincohort$loop)]<-0

## Basic checks of prevalence/incidence
## Check sensitivity of HES####
table(maincohort$hfhes_onethree, maincohort$hfhes_primary)
table(maincohort$hfhes_onethree, maincohort$hfhes)
table(maincohort$hfhes_primary, maincohort$hfhes)

length(which(maincohort$hfnhfa==1 & maincohort$hfhes_primary==0 & maincohort$hfdeath==0))
length(which(maincohort$hfnhfa==1 & maincohort$hfhes==0 & maincohort$hfdeath==0 & maincohort$hfgp==0))

length(which(maincohort$hfhes==1 & maincohort$hfhes_onethree==0 & maincohort$hfdeath==0 & maincohort$hfgp==0))
length(which(maincohort$hfhes_onethree==1 & maincohort$hfdeath==0 & maincohort$hfgp==0))
length(which(maincohort$hfhes_primary==1 & maincohort$hfdeath==0 & maincohort$hfgp==0))

## First hf date####
maincohort$anyhfdate_all<-pmin(maincohort$firsthfgp_date, maincohort$firsthfhes_date, maincohort$firsthfdeath_date, maincohort$firsthfnhfa_date, na.rm=TRUE)
maincohort$anyhfdate_primary<-pmin(maincohort$firsthfgp_date, maincohort$firsthfhesprimary_date, maincohort$firsthfdeath_date, maincohort$firsthfnhfa_date, na.rm=TRUE)
maincohort$anyhfdate_13<-pmin(maincohort$firsthfgp_date, maincohort$firsthfhes_onethree_date, maincohort$firsthfdeath_date, maincohort$firsthfnhfa_date, na.rm=TRUE)

summary(maincohort$anyhfdate_all)
summary(maincohort$anyhfdate_primary)
summary(maincohort$anyhfdate_13)


maincohort$anyhf_all<-case_when(!is.na(maincohort$anyhfdate_all)~1,
                            TRUE ~ 0)
maincohort$anyhf_primary<-case_when(!is.na(maincohort$anyhfdate_primary)~1,
                                TRUE ~ 0)
maincohort$anyhf_13<-case_when(!is.na(maincohort$anyhfdate_13)~1,
                                TRUE ~ 0)

table(maincohort$anyhf_all)
table(maincohort$anyhf_primary)
table(maincohort$anyhf_13)

## End of follow up
#Need mental health in follow up just for cases
maincohort$mhfu_control<-case_when(maincohort$mhfu==1 & maincohort$case2019==1 ~ 0,
                                   TRUE ~ maincohort$mhfu)
maincohort$mhfu_control_date<-case_when(!is.na(maincohort$mhfu_date) & maincohort$case2019==1 ~ NA_Date_,
                                   TRUE ~ maincohort$mhfu_date)
  
maincohort<-maincohort%>%
  mutate(endanyhf_hesall = pmin(date_of_death, anyhfdate_all, mhfu_control_date, follow_up_end_date, na.rm=TRUE),
         endanyhf_hesprimary = pmin(date_of_death, anyhfdate_primary, mhfu_control_date, follow_up_end_date, na.rm=TRUE),
         endanyhf_hes13 = pmin(date_of_death, anyhfdate_13, mhfu_control_date, follow_up_end_date, na.rm=TRUE),
         endgp = pmin(date_of_death, firsthfgp_date, mhfu_control_date, follow_up_end_date, na.rm=TRUE),
         endhesall = pmin(date_of_death, firsthfhes_date, mhfu_control_date, follow_up_end_date, na.rm=TRUE),
         endhesprimary = pmin(date_of_death, firsthfhesprimary_date, mhfu_control_date, follow_up_end_date, na.rm=TRUE),
         endhes13 = pmin(date_of_death, firsthfhes_onethree_date, mhfu_control_date, follow_up_end_date, na.rm=TRUE),
         endnhfa = pmin(date_of_death, firsthfnhfa_date, mhfu_control_date, follow_up_end_date, na.rm=TRUE),
         enddeath = pmin(date_of_death, firsthfdeath_date, mhfu_control_date, follow_up_end_date, na.rm=TRUE))

#Make HF date NA and HF 0 if after end of follow up or 6 months after death
maincohort<-maincohort%>%
  mutate(anyhfdate_all = case_when(anyhfdate_all>endanyhf_hesall ~ NA_Date_,
                                   TRUE ~ anyhfdate_all),
         anyhfdate_13 = case_when(anyhfdate_13>endanyhf_hes13 ~ NA_Date_,
                                  TRUE ~ anyhfdate_13),
         anyhfdate_primary = case_when(anyhfdate_primary>endanyhf_hes13 ~ NA_Date_,
                                       TRUE ~ anyhfdate_primary), 
         firsthfhes_date = case_when(firsthfhes_date>endhesall ~ NA_Date_,
                                     TRUE ~ firsthfhes_date),
         firsthfhes_onethree_date = case_when(firsthfhes_onethree_date>endhes13 ~ NA_Date_,
                                              TRUE ~ firsthfhes_onethree_date),
         firsthfhesprimary_date = case_when(firsthfhesprimary_date>endhesprimary ~ NA_Date_,
                                              TRUE ~ firsthfhesprimary_date),
         firsthfgp_date = case_when(firsthfgp_date>endgp ~ NA_Date_,
                                    TRUE ~ firsthfgp_date),
         firsthfnhfa_date = case_when(firsthfnhfa_date>endnhfa ~ NA_Date_,
                                      TRUE ~ firsthfnhfa_date),
         firsthfdeath_date = case_when(firsthfdeath_date>enddeath ~ NA_Date_,
                                       TRUE ~ firsthfdeath_date),
         anyhf_all = case_when(is.na(anyhfdate_all) ~ 0,
                               TRUE ~ anyhf_all),
         anyhf_13 = case_when(is.na(anyhfdate_13) ~ 0,
                              TRUE ~ anyhf_13),
         anyhf_primary = case_when(is.na(anyhfdate_primary) ~ 0,
                                   TRUE ~ anyhf_primary),
         hfhes = case_when(is.na(firsthfhes_date) ~ 0,
                           TRUE ~ hfhes),
         hfhes_onethree = case_when(is.na(firsthfhes_onethree_date) ~ 0,
                                    TRUE ~ hfhes_onethree),
         hfhes_primary = case_when(is.na(firsthfhesprimary_date) ~ 0,
                                   TRUE ~ hfhes_primary),
         hfgp = case_when(is.na(firsthfgp_date) ~ 0,
                          TRUE ~ hfgp),
         hfnhfa = case_when(is.na(firsthfnhfa_date) ~ 0,
                            TRUE ~ hfnhfa),
         hfdeath = case_when(is.na(firsthfdeath_date) ~ 0,
                             TRUE ~ hfdeath))
         

## Source and order of hf####
#All HES
source_all<-maincohort%>%
  filter(anyhf_all==1)%>%
  select(person_id, case2019, firsthfgp_date, firsthfhes_date, firsthfnhfa_date, firsthfdeath_date)%>%
  pivot_longer(cols=c(firsthfgp_date, firsthfhes_date, firsthfnhfa_date, firsthfdeath_date), names_to = "source", values_to = "date")%>%
  group_by(person_id)%>%
    arrange(date)%>%
    mutate(diff = date - lag(date))%>%
  mutate(value = case_when(source =="firsthfgp_date" ~ "GP",
                           source =="firsthfhes_date" ~ "HES",
                           source =="firsthfnhfa_date" ~ "NHFA",
                           source =="firsthfdeath_date" ~ "Death",
                           TRUE ~ NA))%>%
  filter(!is.na(date))

#Save order for SANKEY
save(source_all, file = "data/source_all.Rdata")

#Find primary source
source_all<-source_all%>%
  group_by(person_id)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date == mindate)%>%
  mutate(n=n())%>%
  select(person_id, value)%>%
  pivot_wider(names_from = value, values_from = value)%>%
  mutate(primarysource_all = paste0(GP, HES, NHFA, Death))%>%
  mutate(primarysource_all = gsub("NA", "", primarysource_all))%>%
  select(person_id, primarysource_all)%>%
  distinct()

maincohort<-merge(x=maincohort, y=source_all, by="person_id", all.x=TRUE, all.y=FALSE)

# HES 1-3
source_13<-maincohort%>%
  filter(anyhf_13==1)%>%
  select(person_id, case2019, firsthfgp_date, firsthfhes_onethree_date, firsthfnhfa_date, firsthfdeath_date)%>%
  pivot_longer(cols=c(firsthfgp_date, firsthfhes_onethree_date, firsthfnhfa_date, firsthfdeath_date), names_to = "source", values_to = "date")%>%
  group_by(person_id)%>%
  arrange(date)%>%
  mutate(diff = date - lag(date))%>%
  mutate(value = case_when(source =="firsthfgp_date" ~ "GP",
                           source =="firsthfhes_onethree_date" ~ "HES",
                           source =="firsthfnhfa_date" ~ "NHFA",
                           source =="firsthfdeath_date" ~ "Death",
                           TRUE ~ NA))%>%
  filter(!is.na(date))

#Save order for SANKEY
save(source_13, file = "data/source_13.Rdata")

#Find primary source
source_13<-source_13%>%
  group_by(person_id)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date == mindate)%>%
  mutate(n=n())%>%
  select(person_id, value)%>%
  pivot_wider(names_from = value, values_from = value)%>%
  mutate(primarysource_13 = paste0(GP, HES, NHFA, Death))%>%
  mutate(primarysource_13 = gsub("NA", "", primarysource_13))%>%
  select(person_id, primarysource_13)%>%
  distinct()

maincohort<-merge(x=maincohort, y=source_13, by="person_id", all.x=TRUE, all.y=FALSE)

# HES primary
source_primary<-maincohort%>%
  filter(anyhf_primary==1)%>%
  select(person_id, case2019, firsthfgp_date, firsthfhesprimary_date, firsthfnhfa_date, firsthfdeath_date)%>%
  pivot_longer(cols=c(firsthfgp_date, firsthfhesprimary_date, firsthfnhfa_date, firsthfdeath_date), names_to = "source", values_to = "date")%>%
  group_by(person_id)%>%
  arrange(date)%>%
  mutate(diff = date - lag(date))%>%
  mutate(value = case_when(source =="firsthfgp_date" ~ "GP",
                           source =="firsthfhesprimary_date" ~ "HES",
                           source =="firsthfnhfa_date" ~ "NHFA",
                           source =="firsthfdeath_date" ~ "Death",
                           TRUE ~ NA))%>%
  filter(!is.na(date))

#Save order for SANKEY
save(source_primary, file = "data/source_primary.Rdata")

#Find primary source
source_primary<-source_primary%>%
  group_by(person_id)%>%
  mutate(mindate = min(date, na.rm=TRUE))%>%
  filter(date == mindate)%>%
  mutate(n=n())%>%
  select(person_id, value)%>%
  pivot_wider(names_from = value, values_from = value)%>%
  mutate(primarysource_primary = paste0(GP, HES, NHFA, Death))%>%
  mutate(primarysource_primary = gsub("NA", "", primarysource_primary))%>%
  select(person_id, primarysource_primary)%>%
  distinct()

maincohort<-merge(x=maincohort, y=source_primary, by="person_id", all.x=TRUE, all.y=FALSE)

#HES specific source
# HES primary
source_primary<-maincohort%>%
  filter(hfhes==1)%>%
  select(person_id, case2019, firsthfhesprimary_date, firsthfhes_onethree_date, firsthfhes_date)%>%
  pivot_longer(cols=c(firsthfhesprimary_date, firsthfhes_onethree_date, firsthfhes_date), names_to = "source", values_to = "date")%>%
  group_by(person_id)%>%
  arrange(date)%>%
  mutate(diff = date - lag(date))%>%
  mutate(value = case_when(source =="firsthfhesprimary_date" ~ "HES primary",
                           source =="firsthfhes_onethree_date" ~ "HES 1-3",
                           source =="firsthfhes_date" ~ "HES any",
                           TRUE ~ NA))%>%
  filter(!is.na(date))

#Save order for SANKEY
save(source_primary, file = "data/source_hesonly.Rdata")

## Add a measure of follow up to the main cohort
maincohort<-maincohort%>%
  mutate(FUAll_all = case_when(endanyhf_hesall>=as.Date("2019-11-01") & endanyhf_hesall<= as.Date("2024-03-31")  ~ as.numeric(endanyhf_hesall - as.Date("2019-10-31"))/365.25,
                             TRUE ~ 0),
         FUAll_13 = case_when(endanyhf_hes13>=as.Date("2019-11-01") & endanyhf_hes13<= as.Date("2024-03-31")  ~ as.numeric(endanyhf_hes13 - as.Date("2019-10-31"))/365.25,
                               TRUE ~ 0),
         FUAll_primary = case_when(endanyhf_hesprimary>=as.Date("2019-11-01") & endanyhf_hesprimary<= as.Date("2024-03-31")  ~ as.numeric(endanyhf_hesprimary - as.Date("2019-10-31"))/365.25,
                                   TRUE ~ 0))

## Sort IMD####
maincohort<-maincohort%>%
  mutate(mltc_count = case_when(mltc>5 ~ ">5",
                               TRUE ~ as.character(mltc)),
         IMD5 = case_when(imd_decile==1 | imd_decile == 2 ~ 1,
                          imd_decile==3 | imd_decile == 4 ~ 2,
                          imd_decile==5 | imd_decile == 6 ~ 3,
                          imd_decile==7 | imd_decile == 8 ~ 4,
                          imd_decile==9 | imd_decile == 10 ~ 5,
                          TRUE ~ NA))
         
      
## Save cohorts####

save(maincohort, file = "data/maincohort_clean.Rdata")

# Complete case
completecase<-filter(maincohort, !is.na(ethnicity_5_group) & (!is.na(imd_decile) & imd_decile!=0) & !is.na(region))

table(completecase$case2019)

# Only include if case's control is included
controls<-filter(completecase, case2019 == 0)
cases<- filter(completecase, case2019 == 1)
cases<-filter(cases, control_person_id %in% controls$person_id)
controls<-filter(controls, person_id %in% cases$control_person_id)

completecase<-rbind(cases, controls)

# Add to flow 

load("outputs/Flow.Rdata")

NewFlow<-data.frame(criteria_index = 15, description = "Complete case", n_distinct_id = length(which(completecase$case2019==1)), excluded_ids = NA)

Flow<-rbind(Flow, NewFlow)
Flow$excluded_ids[Flow$criteria_index == 15]<-Flow$n_distinct_id[Flow$criteria_index ==14] - Flow$n_distinct_id[Flow$criteria_index ==13] 

save(Flow, file="outputs/Flow_complete.Rdata")
write.csv(Flow, "outputs/True_Flow_complete.csv")

Flow<-Flow%>%
  mutate(across(c(3, 4), round5))

write.csv(Flow, "outputs/Round_Flow_complete.csv")

#Create a pair id for conditional poisson

completecase<-completecase%>%
  mutate(pair_id = case_when(is.na(control_person_id) ~ person_id[match(person_id,control_person_id)],
                              TRUE ~ person_id))

save(completecase, file="data/completecase.Rdata")

