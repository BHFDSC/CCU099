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
    "prior_depression": "./codelists/depression_codelist.txt",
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
    "prior_depression": "./codelists/depression_ICD10_codelist.txt",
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


#For depression, we only take primary diagnosis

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
#For HES depression, need a flag to say if in the last three years
#Also need events in follow up

cohort_prepared = (
    cohort_demographics
    .select(
        'person_id',
        f.col('date_of_birth').alias('min_date'),
        f.date_sub('cohort_entry_start_date', 1).alias('max_date'),
        f.date_sub('cohort_entry_start_date', 1096).alias('3yrmin_date'),
        f.date_sub('cohort_entry_start_date', 1).alias('3yrmax_date'),
        f.date_sub('sens_entry_start_date', 1096).alias('sensmin_date'),
        f.date_sub('sens_entry_start_date', 1).alias('sensmax_date'),
        f.col('cohort_entry_start_date').alias('fumin_date'),
        f.col('follow_up_end_date').alias('fumax_date')
    )
)


# COMMAND ----------

# MAGIC %md
# MAGIC # 5 Perform matching

# COMMAND ----------

# Broadcast joins are joins used in situations where on very short list is being compared/joined with another very long list. Codelists are typically shorter (<< 1k items) and primary care sets are typically very long (in the billions), so this is the most efficient approach.

# Here the code is retrieving (inner matching) only the primary care records with the relevant disease/event of interest 

# Two separate data frames - for prior and in follow up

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


gdppr_matched_fu = (
    gdppr_matched
    .filter("(date >= fumin_date) AND (date <= fumax_date)"))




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
display(hes_apc_matchedfu.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Don't combine as need seperate measures

# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate prior events

# COMMAND ----------

_win = Window.partitionBy('person_id').orderBy('date')

# Our starting table here might have multiple records per patient, but as with most projects we will eventually need this at patient level (one row per patient). We therefore prioritise the earliest, and if multiple still, those from gdppr

prior_depression_earliestGP = (
    gdppr_matched_prior
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_depression_earliestGP = (
    prior_depression_earliestGP
    .groupBy('person_id')
    .agg(
        f.first('date').alias('firstpriordepgp_date'),
        f.first('flag').alias('priordepgp')
    )
)

#Split latest by category as need to define those that are admin codes only
prior_depression_diag = (
    gdppr_matched_prior
    .groupBy("person_id", "Cat")
    .agg(f.max("date").alias("LastDiag"))
)

# 2. Get LastEverDiag per person_id
w_person = Window.partitionBy("person_id")

prior_depression_diag = (
    prior_depression_diag
    .withColumn("lastpriordepgp_date", f.max("LastDiag").over(w_person))
)

# 3. Pivot wider
prior_depression_diag = (
    prior_depression_diag
    .groupBy("person_id", "lastpriordepgp_date")
    .pivot("Cat")
    .agg(f.max("LastDiag"))
)

# label them

prior_depression_diag = (
    prior_depression_diag
    .select("person_id", "lastpriordepgp_date",
            f.col('Depression').alias('lastpriordepressiongp_date'),
            f.col('DEP_ADMIN').alias('lastpriordepadmingp_date'),
            )
)

#Now combine with first ever diagnosis
prior_depression = (
    prior_depression_earliestGP
    .join(prior_depression_diag, 'person_id'))

#Do the same for HES
prior_depression_earliestHES = (
    hes_apc_matched_prior
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_depression_earliestHES = (
    prior_depression_earliestHES
    .groupBy('person_id')
    .agg(
        f.first('date').alias('firstpriordephes_date'),
        f.first('flag').alias('priordephes'))
)

#Find if they have depression in three years in HES
prior_depression_3yrlatest = (
    hes_apc_matched_3yr
    .groupBy("person_id")
    .agg(f.max("date").alias("last3yrdephes_date"))
    .withColumn('dep3yrhes', f.lit(1))
)



# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Aggregate sensitivity events

# COMMAND ----------

# 1. Get LastDiag per person_id + cat
prior_dep_sens = (
    hes_apc_matched_sens
    .groupBy("person_id")
    .agg(f.max("date").alias("lastsensdep_date"))
    .withColumn('sensdep', f.lit(1))
)



# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Aggregate follow up events

# COMMAND ----------


_win = Window.partitionBy('person_id').orderBy('date')

# Our starting table here might have multiple records per patient, but as with most projects we will eventually need this at patient level (one row per patient). We therefore prioritise the earliest, and if multiple still, those from gdppr

fu_depression_earliestgp = (
    gdppr_matched_fu
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

fu_depression_earliestgp = (
    fu_depression_earliestgp
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('fudepgp'),
        f.first('date').alias('firstfudepgp_date'),
    )
)

fu_depression_earliesthes = (
    hes_apc_matchedfu
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

fu_depression_earliesthes = (
    fu_depression_earliesthes
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('fudephes'),
        f.first('date').alias('firstfudephes_date'),
    )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant depression information columns to the respective individuals

cohort = load_table('cohort_smi')

cohort_depr = (
    cohort
    .join(
        prior_depression,
        on='person_id', how='left'
    )
    .join(
        prior_depression_earliestHES,
        on='person_id', how='left'
    )
    .join(
        prior_depression_3yrlatest,
        on='person_id', how='left'
    )
    .join(
        prior_dep_sens,
        on='person_id', how='left'
    ) 
    .join(
        fu_depression_earliestgp,
        on='person_id', how='left'
    )
    .join(
        fu_depression_earliesthes,
        on='person_id', how='left'
    )
)
    
save_table(cohort_depr, 'cohort_depr')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_depr = load_table('cohort_depr')
display(cohort_depr.limit(250))