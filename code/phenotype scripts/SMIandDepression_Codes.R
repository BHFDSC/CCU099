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

SMI_SNOMED<-SNOMED%>%
  subset(Cluster_ID=="MH_COD"|Cluster_ID=="MHINVITE_COD"|Cluster_ID=="MHEXC_COD"|Cluster_ID=="MHP_COD")%>%
  ungroup()%>%
  distinct()

#Are there any remission codes to add?
SMI_Rem<-subset(SNOMED, Cluster_ID=="MHREM_COD")
length(which(SMI_Rem$SNOMED_code %in% SMI_SNOMED$SNOMED_code))
#No

length(unique(SMI_SNOMED$SNOMED_code))

DEP_SNOMED<-SNOMED%>%
  subset(Cluster_ID=="DEPR_COD"|Cluster_ID=="DEPRINVITE_COD"|Cluster_ID=="DEPSUPP_COD"|Cluster_ID=="DEPRVW_COD"|Cluster_ID=="DEPEXC_COD")%>%
  ungroup()%>%
  distinct()

#Are there any remission codes to add?
Dep_Rem<-subset(SNOMED, Cluster_ID=="DEPRES_COD")
length(which(Dep_Rem$SNOMED_code %in% DEP_SNOMED$SNOMED_code))

#Yes - add it
DEPREM_SNOMED<-SNOMED%>%
  subset(Cluster_ID=="DEPRES_COD")%>%
  ungroup()%>%
  distinct()

DEP_SNOMED<-rbind(DEP_SNOMED, DEPREM_SNOMED)

length(unique(DEP_SNOMED$SNOMED_code))

