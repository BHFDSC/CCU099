################### Basic descriptive tables####################

source("<FILE NAME>/CCU099_01_Functs.R")

load("data/maincohort_clean.Rdata")
load("data/completecase.Rdata")
Pairs<-completecase%>%
  group_by(pair_id)%>%
  mutate(PairHF = sum(anyhf_13))%>%
  filter(PairHF==1)%>%
  ungroup()


## Descriptive table 1####

#Create vars before hf
maincohort<-maincohort%>%
  mutate(censordeath = case_when(death_flag ==0 ~ 0,
                               death_flag ==1 & date_of_death>anyhfdate_13 ~ 0,
                               TRUE ~ 1),
         censordementia = case_when(dementia ==0 ~ 0,
                                   dementia ==1 & firstdementia_date>anyhfdate_13 ~ 0,
                             TRUE ~ 1),
         censormhfu = case_when(mhfu ==0 ~ 0,
                                mhfu ==1 & mhfu_date>anyhfdate_13 ~ 0,
                                    TRUE ~ 1),
         HFFUM = case_when(anyhf_13 ==0 ~ NA,
                           TRUE ~ FUAll_13))



ContVars<-c("age_on_index", "age_on_mh", "FUAll_all", "FUAll_13", "FUAll_primary", "HFFUM")

CatVars<-c("mh2019", "case2019", "sex", "ethnicity_5_group", "IMD5", "region", "death_flag", "anyhf_all", "anyhf_13", "anyhf_primary", "primarysource_all", "primarysource_13", "primarysource_primary", "hfgp", "hfhes", "hfhes_primary", "hfhes_onethree", "hfnhfa", "hfdeath", "loop", "mltc_count", "dementia", "mhfu", "censordeath", "censordementia", "censormhfu")

CatVars_strat<-c("sex", "ethnicity_5_group", "IMD5", "region", "death_flag", "anyhf_all", "anyhf_13", "anyhf_primary", "primarysource_all", "primarysource_13", "primarysource_primary", "hfgp", "hfhes", "hfhes_primary", "hfhes_onethree", "hfnhfa", "hfdeath", "loop", "mltc_count", "dementia", "mhfu", "censordeath", "censordementia", "censormhfu")

# Create a table function

TableoneCat<-lapply(seq_along(CatVars), function(i){
  CatData<-maincohort%>%
    select(.data[[CatVars[[i]]]])%>%
    mutate(N=n())%>%
    group_by(.data[[CatVars[[i]]]])%>%
    mutate(n = n())%>%
    distinct()%>%
    mutate(Cat = as.character(.data[[CatVars[[i]]]]))%>%
    mutate(Var = CatVars[[i]])%>%
    ungroup()%>%
    select(Var, Cat, n, N)
  CatData
})

TableoneCont<-lapply(seq_along(ContVars), function(i){
  ContData<-maincohort%>%
    mutate(Total=n())%>%
    summarise(med = median(.data[[ContVars[[i]]]], na.rm=TRUE),
              IQR25 = quantile(.data[[ContVars[[i]]]], 0.25, na.rm=TRUE),
              IQR75 = quantile(.data[[ContVars[[i]]]], 0.75, na.rm=TRUE))%>%
    distinct()%>%
    mutate(Var = ContVars[[i]])%>%
    ungroup()%>%
    select(Var, med, IQR25, IQR75)
  ContData
})

Tableone_results<-bind_rows(TableoneCat)

TableoneRound<-Tableone_results%>%
  mutate(n = round5(n), N = round5(N),
         perc = round(n / N*100, digits=1),
         stat = sprintf("%d (%.1f%%)", n, perc))%>%
  select(Var, Cat, stat)
  
TableoneCont_results<-bind_rows(TableoneCont)
TableoneCont_results<-TableoneCont_results%>%
  mutate(stat = sprintf("%.1f (%.1f, %.1f)", med, IQR25, IQR75), 
         Cat = NA)%>%
  select(Var, Cat, stat)

TableoneRound<-rbind(TableoneRound, TableoneCont_results)

write.csv(Tableone_results, file = "outputs/Table1_basic_raw.csv")
write.csv(TableoneRound, file = "outputs/Table1_basic_round.csv")

#by MH diagnosis

TableoneCat<-lapply(seq_along(CatVars_strat), function(i){
  lapply(c("case2019", "mh2019"), function (x){
    CatData<-maincohort%>%
      select(.data[[x]], CatVars_strat[[i]])%>%
      group_by(.data[[x]])%>%
      mutate(N=n())%>%
      group_by(.data[[x]], .data[[CatVars_strat[[i]]]])%>%
      mutate(n = n())%>%
      distinct()%>%
      mutate(Cat = as.character(.data[[CatVars_strat[[i]]]]))%>%
      mutate(Var = CatVars_strat[[i]],
             Group = as.character(.data[[x]]))%>%
      ungroup()%>%
      select(Var, Cat, Group, n, N)
  CatData
})
})

