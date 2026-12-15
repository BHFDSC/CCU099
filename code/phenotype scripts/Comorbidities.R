####Cross check current SMI codes with MH_COD####
rm(list = ls(all.names = TRUE))
####Libraries####
library(tidyverse)

####Working directory####
#In office
setwd("<FILE PATH>")

#At home
#setwd("<FILE PATH>")

#Pull in SNOMED QOF lists. 
#Note the latest SNOMED codes can be downloaded here: https://digital.nhs.uk/data-and-information/data-collections-and-data-sets/data-collections/quality-and-outcomes-framework-qof/quality-and-outcome-framework-qof-business-rules/primary-care-domain-reference-set-portal
#Just click "download the data files" and save the latest PCD_Refset_Content file

####SNOMED####

#Taken the most recent codes from the RefSet but also included any that were in QOF prior to this

SNOMED_24<-read.table("Analyses/Data resources/GDPPR/20240531_PCD_Refset_Content_v2.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED_code="character", PCD.Refset.ID="character"))              
SNOMED_24<-select(SNOMED_24, Cluster_ID, Cluster_description, SNOMED_code, SNOMED_code_description)
SNOMED_24$Year <- 24
SNOMED_24<-distinct(SNOMED_24)

SNOMED_23<-read.table("Analyses/Data resources/GDPPR/Expanded_Cluster_List_QOF_v48_2023.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_23<-select(SNOMED_23, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_23$Year <- 23
SNOMED_23<-distinct(SNOMED_23)

SNOMED_22<-read.table("Analyses/Data resources/GDPPR/Expanded_Cluster_List_QOF_v47_2022.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_22<-select(SNOMED_22, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_22$Year <- 22
SNOMED_22<-distinct(SNOMED_22)

SNOMED_21<-read.table("Analyses/Data resources/GDPPR/Expanded_Cluster_List_QOF_v46_2021.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_21<-select(SNOMED_21, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_21$Year <- 21
SNOMED_21<-distinct(SNOMED_21)

SNOMED_20<-read.table("Analyses/Data resources/GDPPR/Expanded_Cluster_List_QOF_v45_2020.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_20<-select(SNOMED_20, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_20$Year <- 20
SNOMED_20<-distinct(SNOMED_20)

SNOMED_19<-read.table("Analyses/Data resources/GDPPR/QOF_V41_2_Expanded_Clusters_for_Publication_2019.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_19<-select(SNOMED_19, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_19$Year <- 19
SNOMED_19<-distinct(SNOMED_19)

SNOMED<-rbind(SNOMED_19, SNOMED_20, SNOMED_21, SNOMED_22, SNOMED_23, SNOMED_24)
SNOMED<-select(SNOMED, -Cluster_description)

#Need to make the terms the same!
SNOMED<-SNOMED%>%
  group_by(Cluster_ID, SNOMED_code)%>%
  mutate(MaxYear=max(Year), n=n())%>%
  arrange(Cluster_ID, SNOMED_code, Year)%>%
  mutate(Term=case_when(Year==24 ~ SNOMED_code_description,
                        Year==23 & MaxYear==23 ~ SNOMED_code_description,
                        Year==22 & MaxYear==22 ~ SNOMED_code_description,
                        Year==21 & MaxYear==21 ~ SNOMED_code_description,
                        Year==20 & MaxYear==20 ~ SNOMED_code_description,
                        Year==19 & MaxYear==19 ~ SNOMED_code_description,
                        TRUE ~ NA))%>%
  fill(Term, .direction = "up")%>%
  mutate(SNOMED_code_description=Term)%>%
  select(-Term, -MaxYear)%>%
  distinct()%>%
  pivot_wider(names_from=Year, values_from = Year)%>%
  distinct()

length(unique(SNOMED$SNOMED_code))

#Filter based on cluster id. Note I have not included codes for being invited for e.g. depression care plan. Patients shouldn't have this without a diagnosis.
table(SNOMED$Cluster_ID)

#Comorbidities
Comorb_SNOMED<-SNOMED%>%
  mutate(group = case_when(Cluster_ID == "AST_COD" ~ "asthma",
                           Cluster_ID == "ASTRES_COD" ~ "asthma_resolved",
                           Cluster_ID == "AFIB_COD" ~ "afib",
                           Cluster_ID == "AFIBRES_COD" ~ "afib_resolved",
                           Cluster_ID == "CAN_COD" ~ "cancer",
                           Cluster_ID == "CHD_COD" ~ "chd",
                           Cluster_ID == "CKD_COD" ~ "ckd",
                           Cluster_ID == "CKD1AND2_COD" ~ "ckd",
                           Cluster_ID == "CKDRES_COD" ~ "ckd_resolved",
                           Cluster_ID == "COPD_COD" ~ "copd",
                           Cluster_ID == "COPDRES_COD" ~ "copd_resolved",
                           Cluster_ID == "DM_COD" ~ "diabetes",
                           Cluster_ID == "DMRES_COD" ~ "diabetes_resolved",
                           Cluster_ID == "EPIL_COD" ~ "epilepsy",
                           Cluster_ID == "EPILRES_COD" ~ "epilepsy_resolved",
                           Cluster_ID == "HYP_COD" ~ "hypertension",
                           Cluster_ID == "HYPRES_COD" ~ "hypertension_resolved",
                           Cluster_ID == "PAD_COD" ~ "pad",
                           Cluster_ID == "RARTH_COD" ~ "ra",
                           Cluster_ID == "TIA_COD" ~ "stroke",
                           Cluster_ID == "STRK_COD" ~ "stroke",
                           TRUE ~ NA))%>%
  filter(!is.na(group))%>%
  ungroup()%>%
  distinct()

table(Comorb_SNOMED$Cluster_ID)
####Check how many are in current GDPPR####
GDPPR<-subset(SNOMED, startsWith(Cluster_ID, "GDPPR"))
NoComorb<-subset(GDPPR, !(SNOMED_code %in% Comorb_SNOMED$SNOMED_code))

comorb_Add<-subset(NoComorb, grepl("asthma|copd|fibrilation|cancer|heart|kidney|diabet|epilep|hypertens|osteopor|arterial|arthritis|stroke", SNOMED_code_description, ignore.case=TRUE))

comorb_Add<-subset(comorb_Add, !(grepl("without|referral|score|monitoring|estim|prevent|invit|screen|except", SNOMED_code_description, ignore.case=TRUE)))

#Just check where they have come from
Check<-subset(SNOMED, SNOMED_code %in% comorb_Add$SNOMED_code)


#Set GDPPR code
GDPPR<-select(GDPPR, SNOMED_code, GDPPR = Cluster_ID)
Comorb_SNOMED<-merge(x=Comorb_SNOMED, y=GDPPR, by="SNOMED_code", all.x=TRUE, all.y=FALSE)

#Check for duplicates
Dups<-Comorb_SNOMED%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())%>%
  subset(n>1)

#Take better codes
Comorb_SNOMED<-Comorb_SNOMED%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())%>%
  subset(n==1 | n>1 & !(GDPPR == "GDPPR_COD"))%>%
  mutate(n=n())%>%
  subset(n==1 | n>1 & Cluster_ID == "COPD_COD")

#Final format
Comorb_SNOMED<-select(Comorb_SNOMED, 1,2,3,10,9,6,7,8,5,11,12)

write.table(Comorb_SNOMED, "Analyses/Codelists/BHF/comorb.txt", col.names=TRUE, row.names=FALSE, sep="\t", dec = ".") 
save(Comorb_SNOMED, file="Analyses/Codelists/BHF/comorb.Rdata")     

#Convert to csv for upload
Comorb<-read.table("Analyses/Codelists/BHF/comorb.txt", , header=TRUE, colClasses=c(SNOMED_code ="character"))
Comorb<-select(Comorb, SNOMED_code, cat=group, SNOMED_code_description)

Comorb$SNOMED_code_description<-gsub('"\"', "", Comorb$SNOMED_code_description)
Comorb$SNOMED_code_description<-gsub('"', "", Comorb$SNOMED_code_description)
  
write.table(Comorb, "Analyses/Codelists/BHF/CSV for adding/Comorb.csv", col.names=TRUE, row.names=FALSE, sep=",", dec = ".", quote=TRUE) 
