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

cohort_hf = load_table('cohort_hf')
hes_apc_diagnosis = load_table('hes_apc_diagnosis')
gdppr = load_table('gdppr', method = 'gdppr')

display(cohort_hf.limit(50))
display(hes_apc_diagnosis.limit(50))
display(gdppr.limit(50))


# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Prepare Codelists
# MAGIC A csv style file (or notebook that can be converted into csv) should exist for this in the codelists folder. It should be a list of codes (or labels) in a given coding system (icd10, snomed, etc) that define a concept of interest - eg myocardial infarction aka MI. This section reads them in and reformats them for further use.

# COMMAND ----------

dict_codelists_snomed = {
    "prior_comorb": "./codelists/comorb_codelist.txt",
}

list_codelists_snomed = [
    read_csv_file(codelist_path)
    .withColumn('phenotype', f.lit(phenotype))
    .withColumnRenamed('SNOMED_code', 'code')
    for phenotype, codelist_path in dict_codelists_snomed.items()
]

codelist_snomed = reduce(DataFrame.unionByName, list_codelists_snomed)

codelist_snomed = (
    codelist_snomed
    .select(
        'code', 'Cat', 'phenotype')
    .withColumn('code', f.col('code').cast('string')))

display(codelist_snomed)


# COMMAND ----------

dict_codelists_icd10 = {
    "prior_comorb": "./codelists/comorb_ICD10_codelist.txt",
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
        'code', 'Cat', 'phenotype'))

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
        f.lit('gdppr').alias('data_source')
    )
)



# COMMAND ----------


#Take any position for comorbidity

hes_apc_prepared = (
    hes_apc_diagnosis
    .select(
        'person_id', 'code',
        f.col('epistart').alias('date'),
        f.lit('hes_apc').alias('data_source')
    )
)

display(hes_apc_prepared.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Prepare cohort dates

# COMMAND ----------

# This notebook is looking at history of a condition BEFORE the study start. Their history can only occur between being born and the study start date. This code prepares that criteria to be applied later

cohort_prepared = (
    cohort_hf
    .select(
        'person_id',
        f.col('date_of_birth').alias('min_date'),
        f.date_sub('cohort_entry_end_date', 1).alias('max_date'),
        f.date_sub('sens_entry_end_date', 1).alias('sensmax_date'),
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

# The filtering is to make sure the record are stricly 'prior' to the study start date.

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

hes_apc_matched_sens = (
    hes_apc_matched    
    .filter("(date >= min_date) AND (date <= sensmax_date)")
)

display(hes_apc_matched_prior.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Don't combine as need seperate measures

# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate prior events

# COMMAND ----------

# Our starting table here might have multiple records per patient, but as with most projects we will eventually need this at patient level (one row per patient). We therefore prioritise the earliest, and if multiple still, those from gdppr

prior_comorb_earliestGP = (
    gdppr_matched_prior
    .groupBy("person_id")
    .pivot("Cat")
    .agg(f.min("date").alias("FirstDiag"))
)

prior_comorb_earliestGP = (
    prior_comorb_earliestGP
    .drop('Afib resolved', 'asthma resolved', 'ckd resolved', 'copd resolved', 'epilepsy resolved', 'hypertension resolved', 'diabetes resolved'))

exclude = 'person_id'

prior_comorb_earliestGP = (
    prior_comorb_earliestGP
    .select([
        f.col(c) if c == exclude else f.col(c).alias(f"firstgp_{c}")
        for c in prior_comorb_earliestGP.columns])
)

display(prior_comorb_earliestGP)

#Latest GP
prior_comorb_latestGP = (
    gdppr_matched_prior
    .groupBy("person_id")
    .pivot("Cat")
    .agg(f.max("date").alias("LastDiag"))
)

prior_comorb_latestGP = (
    prior_comorb_latestGP
    .select([
        f.col(c) if c == exclude else f.col(c).alias(f"lastgp_{c}")
        for c in prior_comorb_latestGP.columns])
)

#Do the same for HES
prior_comorb_earliestHES = (
    hes_apc_matched_prior
    .groupBy("person_id")
    .pivot("Cat")
    .agg(f.min("date").alias("FirstDiag"))
)

prior_comorb_earliestHES = (
    prior_comorb_earliestHES
    .select([
        f.col(c) if c == exclude else f.col(c).alias(f"firsthes_{c}")
        for c in prior_comorb_earliestHES.columns])
)

#Latest GP
prior_comorb_latesttHES = (
    hes_apc_matched_prior
    .groupBy("person_id")
    .pivot("Cat")
    .agg(f.max("date").alias("LastDiag"))
)

prior_comorb_latesttHES = (
    prior_comorb_latesttHES
    .select([
        f.col(c) if c == exclude else f.col(c).alias(f"lasthes_{c}")
        for c in prior_comorb_latesttHES.columns])
)



# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Aggregate sensitivity events

# COMMAND ----------

# 1. Get LastDiag per person_id + cat
#Do the same for HES
prior_comorb_earliestsenshes = (
    hes_apc_matched_sens
    .groupBy("person_id")
    .pivot("Cat")
    .agg(f.min("date").alias("FirstDiag"))
)

prior_comorb_earliestsenshes = (
    prior_comorb_earliestsenshes
    .select([
        f.col(c) if c == exclude else f.col(c).alias(f"sensfirsthes_{c}")
        for c in prior_comorb_earliestsenshes.columns])
)

#Latest HES
prior_comorb_latestsenshes = (
    hes_apc_matched_sens
    .groupBy("person_id")
    .pivot("Cat")
    .agg(f.max("date").alias("LastDiag"))
)

prior_comorb_latestsenshes = (
    prior_comorb_latestsenshes
    .select([
        f.col(c) if c == exclude else f.col(c).alias(f"senlasthes_{c}")
        for c in prior_comorb_latestsenshes.columns])
)



# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant information columns to the respective individuals

cohort = load_table('cohort_hf')

cohort_comorb = (
    cohort
    .join(
        prior_comorb_earliestGP,
        on='person_id', how='left'
    )
    .join(
        prior_comorb_latestGP,
        on='person_id', how='left'
    )
    .join(
        prior_comorb_earliestHES,
        on='person_id', how='left'
    )
    .join(
        prior_comorb_latesttHES,
        on='person_id', how='left'
    ) 
    .join(
        prior_comorb_earliestsenshes,
        on='person_id', how='left'
    )
    .join(
        prior_comorb_latestsenshes,
        on='person_id', how='left'
    )
)
    
save_table(cohort_comorb, 'cohort_comorb')

display(cohort_comorb.limit(10))

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_comorb = load_table('cohort_comorb')
display(cohort_comorb.limit(250))