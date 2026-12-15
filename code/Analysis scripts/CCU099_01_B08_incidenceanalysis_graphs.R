############### Complete case and incidence ratio: main cohort################

source("<FILE PATH>/CCU099_01_Functs.R")

outcome<-c("Any HF", "GP HF", "HES HF", "NHFA HF", "Death HF")
period<-c("Nov19-Mar20", "Mar20-Mar21", "Mar21-Mar22", "Mar22-Mar23", "Mar23-Mar24")
diag<-c("Schizophrenia", "Bipolar", "Psychosis", "Complex depression", "MHS contact", "Personality disorder", "Dissociative disorder", "Eating disorder", "OCD", "PTSD")
diaggrouped<-c("Other", "Bipolar", "Complex depression", "MHS contact", "Psychosis","Schizophrenia")

## Graphs ####
### Main #####
load("outputs/ResultsMain_clean.Rdata")
Main<-model

rm(model)

Main<- Main%>%
  filter(term=="case20191")

outcomediag<-c("Any HF", "GP HF", "HES HF", "NHFA HF", "Death HF")
Main<-cbind(Main, outcomediag)

Label<-select(Main, outcomediag)

forestplot(labeltext = c(Label), boxsize=0.1, line.margin=0.1,xticks.digits = 1,ci.vertices=TRUE,
           #hrzl_lines = list("1" = gpar(lty=2), "4" = gpar(lty=2), "7" = gpar(lty=2)), 
           mean = Main$IRR,
           lower = Main$lower95,
           upper = Main$upper95,
           zero=1, xlog=TRUE, lwd.ci=gpar(lwd=2), xlab="Incidence rate ratio", 
           clip = c(1,3),
           xticks = c(1, 1.5, 2, 3),
           title = "Adjusted incidence rate ratio of heart failure in those with vs. without SCMI",
           txt_gp = fpTxtGp(ticks=gpar(fontFamily="", fontsize=8, cex=1.5), label = gpar(fontFamily = "Arial", fontsize=8,cex=1.5), legend=gpar(fontFamily = "Arial", fontsize=8,cex=1.5), xlab=gpar(fontFamily = "Arial", fontsize=8,cex=1.5)))%>%
  fp_set_zebra_style("#f9f9f9")

## By diagnosis ####
load("outputs/ResultsMH_clean.Rdata")
MainMH<-model

rm(model)

MainMH<- MainMH%>%
  filter(startsWith(term, "mh2019"))

outcomediag<-c(replicate(6, "Any HF"), replicate(6, "GP HF"), replicate(6, "HES HF"), replicate(6, "NHFA HF"), replicate(6, "Death HF"))
MainMH<-cbind(MainMH, outcomediag)
MainMH$Order1<-case_when(MainMH$outcomediag == "Any HF" ~ 1,
                         MainMH$outcomediag == "GP HF" ~ 2,
                         MainMH$outcomediag == "HES HF" ~ 3,
                         MainMH$outcomediag == "NHFA HF" ~ 4,
                         MainMH$outcomediag == "Death HF" ~ 5,
                        TRUE ~ NA)
                        
diagMH<-c(replicate(5, diaggrouped))
MainMH<-cbind(MainMH, diagMH)
MainMH$Order2<-case_when(MainMH$diagMH == "Schizophrenia" ~ 1,
                         MainMH$diagMH == "Bipolar" ~ 2,
                         MainMH$diagMH == "Psychosis" ~ 3,
                         MainMH$diagMH == "Complex depression" ~ 4,
                         MainMH$diagMH == "MHS contact" ~ 5,
                         MainMH$diagMH == "Other" ~ 6,
                         TRUE ~ NA)

MainMH<-MainMH%>%
  arrange(Order1, Order2)

Label<-select(MainMH, outcomediag, diagMH)
Label$outcomediag<-case_when(Label$diagMH!="Schizophrenia" ~ "",
                             TRUE ~ Label$outcomediag)

