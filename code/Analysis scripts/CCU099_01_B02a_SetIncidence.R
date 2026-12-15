source("<FILE PATH>/CCU099_01_Functs.R")

load("data/completecase.Rdata")

## Split data by time periods ##
start<-as.Date(c("2019-10-31"))

end<-c("endanyhf_hes13", "endgp", "endhes13", "endnhfa", "enddeath")
HFDate<-c("anyhfdate_13", "firsthfgp_date", "firsthfhes_onethree_date","firsthfnhfa_date", "firsthfdeath_date")
outcome<-c("anyhf_13", "hfgp", "hfhes_onethree", "hfnhfa", "hfdeath")

completecase$case2019<-factor(completecase$case2019, levels = c(0, 1))
completecase$mh2019<-factor(completecase$mh2019, levels = c("none", "schizophrenia", "bipolar", "psychosis", "depression", "mhsds contact", "personality disorder", "dissociative disorder", "eating disorder", "ocd", "ptsd"))
completecase$IMD5<-as.factor(completecase$IMD5)

cut_dates<-as.numeric(c(as.Date("2020-03-22"), as.Date("2021-03-31"), as.Date("2022-03-31"), as.Date("2023-03-31"))) - as.numeric(as.Date("2019-10-31"))

season_cuts <- sort(c(
  seq(as.Date("2020-03-01"), as.Date("2024-03-01"), by = "year"),
  seq(as.Date("2020-06-01"), as.Date("2023-06-01"), by = "year"),
  seq(as.Date("2020-09-01"), as.Date("2023-09-01"), by = "year"),
  seq(as.Date("2019-12-01"), as.Date("2023-12-01"), by = "year")
))

season_cuts_num <- as.numeric(season_cuts) - as.numeric(as.Date("2019-10-31"))

#Run along each outcome and apply the correct dates, then create a dataframe, survsplit it by period and apply the adjusted models with clustered SE

Results<-lapply(seq_along(outcome), function(i){

  end_date<-completecase[[end[i]]]
  hf_date<-completecase[[HFDate[i]]]
  end_num<-as.numeric(end_date - start)
  start_num <- rep(0, length(end_num))
  HF<-case_when(!is.na(hf_date) & hf_date <= end_date ~1,
                TRUE ~ 0)

  dat <- data.frame(
    person_id = completecase$person_id,
    practice = completecase$practice,
    end_num,
    start_num,
    HF,
    case2019 = completecase$case2019,
    mh2019 = completecase$mh2019,
    age_on_index = completecase$age_on_index,
    sex = completecase$sex,
    ethnicity_5_group = completecase$ethnicity_5_group,
    region = completecase$region,
    IMD5 = completecase$IMD5)

  dat1 <- survSplit(
    Surv(start_num, end_num, HF) ~ .,
    data = dat,
    cut = season_cuts_num,
    episode = "season")

  dat1$interval_date <- as.Date(dat1$start_num, origin = "2019-10-31")
  dat1$season <- case_when(
    month(dat1$interval_date) %in% c(3, 4, 5)  ~ "spring",
    month(dat1$interval_date) %in% c(6, 7, 8)  ~ "summer",
    month(dat1$interval_date) %in% c(9, 10, 11) ~ "autumn",
    TRUE ~ "winter"
  )

  dat1$season <- factor(
    dat1$season,
    levels = c("winter", "spring", "summer", "autumn")
  )

  dat2 <- survSplit(
    Surv(start_num, end_num, HF) ~ .,
    data = dat1,
    cut = cut_dates,
    episode = "covidperiod")

  dat2$pt <- (dat2$end_num - dat2$start_num)/365.25

  dat3<-dat2%>%
    mutate(covidperiod = factor(covidperiod))%>%
    group_by(person_id, season, covidperiod)%>%
    mutate(HF=sum(HF),
           pt = sum(pt))%>%
    select(-interval_date, -start_num, -end_num)%>%
    distinct()%>%
    ungroup()

  dat3
})

names(Results)<-outcome

##Need pair variable##
load("data/completecase.Rdata")

pair<-select(completecase, person_id, pair_id)

Results <- lapply(Results, function(df) {
  df<-merge(x=df, y=pair, all.x=TRUE, all.y=FALSE)
  df
})

##Need to set age as time varying

#load("data/IncidenceData.Rdata")

Results<-lapply(seq_along(Results), function(i){
  df<-Results[[i]]
  df$agetv<-df$age_on_index + (as.numeric(as.character(df$covidperiod))-1)
  df})

save(Results, file = "data/IncidenceData.Rdata")

#Create a HES only dataset to check the impact of using different thresholds

startHES<-as.Date(c("2019-10-31"))
endHES<-c("endanyhf_hesall", "endanyhf_hesprimary", "endanyhf_hes13", "endhesall", "endhes13", "endhesprimary")
HFDateHES<-c("anyhfdate_all", "anyhfdate_primary", "anyhfdate_primary", "firsthfhes_date", "firsthfhes_onethree_date", "firsthfhesprimary_date")
outcomeHES<-c("anyhf_all", "anyhf_primary", "anyhf_13", "hfhes", "hfhes_onethree", "hfhes_primary")

HES<-lapply(seq_along(outcomeHES), function(i){

  end_date<-completecase[[endHES[i]]]
  hf_date<-completecase[[HFDateHES[i]]]
  end_num<-as.numeric(end_date - startHES)
  start_num <- rep(0, length(end_num))
  HF<-case_when(!is.na(hf_date) & hf_date <= end_date ~1,
                TRUE ~ 0)

  dat <- data.frame(
    person_id = completecase$person_id,
    practice = completecase$practice,
    end_num,
    start_num,
    HF,
    case2019 = completecase$case2019,
    mh2019 = completecase$mh2019)

  dat$pt <- (dat$end_num - dat$start_num)/365.25

  dat
})

names(HES)<-outcomeHES

save(HES, file = "data/IncidenceData_HES.Rdata")