#Check Kelly's list
Kel<-read.table("CodeLists/UKLLC/Other/CCU046_03_codelists_Kelly.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(code="character"))
Check<-subset(Kel, !(Kel$code %in% SMI_SNOMED$SNOMED_code) & !(Kel$code %in% DEP_SNOMED$SNOMED_code))

####Exclude and group####
SMI_SNOMED_Select<-SMI_SNOMED%>%
  mutate(SNOMED_code_description = tolower(SNOMED_code_description))%>%
  mutate(Group = case_when(grepl("hysterical|epileptic|stimulant|alcohol|confusion|schemazia|lethal|phencyclidine", SNOMED_code_description) ~ "DROP",
                           grepl("postpartum", SNOMED_code_description) & !grepl("bipolar", SNOMED_code_description) ~ "DROP",
                           grepl("organic", SNOMED_code_description) & !grepl("non-organic", SNOMED_code_description) ~ "DROP",
                          grepl("depress", SNOMED_code_description) & !grepl("schiz|bipolar", SNOMED_code_description) ~ "Depression",
                          TRUE ~ "SMI"))


#Match to UCL
Aurum<-read.table("Data resources/CPRD/CPRD_CodeBrowser_202406_Aurum/CPRD_CodeBrowser_202406_Aurum/CPRDAurumMedical.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(MedCodeId="character", SnomedCTConceptId="character"))
UCL<-read.table("R:/Datamind_Repurposing/Codelists/SMI/Final2023/UCLDoP_SMISNOMED.txt", header=TRUE, fill=TRUE, sep="\t", quote="", colClasses=c(Aurum.MedCode="character", Code = "character"))
length(which(UCL$Code %in% SMI_SNOMED_Select$SNOMED_code))
length(unique(UCL$Code))
UCL<-select(UCL, Code, Cat = Group)
UCL<-distinct(UCL)

SMI_SNOMED_Select<-merge(x=SMI_SNOMED_Select, y=UCL, by.x="SNOMED_code", by.y="Code", all.x=TRUE, all.y=FALSE)

#Final groups
SMI_SNOMED_Select$Cat[grepl("delusion", SMI_SNOMED_Select$SNOMED_code_description) & is.na(SMI_SNOMED_Select$Cat)& SMI_SNOMED_Select$Group!="DROP"]<-"other psychosis"
SMI_SNOMED_Select$Cat[SMI_SNOMED_Select$Group=="Depression" & is.na(SMI_SNOMED_Select$Cat)]<-"Depression"
SMI_SNOMED_Select$Cat[SMI_SNOMED_Select$Cluster_ID=="MHINVITE_COD"|SMI_SNOMED_Select$Cluster_ID=="MHP_COD"|SMI_SNOMED_Select$Cluster_ID=="MHEXC_COD"|SMI_SNOMED_Select$Cluster_ID==""]<-"SMI_Admin"

SMI_SNOMED_Select<-select(SMI_SNOMED_Select, c(1,2,3,10, 9,6,7, 8, 5, 11, 12))

####Exclude and group depression####
DEP_SNOMED_select<-DEP_SNOMED%>%
  mutate(SNOMED_code_description = tolower(SNOMED_code_description))%>%
  mutate(Cat = case_when(grepl("premenstrual|dementia|antenatal|postnatal|postpartum|amphetamine", SNOMED_code_description) ~ "DROP",
                           grepl("manic|bipolar", SNOMED_code_description) ~ "bipolar",
                           grepl("schizophrenic", SNOMED_code_description) ~ "schizophrenia",
                           grepl("schizoaffective|cotard", SNOMED_code_description) ~ "other psychosis",
                           TRUE ~ "Depression"))

DEP_SNOMED_select$Cat[DEP_SNOMED_select$Cluster_ID=="DEPRINVITE_COD"|DEP_SNOMED_select$Cluster_ID=="DEPRVW_COD"|DEP_SNOMED_select$Cluster_ID=="DEPSUPP_COD"]<-"DEP_Admin"

DEP_SNOMED_select<-select(DEP_SNOMED_select, c(1,2,3,10, 9,6,7, 8, 5, 11))

write.table(SMI_SNOMED, "Codelists/BHF/SMI_WithExclusions.txt", col.names=TRUE, row.names=FALSE, sep="\t", dec = ".") 
write.table(DEP_SNOMED_select, "Codelists/BHF/DEP_WithExclusions.txt", col.names=TRUE, row.names=FALSE, sep="\t", dec = ".") 

####Create final lists####
SMI_SNOMED_Select<-subset(SMI_SNOMED_Select, Group!="DROP")
DEP_SNOMED_select<-subset(DEP_SNOMED_select, Cat!="DROP")
SMI_SNOMED_Select<-select(SMI_SNOMED_Select, -Group)                

DEP_SNOMED_select$Cluster = "DEP"
SMI_SNOMED_Select$Cluster = "SMI"

AllMH<-rbind(SMI_SNOMED_Select, DEP_SNOMED_select)
AllMH<-AllMH%>%
  group_by(SNOMED_code)%>%
  pivot_wider(names_from = Cluster, values_from = Cluster)%>%
  mutate(n=n())

#Fix the duplicates
AllMH<-AllMH%>%
  group_by(SNOMED_code)%>%
  subset(n==1 | (n>1 & Cat=="Depression" & grepl("DEP", Cluster_ID))|(n>1 & Cat=="bipolar" & grepl("MH", Cluster_ID))|
           (n>1 & Cat=="schizophrenia" & grepl("MH", Cluster_ID))|(n>1 & Cat=="other psychosis" & grepl("MH", Cluster_ID)))%>%
  mutate(SMI = case_when(is.na(SMI) & n>1 ~ SMI,
                         TRUE ~ SMI),
         DEP = case_when(is.na(DEP) & n>1 ~ DEP,
                         TRUE ~ DEP))%>%
  mutate(n=n())

table(AllMH$Cat, useNA="ifany")
SMI_SNOMED_FINAL<-subset(AllMH, Cat == "other psychosis" | Cat =="bipolar" | Cat=="schizophrenia"|Cat=="SMI_Admin")
DEP_SNOMED_FINAL<-subset(AllMH, Cat == "Depression"|Cat=="DEP_Admin")

####Check how many are in current GDPPR####
GDPPR<-subset(SNOMED, startsWith(Cluster_ID, "GDPPR"))
NonMH<-subset(GDPPR, !(SNOMED_code %in% SMI_SNOMED$SNOMED_code) & !(SNOMED_code %in% DEP_SNOMED$SNOMED_code))

MH_Add<-subset(NonMH, grepl("psych|SMI|mental|schizo|bipolar|depress|mania|manic", SNOMED_code_description, ignore.case=TRUE))

#All mania codes pull up e.g. leishmania/Romania
#Manic pulls up an excluded code
#remove autism codes  - active disintegrative psychosis
MH_Add<-subset(MH_Add, !(grepl("screen|score|referral|anxiety|oxygen|mania|manic|hyster|SMI|assess|obes|throat|developmental|protein|dementia|Alzheimer|Psychomotor|disint", SNOMED_code_description, ignore.case=TRUE)))

#None to add!

#Set GDPPR code
GDPPR<-select(GDPPR, SNOMED_code, GDPPR = Cluster_ID)
SMI_SNOMED_FINAL<-merge(x=SMI_SNOMED_FINAL, y=GDPPR, by="SNOMED_code", all.x=TRUE, all.y=FALSE)
DEP_SNOMED_FINAL<-merge(x=DEP_SNOMED_FINAL, y=GDPPR, by="SNOMED_code", all.x=TRUE, all.y=FALSE)

#Check for duplicates
Dups<-SMI_SNOMED_FINAL%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())%>%
  subset(n>1)

SMI_SNOMED_FINAL<-SMI_SNOMED_FINAL%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())%>%
  subset(n==1 | n>1 & GDPPR == "GDPPR_COD")%>%
  mutate(n=n())

