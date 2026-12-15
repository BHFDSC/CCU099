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

# This notebook establishes the prior history of a diagnosis/medical event - so begins with hes as these diagnoses are not captured in GDPPR

cohort_demographics = load_table('cohort_demographics')
hes_apc_diagnosis = load_table('hes_apc_diagnosis')

display(cohort_demographics.limit(50))
display(hes_apc_diagnosis.limit(50))


# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Prepare Codelists
# MAGIC A csv style file (or notebook that can be converted into csv) should exist for this in the codelists folder. It should be a list of codes (or labels) in a given coding system (icd10, snomed, etc) that define a concept of interest - eg myocardial infarction aka MI. This section reads them in and reformats them for further use.

# COMMAND ----------

dict_codelists_icd10 = {
    "prior_mh": "./codelists/othermh_ICD10_codelist.txt",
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
        'code', 'Cat', 'phenotype')
    .filter('Cat <> "anxmoodsh"'))

display(codelist_icd10)


# COMMAND ----------

# MAGIC %md
# MAGIC # 3 Prepare dataset

# COMMAND ----------


#For other MH, we only take primary diagnosis

hes_apc_prepared = (
    hes_apc_diagnosis
    .filter('diag_position==1')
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
#Also need to look at those occuring in follow up to censor controls
#For HES mental health, only if in the last three years
cohort_prepared = (
    cohort_demographics
    .select(
        'person_id',
        f.col('date_of_birth').alias('min_date'),
        f.date_sub('cohort_entry_start_date', 1).alias('max_date'),
        f.date_sub('cohort_entry_start_date', 1096).alias('3yrmin_date'),
        f.date_sub('cohort_entry_start_date', 1).alias('3yrmax_date'),
        f.col('cohort_entry_start_date').alias('fumin_date'),
        f.col('follow_up_end_date').alias('fumax_date')
    )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 5 Perform matching

# COMMAND ----------


# Broadcast joins are joins used in situations where on very short list is being compared/joined with another very long list. Codelists are typically shorter (<< 1k items) and primary care sets are typically very long (in the billions), so this is the most efficient approach.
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

hes_apc_matched_3yr = (
    hes_apc_matched    
    .filter("(date >= 3yrmin_date) AND (date <= 3yrmax_date)")
)

hes_apc_matched_sens = (
    hes_apc_matched    
    .filter("(date >= sensmin_date) AND (date <= sensmax_date)")
)

hes_apc_matchedfu = (
    hes_apc_matched
    .filter("(date >= fumin_date) AND (date <= fumax_date)")
)


# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Don't combine as no GDPPR data

# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate

# COMMAND ----------

# Our starting table here might have multiple records per patient, but as with most projects we will eventually need this at patient level (one row per patient). 

#Need first just for othermh

_win = Window.partitionBy('person_id').orderBy('date')


prior_othermh_earliest = (
    hes_apc_matched_prior
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_othermh_earliest = (
    prior_othermh_earliest
    .groupBy('person_id')
    .agg(
        f.first('date').alias('firstpriorothermh_date'),
        f.first('flag').alias('priorothermh'))
)


# 1. Get LastDiag per person_id + cat
prior_othermh_latest = (
   hes_apc_matched_3yr
    .groupBy("person_id", "Cat")
    .agg(f.max("date").alias("LastDiag"))
)

# 2. Get LastEverDiag per person_id
w_person = Window.partitionBy("person_id")

prior_othermh_latest = (
    prior_othermh_latest
    .withColumn("last3yrothermh_date", f.max("LastDiag").over(w_person))
)

# 3. Pivot wider
prior_othermh_latest = (
    prior_othermh_latest
    .groupBy("person_id", "last3yrothermh_date")
    .pivot("Cat")
    .agg(f.max("LastDiag"))
    .withColumn("othermh3yr", f.lit(1))
)

prior_othermh_latest = (
    prior_othermh_latest
    .select("person_id", "last3yrothermh_date", "othermh3yr",
            f.col('dissociative disorder').alias('last3yrdissociative_date'),
            f.col('eating disorder').alias('last3yred_date'),
            f.col('ocd').alias('last3yrocd_date'),
            f.col('personality disorder').alias('last3yrpd_date'),
            f.col('ptsd').alias('last3yrptsd_date'),
            )
)

display(prior_othermh_latest.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 aggregate sensitivity event

# COMMAND ----------

# 1. Get LastDiag per person_id + cat
sens_othermh_latest = (
   hes_apc_matched_3yr
    .groupBy("person_id", "Cat")
    .agg(f.max("date").alias("LastDiag"))
)

# 2. Get LastEverDiag per person_id
w_person = Window.partitionBy("person_id")

sens_othermh_latest = (
    sens_othermh_latest
    .withColumn("lastsensothermh_date", f.max("LastDiag").over(w_person))
)

# 3. Pivot wider
sens_othermh_latest = (
    sens_othermh_latest
    .groupBy("person_id", "lastsensothermh_date")
    .pivot("Cat")
    .agg(f.max("LastDiag"))
    .withColumn("sensothermh", f.lit(1))
)

sens_othermh_latest = (
    sens_othermh_latest
    .select("person_id", "lastsensothermh_date", "sensothermh",
            f.col('dissociative disorder').alias('lastsensrdissociative_date'),
            f.col('eating disorder').alias('lastsensed_date'),
            f.col('ocd').alias('lastsensocd_date'),
            f.col('personality disorder').alias('lastsenspd_date'),
            f.col('ptsd').alias('lastsensptsd_date'),
            )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Aggregate follow up events

# COMMAND ----------

_win = Window.partitionBy('person_id').orderBy('date')


fu_othermh_earliest = (
    hes_apc_matchedfu
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

fu_othermh_earliest = (
    fu_othermh_earliest
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('fuothermh'),
        f.first('date').alias('firstfuothermh_date'),
    )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant other MH information columns to the respective individuals

cohort = load_table('cohort_depr')


cohort_other = (
    cohort
    .join(
        prior_othermh_earliest,
        on='person_id', how='left')
    .join(
        prior_othermh_latest,
        on='person_id', how='left')
    .join(
        sens_othermh_latest,
        on='person_id', how='left')   
    .join(
        fu_othermh_earliest,
        on='person_id', how='left'
    )
)

save_table(cohort_other, 'cohort_other')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_other = load_table('cohort_other')
display(cohort_other.limit(250))