TableoneCont<-lapply(seq_along(ContVars), function(i){
  lapply(c("case2019", "mh2019"), function (x){
    ContData<-maincohort%>%
    group_by(.data[[x]])%>%
    summarise(med = median(.data[[ContVars[[i]]]], na.rm=TRUE),
              IQR25 = quantile(.data[[ContVars[[i]]]], 0.25, na.rm=TRUE),
              IQR75 = quantile(.data[[ContVars[[i]]]], 0.75, na.rm=TRUE))%>%
    distinct()%>%
    mutate(Var = ContVars[[i]],
           Group = as.character(.data[[x]]))%>%
    ungroup()
  ContData
})
})

Tableone_results_case<-bind_rows(TableoneCat)

TableoneRound_case<-Tableone_results_case%>%
  mutate(n = round5(n), N = round5(N),
         perc = round(n / N*100, digits=1),
         stat = sprintf("%d (%.1f%%)", n, perc))%>%
  select(Var, Cat, Group, stat)%>%
  pivot_wider(names_from = Group, values_from = stat)

TableoneCont_results_case<-bind_rows(TableoneCont)

TableoneCont_results_case<-TableoneCont_results_case%>%
  mutate(stat = sprintf("%.1f (%.1f, %.1f)", med, IQR25, IQR75), 
         Cat = NA)%>%
  select(Var, Cat, stat, Group)%>%
  pivot_wider(names_from = Group, values_from = stat)


TableoneRound_case<-rbind(TableoneRound_case, TableoneCont_results_case)

write.csv(Tableone_results_case, file = "outputs/Table1_case2019_raw.csv")
write.csv(TableoneRound_case, file = "outputs/Table1_case2019_round.csv")

## Complete case basic table 1

completecase<-completecase%>%
  mutate(censordeath = case_when(death_flag ==0 ~ 0,
                                 death_flag ==1 & date_of_death>anyhfdate_13 ~ 0,
                                 TRUE ~ 1),
         censordementia = case_when(dementia ==0 ~ 0,
                                    dementia ==1 & firstdementia_date>anyhfdate_13 ~ 0,
                                    TRUE ~ 1),
         censormhfu = case_when(mhfu ==0 ~ 0,
                                mhfu ==1 & mhfu_date>anyhfdate_13 ~ 0,
                                TRUE ~ 1),
         HFFUM = case_when(anyhf_13 ==0 ~ NA,
                           TRUE ~ FUAll_13))


# Create a table function

TableoneCat<-lapply(seq_along(CatVars), function(i){
  CatData<-completecase%>%
    select(.data[[CatVars[[i]]]])%>%
    mutate(N=n())%>%
    group_by(.data[[CatVars[[i]]]])%>%
    mutate(n = n())%>%
    distinct()%>%
    mutate(Cat = as.character(.data[[CatVars[[i]]]]))%>%
    mutate(Var = CatVars[[i]])%>%
    ungroup()%>%
    select(Var, Cat, n, N)
  CatData
})

TableoneCont<-lapply(seq_along(ContVars), function(i){
  ContData<-completecase%>%
    mutate(Total=n())%>%
    summarise(med = median(.data[[ContVars[[i]]]], na.rm=TRUE),
              IQR25 = quantile(.data[[ContVars[[i]]]], 0.25, na.rm=TRUE),
              IQR75 = quantile(.data[[ContVars[[i]]]], 0.75, na.rm=TRUE))%>%
    distinct()%>%
    mutate(Var = ContVars[[i]])%>%
    ungroup()%>%
    select(Var, med, IQR25, IQR75)
  ContData
})

Tableone_results<-bind_rows(TableoneCat)

TableoneRound<-Tableone_results%>%
  mutate(n = round5(n), N = round5(N),
         perc = round(n / N*100, digits=1),
         stat = sprintf("%d (%.1f%%)", n, perc))%>%
  select(Var, Cat, stat)

TableoneCont_results<-bind_rows(TableoneCont)
TableoneCont_results<-TableoneCont_results%>%
  mutate(stat = sprintf("%.1f (%.1f, %.1f)", med, IQR25, IQR75), 
         Cat = NA)%>%
  select(Var, Cat, stat)

TableoneRound<-rbind(TableoneRound, TableoneCont_results)

write.csv(Tableone_results, file = "outputs/Table1_basic_raw_completecase.csv")
write.csv(TableoneRound, file = "outputs/Table1_basic_round_completecase.csv")

#by MH diagnosis