forestplot(labeltext = c(Label), boxsize=0.1, line.margin=0.1,xticks.digits = 1,ci.vertices=TRUE,
           hrzl_lines = list("1" = gpar(lty=2), "7" = gpar(lty=2), "13" = gpar(lty=2), "19" = gpar(lty=2), "25" = gpar(lty=2)), 
           mean = MainMH$IRR,
           lower = MainMH$lower95,
           upper = MainMH$upper95,
           zero=1, xlog=TRUE, lwd.ci=gpar(lwd=2), xlab="Incidence rate ratio", 
           clip = c(1,3),
           xticks = c(1, 1.5, 2, 3),
           title = "Adjusted incidence rate ratio of heart failure by SCMI diagnosis",
           txt_gp = fpTxtGp(ticks=gpar(fontFamily="", fontsize=8, cex=1.5), label = gpar(fontFamily = "Arial", fontsize=8,cex=1.5), legend=gpar(fontFamily = "Arial", fontsize=8,cex=1.5), xlab=gpar(fontFamily = "Arial", fontsize=8,cex=1.5)))%>%
  fp_set_zebra_style("#f9f9f9")

##The plot stratified analysis for significant effects##

load("outputs/ResultsStratperiod_clean.Rdata")
StratPeriod<-model

rm(model)

outcomediag<-c(replicate(5, "Any HF"), replicate(5, "GP HF"), replicate(5, "HES HF"), replicate(5, "NHFA HF"), replicate(5, "Death HF"))
StratPeriod<-cbind(StratPeriod, outcomediag)

StratPeriod$COVID<-case_when(StratPeriod$covidperiod == 1 ~ "Nov19-Mar20",
                             StratPeriod$covidperiod == 2 ~ "Mar20-Mar21",
                             StratPeriod$covidperiod == 3 ~ "Mar21-Mar22",
                             StratPeriod$covidperiod == 4 ~ "Mar22-Mar23",
                             StratPeriod$covidperiod == 5 ~ "Mar23-Mar24")

SigStratPeriod<-filter(StratPeriod, outcomediag!="NHFA HF" & outcomediag!="Death HF" )

Label<-select(SigStratPeriod, outcomediag, COVID)
Label$outcomediag<-case_when(Label$COVID!="Nov19-Mar20" ~ "",
                             TRUE ~ Label$outcomediag)

forestplot(labeltext = c(Label), boxsize=0.1, line.margin=0.1,xticks.digits = 1,ci.vertices=TRUE,
           hrzl_lines = list("1" = gpar(lty=2), "6" = gpar(lty=2), "11" = gpar(lty=2)), 
           mean = SigStratPeriod$IRR,
           lower = SigStratPeriod$lower95,
           upper = SigStratPeriod$upper95,
           zero=1, xlog=TRUE, lwd.ci=gpar(lwd=2), xlab="Incidence rate ratio", 
           clip = c(1,3),
           xticks = c(1, 1.5, 2, 3),
           title = "Adjusted incidence rate ratio stratified by COVID time period",
           txt_gp = fpTxtGp(ticks=gpar(fontFamily="", fontsize=8, cex=1.5), label = gpar(fontFamily = "Arial", fontsize=8,cex=1.5), legend=gpar(fontFamily = "Arial", fontsize=8,cex=1.5), xlab=gpar(fontFamily = "Arial", fontsize=8,cex=1.5)))%>%
  fp_set_zebra_style("#f9f9f9")

##IMD

load("outputs/ResultsStratperiodIMD.Rdata")
StratIMD<-model

rm(model)

outcomediag<-c(replicate(5, "Any HF"), replicate(5, "GP HF"), replicate(5, "HES HF"), replicate(5, "NHFA HF"), replicate(5, "Death HF"))
StratIMD<-cbind(StratIMD, outcomediag)

StratIMD$IMD<-case_when(StratIMD$IMD5 == 1 ~ "1:most deprived",
                          StratIMD$IMD5 == 2 ~ "2",
                          StratIMD$IMD5 == 3 ~ "3",
                          StratIMD$IMD5 == 4 ~ "4",
                          StratIMD$IMD5 == 5 ~ "5:least deprived")

SigStratIMD<-filter(StratIMD, outcomediag =="Any HF"| outcomediag == "GP HF")

Label<-select(SigStratIMD, outcomediag, IMD)
Label$outcomediag<-case_when(Label$IMD!="1:most deprived" ~ "",
                         TRUE ~ Label$outcomediag)