Dups<-DEP_SNOMED_FINAL%>%
  group_by(SNOMED_code)%>%
  mutate(n=n())%>%
  subset(n>1)

#Final check with Kelly's

CheckKelly<-subset(Kel, !(Kel$code %in% SMI_SNOMED_FINAL$SNOMED_code) & !(Kel$code %in% DEP_SNOMED_FINAL$SNOMED_code))
CheckSMI<-subset(SMI_SNOMED_FINAL, !(SMI_SNOMED_FINAL$SNOMED_code %in% Kel$code))
CheckDep<-subset(DEP_SNOMED_FINAL, !(DEP_SNOMED_FINAL$SNOMED_code %in% Kel$code))

#Check for final generic codes
Excl<-subset(SMI_SNOMED_FINAL, !grepl("schiz|psychos|psychot|bipol|mania|manic|mental health", SNOMED_code_description, ignore.case=TRUE) & Cluster_ID!="MH_COD")
SMI_SNOMED_FINAL<-subset(SMI_SNOMED_FINAL, !(SNOMED_code %in% Excl$SNOMED_code))

Excl<-subset(DEP_SNOMED_FINAL, !grepl("depress", SNOMED_code_description, ignore.case=TRUE) & Cluster_ID!="DEPR_COD")

#Check against previous project
DEP_SNOMED_FINAL$PrevProj<-0
DEP_SNOMED_FINAL$PrevProj[DEP_SNOMED_FINAL$SNOMED_code %in% Kel$code]<-1

SMI_SNOMED_FINAL$PrevProj<-0
SMI_SNOMED_FINAL$PrevProj[SMI_SNOMED_FINAL$SNOMED_code %in% Kel$code]<-1

#Final format
DEP_SNOMED_FINAL<-select(DEP_SNOMED_FINAL, -n)
SMI_SNOMED_FINAL<-select(SMI_SNOMED_FINAL, -n)

write.table(SMI_SNOMED_FINAL, "Codelists/BHF/SMI_20250716.txt", col.names=TRUE, row.names=FALSE, sep="\t", dec = ".") 
write.table(DEP_SNOMED_FINAL, "Codelists/BHF/DEPRESSION_20250716.txt", col.names=TRUE, row.names=FALSE, sep="\t", dec = ".")

#Convert to csv for upload
SMI<-read.table("Analyses/Codelists/BHF/SMI_20250716.txt", , header=TRUE, colClasses=c(SNOMED_code ="character"))
SMI<-select(SMI, -X19, -X20, -X21, -X22, -X23, -X24, -SMI, -DEP, -PrevProj)
write.table(SMI, "Analyses/Codelists/BHF/CSV for adding/SMI.csv", col.names=TRUE, row.names=FALSE, sep=",", dec = ".", quote=TRUE) 


DEP<-read.table("Analyses/Codelists/BHF/DEPRESSION_20250716.txt", , header=TRUE, colClasses=c(SNOMED_code ="character"))
DEP<-select(DEP, -X19, -X20, -X21, -X22, -X23, -X24, -SMI, -DEP, -PrevProj)
write.table(DEP, "Analyses/Codelists/BHF/CSV for adding/DEP.csv", col.names=TRUE, row.names=FALSE, sep=",", dec = ".", quote=TRUE) 