TableoneCat<-lapply(seq_along(CatVars_strat), function(i){
  lapply(c("case2019", "mh2019"), function (x){
    CatData<-completecase%>%
      select(.data[[x]], CatVars_strat[[i]])%>%
      group_by(.data[[x]])%>%
      mutate(N=n())%>%
      group_by(.data[[x]], .data[[CatVars_strat[[i]]]])%>%
      mutate(n = n())%>%
      distinct()%>%
      mutate(Cat = as.character(.data[[CatVars_strat[[i]]]]))%>%
      mutate(Var = CatVars_strat[[i]],
             Group = as.character(.data[[x]]))%>%
      ungroup()%>%
      select(Var, Cat, Group, n, N)
    CatData
  })
})

TableoneCont<-lapply(seq_along(ContVars), function(i){
  lapply(c("case2019", "mh2019"), function (x){
    ContData<-completecase%>%
      group_by(.data[[x]])%>%
      summarise(med = median(.data[[ContVars[[i]]]], na.rm=TRUE),
                IQR25 = quantile(.data[[ContVars[[i]]]], 0.25, na.rm=TRUE),
                IQR75 = quantile(.data[[ContVars[[i]]]], 0.75, na.rm=TRUE))%>%
      distinct()%>%
      mutate(Var = ContVars[[i]],
             Group = as.character(.data[[x]]))%>%
      ungroup()
    ContData
  })
})

Tableone_results_case<-bind_rows(TableoneCat)

TableoneRound_case<-Tableone_results_case%>%
  mutate(n = round5(n), N = round5(N),
         perc = round(n / N*100, digits=1),
         stat = sprintf("%d (%.1f%%)", n, perc))%>%
  select(Var, Cat, Group, stat)%>%
  pivot_wider(names_from = Group, values_from = stat)

TableoneCont_results_case<-bind_rows(TableoneCont)

TableoneCont_results_case<-TableoneCont_results_case%>%
  mutate(stat = sprintf("%.1f (%.1f, %.1f)", med, IQR25, IQR75), 
         Cat = NA)%>%
  select(Var, Cat, stat, Group)%>%
  pivot_wider(names_from = Group, values_from = stat)


TableoneRound_case<-rbind(TableoneRound_case, TableoneCont_results_case)

write.csv(Tableone_results_case, file = "outputs/Table1_case2019_raw_completecase.csv")
write.csv(TableoneRound_case, file = "outputs/Table1_case2019_round_completecase.csv")

##Informative pairs

## Complete case basic table 1

# Create a table function

TableoneCat<-lapply(seq_along(CatVars_strat), function(i){
  lapply(c("case2019", "mh2019"), function (x){
    CatData<-Pairs%>%
      select(.data[[x]], CatVars_strat[[i]])%>%
      group_by(.data[[x]])%>%
      mutate(N=n())%>%
      group_by(.data[[x]], .data[[CatVars_strat[[i]]]])%>%
      mutate(n = n())%>%
      distinct()%>%
      mutate(Cat = as.character(.data[[CatVars_strat[[i]]]]))%>%
      mutate(Var = CatVars_strat[[i]],
             Group = as.character(.data[[x]]))%>%
      ungroup()%>%
      select(Var, Cat, Group, n, N)
    CatData
  })
})

TableoneCont<-lapply(seq_along(ContVars), function(i){
  lapply(c("case2019", "mh2019"), function (x){
    ContData<-Pairs%>%
      group_by(.data[[x]])%>%
      summarise(med = median(.data[[ContVars[[i]]]], na.rm=TRUE),
                IQR25 = quantile(.data[[ContVars[[i]]]], 0.25, na.rm=TRUE),
                IQR75 = quantile(.data[[ContVars[[i]]]], 0.75, na.rm=TRUE))%>%
      distinct()%>%
      mutate(Var = ContVars[[i]],
             Group = as.character(.data[[x]]))%>%
      ungroup()
    ContData
  })
})

Tableone_results_case<-bind_rows(TableoneCat)

TableoneRound_case<-Tableone_results_case%>%
  mutate(n = round5(n), N = round5(N),
         perc = round(n / N*100, digits=1),
         stat = sprintf("%d (%.1f%%)", n, perc))%>%
  select(Var, Cat, Group, stat)%>%
  pivot_wider(names_from = Group, values_from = stat)

TableoneCont_results_case<-bind_rows(TableoneCont)

TableoneCont_results_case<-TableoneCont_results_case%>%
  mutate(stat = sprintf("%.1f (%.1f, %.1f)", med, IQR25, IQR75), 
         Cat = NA)%>%
  select(Var, Cat, stat, Group)%>%
  pivot_wider(names_from = Group, values_from = stat)


TableoneRound_case<-rbind(TableoneRound_case, TableoneCont_results_case)

write.csv(Tableone_results_case, file = "outputs/Table1_case2019_raw_pairs.csv")
write.csv(TableoneRound_case, file = "outputs/Table1_case2019_round_pairs.csv")