forestplot(labeltext = c(Label), boxsize=0.1, line.margin=0.1,xticks.digits = 1,ci.vertices=TRUE,
           hrzl_lines = list("1" = gpar(lty=2),"6" = gpar(lty=2) ), 
           mean = SigStratIMD$IRR,
           lower = SigStratIMD$lower95,
           upper = SigStratIMD$upper95,
           zero=1, xlog=TRUE, lwd.ci=gpar(lwd=2), xlab="Incidence rate ratio", 
           clip = c(1,3),
           xticks = c(1, 1.5, 2, 3),
           title = "Adjusted incidence rate ratio stratified by IMD",
           txt_gp = fpTxtGp(ticks=gpar(fontFamily="", fontsize=8, cex=1.5), label = gpar(fontFamily = "Arial", fontsize=8,cex=1.5), legend=gpar(fontFamily = "Arial", fontsize=8,cex=1.5), xlab=gpar(fontFamily = "Arial", fontsize=8,cex=1.5)))%>%
  fp_set_zebra_style("#f9f9f9")

##COVID period by MH
load("outputs/ResultsStratperiodMH_clean.Rdata")
StratMH<-model

rm(model)

StratMH$COVID<-case_when(StratMH$covidperiod == 1 ~ "Nov19-Mar20",
                         StratMH$covidperiod == 2 ~ "Mar20-Mar21",
                         StratMH$covidperiod == 3 ~ "Mar21-Mar22",
                         StratMH$covidperiod == 4 ~ "Mar22-Mar23",
                         StratMH$covidperiod == 5 ~ "Mar23-Mar24")

StratMH$contrast<-as.character(StratMH$contrast)

StratMH$MH<-case_when(startsWith(StratMH$contrast, "schizophrenia") ~ "Schizophrenia",
                      startsWith(StratMH$contrast, "bipolar") ~ "Bipolar",
                      startsWith(StratMH$contrast, "psychosis") ~ "Psychosis",
                      startsWith(StratMH$contrast, "depression") ~ "Complex depression",
                      startsWith(StratMH$contrast, "mhsds") ~ "MHS contact",
                      startsWith(StratMH$contrast, "Other") ~ "Other")

StratMH$Order1<-case_when(StratMH$Outcome == "Any HF" ~ 1,
                          StratMH$Outcome == "GP HF" ~ 2,
                          StratMH$Outcome == "HES HF" ~ 3,
                          StratMH$Outcome == "NHFA HF" ~ 4,
                          StratMH$Outcome == "Death HF" ~ 5,
                         TRUE ~ NA)

StratMH$Order2<-case_when(StratMH$MH == "Schizophrenia" ~ 1,
                          StratMH$MH == "Bipolar" ~ 2,
                          StratMH$MH == "Psychosis" ~ 3,
                          StratMH$MH == "Complex depression" ~ 4,
                          StratMH$MH == "MHS contact" ~ 5,
                          StratMH$MH == "Other" ~ 6,
                         TRUE ~ NA)
StratMH<-StratMH%>%
  arrange(Order1, Order2)

SigStratMH <-filter (StratMH, Outcome=="Any HF")
Label<-select(SigStratMH, MH, COVID)

Label$MH<-case_when(Label$COVID!="Nov19-Mar20" ~ "",
                         TRUE ~ Label$MH)


forestplot(labeltext = c(Label), boxsize=0.1, line.margin=0.1,xticks.digits = 1,ci.vertices=TRUE,
           hrzl_lines = list("1" = gpar(lty=2), "6" = gpar(lty=2), "11" = gpar(lty=2), "16" = gpar(lty=2), "21" = gpar(lty=2), "26" = gpar(lty=2)), 
           mean = SigStratMH$IRR,
           lower = SigStratMH$lower95,
           upper = SigStratMH$upper95,
           zero=1, xlog=TRUE, lwd.ci=gpar(lwd=2), xlab="Incidence rate ratio", 
           clip = c(1,6),
           xticks = c(1, 2, 4,6),
           title = "Adjusted incidence rate ratio stratified by COVID time period, Any HF",
           txt_gp = fpTxtGp(ticks=gpar(fontFamily="", fontsize=8, cex=1.5), label = gpar(fontFamily = "Arial", fontsize=8,cex=1.5), legend=gpar(fontFamily = "Arial", fontsize=8,cex=1.5), xlab=gpar(fontFamily = "Arial", fontsize=8,cex=1.5)))%>%
  fp_set_zebra_style("#f9f9f9")

