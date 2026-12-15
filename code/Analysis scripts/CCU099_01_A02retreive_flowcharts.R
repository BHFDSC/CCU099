# ==============================================================================
# Purpose & usage
# ------------------------------------------------------------------------------
# Why this script exists:
# - After the Unity Catalog migration, loading/transferring a dataset from databricks  
#   into RStudio Server appears to use more data memory than before.
# - When you sequentially load multiple datasets (e.g., a large dataset split into 
#   multiple smaller datasets [separate tables or using a chunk column]) , the 
#   memory use can be cumulative and does not drop back down after each load, which 
#   was not the case before the migration.
#
# What to do:
# - Try to keep each dataset/chunk you load to a maximum of ~4-6 GB (which can 
#   consume ~22% of memory). We have not made code yet to check the on-disk size 
#   before loading, so expect some trial and error with this.
# - Run this script as a background job and monitor memory:
#   Select the "Background Jobs" tab (you will see other tabs "Console" and "Terminal")
#   Select "Start background job"
#   Select your "R script" and "Working Directory"  
#   Click "Start"
#   Then, in the "Terminal" tab, type `top` and press [Enter] to watch
#   memory usage during the run. You can terminate a job in the "Background Jobs" tab.
# - Note: running this script in a standard R session is possible, but because data memory
#   use is very high when loading in data, you risk not being able to open R anymore
#   when it is running.
#
#
# This script provides two approaches depending on whether you are transferring 
# a list of tables or a single table with a CHUNK column:
#
# - 1) Connects to Databricks and sequentially imports a list of tables.

# - 2) Connects to Databricks and uses the CHUNK column in the databricks table
#   to import chunks sequentially. 
#
# For both approaches:
# - Each table/chunk is read and immediately written to disk using your chosen writer
#   format, then removed from memory and garbage collected.
# - Uses callr::r() so each table's work happens in a fresh R process,
#   helping with memory isolation.
#
# Notes:
# - Writer options supported: RDS (default), CSV.gz, Parquet.
# - CSV.gz uses data.table::fwrite; Parquet uses arrow::write_parquet.
#   Install the packages beforehand if needed.
# - Adjust token/tables to your environment.
# ==============================================================================

# ==============================================================================
# 1)
# Sequential Databricks - Disk export (memory-conscious)
# - Loads each table in its own fresh R process via callr::r()
# - Immediately writes to disk and frees memory
# - Writer options: RDS (default), CSV.gz, Parquet
# ==============================================================================

source("CCU099_01_Functs.R")

library(callr)
library(DBI)
library(odbc)
library(readr)

token <- trimws(readr::read_file(<FILE PATH>/personalaccesstoken.txt"), which="right") #trimws removes the \n character from the end of the string

con_details <- list(
  drv = odbc::odbc(),
  dsn = "databricks",
  HTTPPath = "<FILE PATH>",
  PWD = token
)

catalog <- "<CATALOG>"
db <- "<DATABASE>"
tbl <- c("ccu099_01__inclusion_flowchart")

for (i in tbl) {
  callr::r(function(i, catalog, db, con_details) {
    library(DBI)
    library(odbc)
    library(readr)
    setwd("<FILE PATH>/data")
    
    con <- do.call(DBI::dbConnect, con_details)
    on.exit(DBI::dbDisconnect(con), add = TRUE)
    full_name <- paste(catalog, db, i, sep = ".")
    #query <- paste0("SELECT * FROM ", full_name, " LIMIT 100000")
    query <- paste0("SELECT * FROM ", full_name)
    data <- DBI::dbGetQuery(con, query)
    
    # --- Choose ONE writer (default = RDS). Others are commented for convenience.
    # RDS (default):
    readr::write_rds(data, paste0(i, "flowchart.rds")) #replace with your output folder 
    
    # CSV.gz (uncomment to use):
    # data.table::fwrite(data, paste0(i, ".csv.gz"))
    
    # Parquet (uncomment to use):
    # arrow::write_parquet(data, paste0(i, ".parquet"))
    
    rm(data)
    invisible(gc())
  },
  args = list(i = i, catalog = catalog, db = db, con_details = con_details))
}

setwd("<FILE PATH>")
library(tidyverse)

# Clean data####
cohort <- readRDS("data/ccu099_01__cohort_final_hfcohort.rds")

## Double check this is individuals

length(unique(cohort$person_id))
table(cohort$matched)

#Because I pulled in primary HES HF at the very end, just reorganise this time
cohort<-cohort%>%
  mutate(hfhes_primary = hfhes_primary_v2,
         firsthfhesprimary_date = firsthfhesprimary_datev2)%>%
  select(-hfhes_primary_v2, -firsthfhesprimary_datev2)

## Split into main and sensitivity cohorts - the "not included" are not included in the main flow chart####
maincohort<-cohort%>%
  filter(matched!="not included")%>%
  select(1:4, 7:13, 87:170, 195:201, 204:211,216:217,225:228, 230, 235, 236)

table(maincohort$matched, useNA="ifany")

Flow <- readRDS("data/ccu099_01__inclusion_flowchartflowchart.rds")
Flow<-select(Flow, 1,3, 6,8)


NewFlow<-data.frame(criteria_index = 13, description = "Matched", n_distinct_id = length(which(maincohort$matched == "matchedcase"| maincohort$matched == "matchedcontrol")), excluded_ids = length(which(maincohort$matched == "unmatchedcase")))

Flow<-rbind(Flow, NewFlow)

maincohort<-filter(maincohort, matched == "matchedcase"| matched == "matchedcontrol")

NewFlow<-data.frame(criteria_index = 14, description = "MH diagnosis", n_distinct_id = length(which(maincohort$case2019==1)), excluded_ids = NA)

Flow<-rbind(Flow, NewFlow)

write.csv(Flow, "outputs/True_Flow.csv")
save(Flow, file="outputs/Flow.Rdata")

Flow<-Flow%>%
  mutate(across(c(3, 4), round5))
write.csv(Flow, "outputs/Round_Flow.csv")


table(maincohort$imd_decile, useNA="ifany")
maincohort$imd_decile<-as.integer(maincohort$imd_decile)

save(maincohort, file = "data/maincohort.Rdata")
