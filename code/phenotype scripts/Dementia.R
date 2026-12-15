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

Dementia_SNOMED<-SNOMED%>%
  subset(Cluster_ID=="DEM_COD"|Cluster_ID=="DEMCP_COD"|Cluster_ID=="DEMCPDEC_COD"|Cluster_ID=="DEMCPEXC_COD"|Cluster_ID=="DEMCPRVW_COD"| Cluster_ID=="DEMCPRVWDEC_COD"|Cluster_ID=="DEMCPRVWEXC_COD"|Cluster_ID=="DEMEXC_COD"|Cluster_ID=="DEMINVITE_COD"|Cluster_ID=="DEMMEDRVW_COD"|Cluster_ID=="DEMPCADEC_COD"|Cluster_ID=="DEMPCAPU_COD")%>%
  ungroup()%>%
  distinct()
  
Check<-SNOMED%>%
  subset(Cluster_ID=="DEMALZ_COD"|Cluster_ID=="DEMFTEMP_COD" |Cluster_ID=="DEMLEWY_COD"|Cluster_ID=="DEMMIX_COD"|Cluster_ID=="DEMOTHER_COD"|Cluster_ID=="DEMVASC_COD")%>%
  ungroup()%>%
  distinct()

length(which(Check$SNOMED_code %in% Dementia_SNOMED$SNOMED_code)) #All in Dementia so can ignore!

#Check for new codes
GDPPR<-subset(SNOMED, startsWith(Cluster_ID, "GDPPR"))
NonDem<-subset(GDPPR, !(SNOMED_code %in% Dementia_SNOMED$SNOMED_code))

Dem_Add<-subset(NonDem, grepl("demen|alzh", SNOMED_code_description, ignore.case=TRUE))

GDPPR<-select(GDPPR, SNOMED_code, GDPPR = Cluster_ID)
Dementia_SNOMED<-merge(x=Dementia_SNOMED, y=GDPPR, by="SNOMED_code", all.x=TRUE, all.y=FALSE)

#Check for duplicates
Dups<-Dementia_SNOMED%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())%>%
  subset(n>1)

Dementia_SNOMED<-Dementia_SNOMED%>%
  subset(n==1 |(n>1 & Cluster_ID!="DEMCPEXC_COD" & Cluster_ID !="DEMCPRVWEXC_COD"& Cluster_ID !="DEMEXC_COD"))%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())

#Exclude those that are too generic
Excl<-subset(Dementia_SNOMED, !grepl("demen|alzh", SNOMED_code_description, ignore.case=TRUE) & Cluster_ID!="DEM_COD")

Dementia_SNOMED<-subset(Dementia_SNOMED, !(SNOMED_code %in% Excl$SNOMED_code))

#Final format
Dementia_SNOMED<-select(Dementia_SNOMED, 1,2,3,10,9,6,7,8,5,11)

write.table(Dementia_SNOMED, "Codelists/BHF/Dementia.txt", col.names=TRUE, row.names=FALSE, sep="\t", dec = ".") 
save(Dementia_SNOMED, file="Codelists/BHF/Dementia.Rdata")   

#Convert to csv for upload
DEM<-read.table("Analyses/Codelists/BHF/Dementia.txt", , header=TRUE, colClasses=c(SNOMED_code ="character"))
DEM<-select(DEM, -X19, -X20, -X21, -X22, -X23, -X24)
write.table(DEM, "Analyses/Codelists/BHF/CSV for adding/DEM.csv", col.names=TRUE, row.names=FALSE, sep=",", dec = ".", quote=TRUE) 
