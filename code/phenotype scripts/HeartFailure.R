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

SNOMED_24<-read.table("Data resources/GDPPR/20240531_PCD_Refset_Content_v2.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED_code="character", PCD.Refset.ID="character"))              
SNOMED_24<-select(SNOMED_24, Cluster_ID, Cluster_description, SNOMED_code, SNOMED_code_description)
SNOMED_24$Year <- 24
SNOMED_24<-distinct(SNOMED_24)

SNOMED_23<-read.table("Data resources/GDPPR/Expanded_Cluster_List_QOF_v48_2023.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_23<-select(SNOMED_23, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_23$Year <- 23
SNOMED_23<-distinct(SNOMED_23)

SNOMED_22<-read.table("Data resources/GDPPR/Expanded_Cluster_List_QOF_v47_2022.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_22<-select(SNOMED_22, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_22$Year <- 22
SNOMED_22<-distinct(SNOMED_22)

SNOMED_21<-read.table("Data resources/GDPPR/Expanded_Cluster_List_QOF_v46_2021.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_21<-select(SNOMED_21, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_21$Year <- 21
SNOMED_21<-distinct(SNOMED_21)

SNOMED_20<-read.table("Data resources/GDPPR/Expanded_Cluster_List_QOF_v45_2020.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
SNOMED_20<-select(SNOMED_20, Cluster_ID = Cluster.ID, Cluster_description = Cluster.description, SNOMED_code = SNOMED.concept.ID, SNOMED_code_description = Code.description)
SNOMED_20$Year <- 20
SNOMED_20<-distinct(SNOMED_20)

SNOMED_19<-read.table("Data resources/GDPPR/QOF_V41_2_Expanded_Clusters_for_Publication_2019.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(SNOMED.concept.ID="character"))              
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

HF_SNOMED<-SNOMED%>%
  subset(Cluster_ID=="HF_COD"|Cluster_ID=="HFINVITE_COD"|Cluster_ID=="HFLVSD_COD"|Cluster_ID=="HFMEDRVW_COD"|Cluster_ID=="HFPCADEC_COD"|Cluster_ID=="HFPCAPU_COD"|Cluster_ID=="HFPCADEC_COD"|Cluster_ID=="HFPCASU_COD"|Cluster_ID=="HFRES_COD"|Cluster_ID=="HFRVW_COD"|Cluster_ID=="REDEJCFRAC_COD")%>%
  ungroup()%>%
  distinct()
  
####Check how many are in current GDPPR####
GDPPR<-subset(SNOMED, startsWith(Cluster_ID, "GDPPR"))
NonHF<-subset(GDPPR, !(SNOMED_code %in% HF_SNOMED$SNOMED_code))

HF_Add<-subset(NonHF, grepl("heart fail|cardiac fail|ventricular fail|cardiomyop", SNOMED_code_description, ignore.case=TRUE))
HF_Add<-subset(HF_Add, !(grepl("without|referral|score", SNOMED_code_description, ignore.case=TRUE)))

#Just check where they have come from
Check<-subset(SNOMED, SNOMED_code %in% HF_Add$SNOMED_code)

HF_SNOMED<-rbind(HF_SNOMED, HF_Add)

#Set GDPPR code
GDPPR<-select(GDPPR, SNOMED_code, GDPPR = Cluster_ID)
HF_SNOMED<-merge(x=HF_SNOMED, y=GDPPR, by="SNOMED_code", all.x=TRUE, all.y=FALSE)

#Check for duplicates
Dups<-HF_SNOMED%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())%>%
  subset(n>1)

#Take better codes
HF_SNOMED<-HF_SNOMED%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())%>%
  subset(n==1 | n>1 & GDPPR == "GDPPR_COD")%>%
  mutate(n=n())%>%
  subset(n==1 | n>1 & Cluster_ID == "HF_COD")

#Check against Kelly's
Kelly<-read.csv("CodeLists/BHF/Kelly_heart_failure_snomed.csv", colClasses=c(code="character"))

NotInMine<-subset(Kelly, !(code %in% HF_SNOMED$SNOMED_code))
NotInKelly<-subset(HF_SNOMED, !(SNOMED_code %in% Kelly$code))

Check<-subset(SNOMED, SNOMED_code %in% NotInMine$code)
Check<-subset(Check, Cluster_ID=="GDPPR_COD")
Check$GDPPR<-"GDPPR_COD"

HF_SNOMED<-rbind(HF_SNOMED,Check)
HF_SNOMED$PrevProj<-0
HF_SNOMED$PrevProj[HF_SNOMED$SNOMED_code %in% Kelly$code]<-1

HF_SNOMED<-select(HF_SNOMED, -n)

Excl<-subset(HF_SNOMED, !grepl("heart|ventric|cardiac", SNOMED_code_description, ignore.case=TRUE) & Cluster_ID!="HF_COD")
HF_SNOMED<-subset(HF_SNOMED, !(SNOMED_code %in% Excl$SNOMED_code) | Cluster_ID=="GDPPR_COD")

#Final format
HF_SNOMED<-select(HF_SNOMED, 1,2,3,9,8,5,6,7,4,10,11)

write.table(HF_SNOMED, "Codelists/BHF/HF.txt", col.names=TRUE, row.names=FALSE, sep="\t", dec = ".") 
save(HF_SNOMED, file="Codelists/BHF/HF.Rdata")     

#Convert to csv for upload
HF<-read.table("Analyses/Codelists/BHF/HF.txt", , header=TRUE, colClasses=c(SNOMED_code ="character"))
HF<-select(HF, -X19, -X20, -X21, -X22, -X23, -X24, -PrevProj)
write.table(HF, "Analyses/Codelists/BHF/CSV for adding/HF.csv", col.names=TRUE, row.names=FALSE, sep=",", dec = ".", quote=TRUE) 
