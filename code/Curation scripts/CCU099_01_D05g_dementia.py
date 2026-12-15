# Databricks notebook source
# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

# MAGIC %run ./CCU099_01_parameters

# COMMAND ----------

from pyspark.sql import functions as f, DataFrame
from pyspark.sql.window import Window
from functions import load_table, save_table, read_csv_file
from functools import reduce

# COMMAND ----------

# MAGIC %md
# MAGIC # 1 Load tables
# MAGIC
# MAGIC Refer to Table Directory notebook to understand the shorthand names for the tables being loaded.

# COMMAND ----------

# This notebook establishes the prior history of a diagnosis/medical event - so begins with hes and gdppr tables where medical history is most complete

cohort_demographics = load_table('cohort_demographics')
hes_apc_diagnosis = load_table('hes_apc_diagnosis')
gdppr = load_table('gdppr', method = 'gdppr')

display(cohort_demographics.limit(50))
display(hes_apc_diagnosis.limit(50))
display(gdppr.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Prepare Codelists
# MAGIC A csv style file (or notebook that can be converted into csv) should exist for this in the codelists folder. It should be a list of codes (or labels) in a given coding system (icd10, snomed, etc) that define a concept of interest - eg myocardial infarction aka MI. This section reads them in and reformats them for further use.

# COMMAND ----------

dict_codelists_snomed = {
    "prior_dementia": "./codelists/dementia_codelist.txt",
}

list_codelists_snomed = [
    read_csv_file(codelist_path)
    .withColumn('phenotype', f.lit(phenotype))
    .withColumnRenamed('SNOMED_code', 'code' )
    for phenotype, codelist_path in dict_codelists_snomed.items()
]

codelist_snomed = reduce(DataFrame.unionByName, list_codelists_snomed)

codelist_snomed = (
    codelist_snomed
    .select(
        'code', 'phenotype')
        .withColumn('code', f.col('code').cast('string')))

display(codelist_snomed)


# COMMAND ----------

dict_codelists_icd10 = {
    "prior_dementia": "./codelists/dementia_ICD10_codelist.txt",
}

list_codelists_icd10 = [
    read_csv_file(codelist_path)
    .withColumn('phenotype', f.lit(phenotype))
    .withColumnRenamed('ICD10_code', 'code' )
    for phenotype, codelist_path in dict_codelists_icd10.items()
]

codelist_icd10 = reduce(DataFrame.unionByName, list_codelists_icd10)

codelist_icd10 = (
    codelist_icd10
    .select(
        'code', 'phenotype'))

display(codelist_icd10)


# COMMAND ----------

# MAGIC %md
# MAGIC # 3 Prepare dataset
# MAGIC
# MAGIC Here we're looking at medical history from two sources, so we need to make sure the source table is labelled, and the format is compatible to combine the tables together.

# COMMAND ----------

gdppr_prepared = (
    gdppr
    .select(
        'person_id', 'date', 'code',
        f.lit('gdppr').alias('data_source'),
        f.lit(1).alias('source_priority')
    )
)


# COMMAND ----------

hes_apc_prepared = (
    hes_apc_diagnosis
    .select(
        'person_id', 'code',
        f.col('epistart').alias('date'),
        f.lit('hes_apc').alias('data_source'),
        f.lit(2).alias('source_priority')
    )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Prepare cohort dates

# COMMAND ----------

# This notebook is looking at history of a condition BEFORE the study start. Their history can only occur between being born and the study start date. #For dementia we also look 6 months after SMI diagnosis so at the latest it would be cohort_entry end date
cohort_prepared = (
    cohort_demographics
    .select(
        'person_id',
        f.col('date_of_birth').alias('min_date'),
        f.date_sub('cohort_entry_end_date', 1).alias('max_date')
    )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 5 Perform matching

# COMMAND ----------

# Broadcast joins are joins used in situations where on very short list is being compared/joined with another very long list. Codelists are typically shorter (<< 1k items) and primary care sets are typically very long (in the billions), so this is the most efficient approach.

# Here the code is retrieving (inner matching) only the primary care records with the relevant disease/event of interest (eg MI)
gdppr_matched = (
    gdppr_prepared
    .join(
        f.broadcast(codelist_snomed),
        on='code', how='inner'
    )
    .join(
        cohort_prepared,
        on='person_id', how='inner'
    ))

gdppr_matched_prior = (
    gdppr_matched
    .filter("(date >= min_date) AND (date <= max_date)")
)

display(gdppr_matched.limit(10))


# COMMAND ----------

# And a similar approach is taken for records sourced from hospital care rather than primary care

hes_apc_matched = (
    hes_apc_prepared
    .join(
        f.broadcast(codelist_icd10),
        on='code', how='inner'
    )
    .join(
        cohort_prepared,
        on='person_id', how='inner'
    ))

hes_apc_matched_prior = (
    hes_apc_matched    
    .filter("(date >= min_date) AND (date <= max_date)")
)


# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Combine

# COMMAND ----------

# Records from both primary and hospital care are combined (appended) here into one longer table

prior_dementia_events = (
    gdppr_matched_prior
    .unionByName(hes_apc_matched_prior)
)

display(prior_dementia_events)


# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate prior events

# COMMAND ----------

# We have previously defined primary care sourced records as priority '1' and hospital as priority '2'
_win = Window.partitionBy('person_id').orderBy('date', 'source_priority')

# Our starting table here might have multiple records per patient, but as with most projects we will eventually need this at patient level (one row per patient). We therefore prioritise the earliest, and if multiple still, those from gdppr

prior_dementia_earliest = (
    prior_dementia_events
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_dementia_earliest = (
    prior_dementia_earliest
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('dementia'),
        f.first('date').alias('firstdementia_date'),
        f.first('data_source').alias('dementia_source')
    )
)



# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant information columns to the respective individuals

cohort = load_table('cohort_meds')

cohort_dementia = (
    cohort
    .join(
        prior_dementia_earliest,
        on='person_id', how='left'
    )
)

   
save_table(cohort_dementia, 'cohort_dementia')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_dementia = load_table('cohort_dementia')
display(cohort_dementia.limit(250))