####Sensitivity####

load("outputs/ResultsSensMain_clean.Rdata")
Main<-model

rm(model)

Main<- Main%>%
  filter(term=="case20191")


outcomediag<-c("Any HF", "GP HF", "HES HF", "NHFA HF", "Death HF")
Main<-cbind(Main, outcomediag)

Label<-select(Main, outcomediag)

forestplot(labeltext = c(Label), boxsize=0.1, line.margin=0.1,xticks.digits = 1,ci.vertices=TRUE,
           #hrzl_lines = list("1" = gpar(lty=2), "4" = gpar(lty=2), "7" = gpar(lty=2)), 
           mean = Main$IRR,
           lower = Main$lower95,
           upper = Main$upper95,
           zero=1, xlog=TRUE, lwd.ci=gpar(lwd=2), xlab="Incidence rate ratio", 
           clip = c(1,6),
           xticks = c(1, 1.5, 2, 3,6),
           title = "Adjusted incidence rate ratio of heart failure in those with vs. without SCMI",
           txt_gp = fpTxtGp(ticks=gpar(fontFamily="", fontsize=8, cex=1.5), label = gpar(fontFamily = "Arial", fontsize=8,cex=1.5), legend=gpar(fontFamily = "Arial", fontsize=8,cex=1.5), xlab=gpar(fontFamily = "Arial", fontsize=8,cex=1.5)))%>%
  fp_set_zebra_style("#f9f9f9")

###Stratified by COVID period###

load("outputs/ResultsSensStratPeriod_clean.Rdata")
StratPeriod<-results_df

rm(results_df)

StratPeriod$COVID<-case_when(StratPeriod$covidperiod == 1 ~ "Nov19-Mar20",
                             StratPeriod$covidperiod == 2 ~ "Mar20-Mar21",
                             StratPeriod$covidperiod == 3 ~ "Mar21-Mar22",
                             StratPeriod$covidperiod == 4 ~ "Mar22-Mar23",
                             StratPeriod$covidperiod == 5 ~ "Mar23-Mar24")
StratPeriod$Outcome<-case_when(StratPeriod$model == 1 ~ "Any HF",
                               StratPeriod$model == 2 ~ "GP HF",
                               StratPeriod$model == 3 ~ "HES HF",
                               StratPeriod$model == 4 ~ "NHFA HF",
                               StratPeriod$model == 5 ~ "Death HF")

Label<-select(StratPeriod, Outcome, COVID)
Label$Outcome<-case_when(Label$COVID!="Nov19-Mar20" ~ "",
                         TRUE ~ Label$Outcome)

forestplot(labeltext = c(Label), boxsize=0.1, line.margin=0.1,xticks.digits = 1,ci.vertices=TRUE,
           hrzl_lines = list("1" = gpar(lty=2), "6" = gpar(lty=2), "11" = gpar(lty=2), "16" = gpar(lty=2), "21" = gpar(lty=2)), 
           mean = StratPeriod$IRR,
           lower = StratPeriod$lower95,
           upper = StratPeriod$upper95,
           zero=1, xlog=TRUE, lwd.ci=gpar(lwd=2), xlab="Incidence rate ratio", 
           clip = c(1,12),
           xticks = c(1, 2, 4,8,12),
           title = "Adjusted incidence rate ratio stratified by COVID time period",
           txt_gp = fpTxtGp(ticks=gpar(fontFamily="", fontsize=8, cex=1.5), label = gpar(fontFamily = "Arial", fontsize=8,cex=1.5), legend=gpar(fontFamily = "Arial", fontsize=8,cex=1.5), xlab=gpar(fontFamily = "Arial", fontsize=8,cex=1.5)))%>%
  fp_set_zebra_style("#f9f9f9")

