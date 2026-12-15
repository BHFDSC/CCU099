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
    "prior_SMI": "./codelists/SMI_codelist.txt",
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
        'code', 'phenotype', 'Cat'))

display(codelist_snomed)


# COMMAND ----------

codelist_snomed = (codelist_snomed
                   .withColumn('code', f.col('code').cast('string')))
display(codelist_snomed)

# COMMAND ----------

dict_codelists_icd10 = {
    "prior_SMI": "./codelists/SMI_ICD10_codelist.txt",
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
        'code', 'phenotype', 'Cat'))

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
        f.lit(2).alias('source_priority')
    )
)



# COMMAND ----------

hes_apc_prepared = (
    hes_apc_diagnosis
    .select(
        'person_id', 'code',
        f.col('epistart').alias('date'),
        f.lit('hes_apc').alias('data_source'),
        f.lit(1).alias('source_priority')
    )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Prepare cohort dates

# COMMAND ----------

# This notebook is looking at history of a condition BEFORE the study start and also in follow up. Their history can only occur between being born and the study start date and then in follow up so that we can censor controls
cohort_prepared = (
    cohort_demographics
    .select(
        'person_id',
        f.col('date_of_birth').alias('min_date'),
        f.date_sub('cohort_entry_start_date', 1).alias('max_date'),
        f.col('date_of_birth').alias('sensmin_date'),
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

# Here the code is retrieving (inner matching) only the primary care records with the relevant disease/event of interest.

#Separate data sets for events prior to study entry and during follow up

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
    .filter("(date >= fumin_date) AND (date <= fumax_date)")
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
# MAGIC # 6 Combine

# COMMAND ----------

# Records from both primary and hospital care are combined (appended) here into one longer table

prior_smi_events = (
    gdppr_matched_prior
    .unionByName(hes_apc_matched_prior)
)

fu_smi_events = (
    gdppr_matched_fu
    .unionByName(hes_apc_matchedfu)
)

display(prior_smi_events)
# This previous steps, especially as they involve two very large datasets, can be compute-intensive so this is a good point to save to the database to avoid having to recompute them with each visit to the notebook
save_table(prior_smi_events, 'prior_smi_events')



# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate prior events

# COMMAND ----------

# We have previously defined HES sourced records as priority '1' and GP as priority '2'. Need this way because of the sensitivity analysis of HES only.
_win = Window.partitionBy('person_id').orderBy('date', 'source_priority')

# Our starting table here might have multiple records per patient, but as with most projects we will eventually need this at patient level (one row per patient). We therefore prioritise the earliest, and if multiple still, those from HES
display(prior_smi_events.limit(50))
prior_smi_earliest = (
    prior_smi_events
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_smi_earliest = (
    prior_smi_earliest
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('priorsmi'),
        f.first('date').alias('firstpriorsmi_date')
    )
)

#Then I need to find the most recent or most severe phenotype based on category

# 1. Get LastDiag per person_id + cat
prior_smi_diag = (
    prior_smi_events
    .groupBy("person_id", "Cat")
    .agg(
        f.max("date").alias("LastDiag"))
)

display(prior_smi_diag.limit(50))

# 2. Get LastEverDiag per person_id
w_person = Window.partitionBy("person_id")

prior_smi_diag = (
    prior_smi_diag
    .withColumn("lastpriorsmi_date", f.max("LastDiag").over(w_person))
)

# 3. Pivot wider
prior_smi_diag = (
    prior_smi_diag
    .groupBy("person_id", "lastpriorsmi_date")
    .pivot("Cat")
    .agg(f.max("LastDiag"))
)

# label
prior_smi_diag = (
    prior_smi_diag
    .select("person_id", "lastpriorsmi_date", 
            f.col('schizophrenia').alias('lastpriorschizophrenia_date'),
            f.col('bipolar').alias('lastpriorbipolar_date'),
            f.col('other psychosis').alias('lastpriorpsychosis_date'),
            f.col('SMI_ADMIN').alias('lastpriorsmiadmin_date'),
            )
)

#Now combine with first ever diagnosis
prior_smi_earliest_diag = (
    prior_smi_earliest
    .join(prior_smi_diag, 'person_id')
    .withColumn('priorsmi', f.lit(1)))

display(prior_smi_diag.limit(50))


# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Aggregate sensitivity events

# COMMAND ----------

# 1. Get LastDiag per person_id + cat
prior_smi_sens = (
    hes_apc_matched_sens
    .groupBy("person_id", "Cat")
    .agg(f.max("date").alias("LastDiag"))
)

# 2. Get LastEverDiag per person_id
w_person = Window.partitionBy("person_id")

priorsens_smi_diag = (
    prior_smi_sens
    .withColumn("lastsenssmi_date", f.max("LastDiag").over(w_person))
)

# 3. Pivot wider
priorsens_smi_diag = (
    priorsens_smi_diag
    .groupBy("person_id", "lastsenssmi_date")
    .pivot("Cat")
    .agg(f.max("LastDiag"))
)

# label
priorsens_smi_diag = (
    priorsens_smi_diag
    .select("person_id", "lastsenssmi_date", 
            f.col('schizophrenia').alias('lastsensschizophrenia_date'),
            f.col('bipolar').alias('lastsensbipolar_date'),
            f.col('other psychosis').alias('lastsenspsychosis_date')
            )
    .withColumn('sensmi', f.lit(1))
)

display(priorsens_smi_diag.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Aggregate follow up events

# COMMAND ----------

# We have previously defined primary care sourced records as priority '2' and hospital as priority '1'
_win = Window.partitionBy('person_id').orderBy('date', 'source_priority')

# Our starting table here might have multiple records per patient, but as with most projects we will eventually need this at patient level (one row per patient). We therefore prioritise the earliest, and if multiple still, those from gdppr

fu_smi_earliest = (
    fu_smi_events
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

fu_smi_earliest = (
    fu_smi_earliest
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('fusmi'),
        f.first('date').alias('firstfusmi_date')
    )
)

display(fu_smi_earliest.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Find HES specific events
# MAGIC

# COMMAND ----------

prior_smi_hes_last = (
    hes_apc_matched_prior
    .groupBy("person_id")
    .agg(f.max("date").alias("lastpriorsmihes_date"))
    )

prior_smi_hes_first = (
    hes_apc_matched_prior
    .groupBy("person_id")
    .agg(f.min("date").alias("firstpriorsmihes_date"))
    )

prior_smi_gp_last = (
    gdppr_matched_prior
    .groupBy("person_id")
    .agg(f.max("date").alias("lastpriorsmigp_date"))
)

prior_smi_gp_first = (
    gdppr_matched_prior
    .groupBy("person_id")
    .agg(f.min("date").alias("firstpriorsmigp_date"))
)

fu_smi_hes = (
    hes_apc_matchedfu
    .groupBy("person_id")
    .agg(f.min("date").alias("firstfusmihes_date"))
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant information columns to the respective individuals

cohort_demographics = load_table('cohort_demographics')

cohort_smi = (
    cohort_demographics
    .join(
        prior_smi_earliest_diag,
        on='person_id', how='left'
    )
    .join(
        prior_smi_hes_first,
        on='person_id', how='left'
    )
    .join(
        prior_smi_hes_last,
        on='person_id', how='left'
    )
    .join(
        prior_smi_gp_first,
        on='person_id', how='left'
    )
    .join(
        prior_smi_gp_last,
        on='person_id', how='left'
    )
    .join(
        priorsens_smi_diag,
        on='person_id', how='left'
    )
    .join(
        fu_smi_earliest,
        on='person_id', how='left'
    )
    .join(
        fu_smi_hes,
        on='person_id', how='left'
    )

    
)
display(prior_smi_earliest_diag.limit(50))    
save_table(cohort_smi, 'cohort_smi')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_smi = load_table('cohort_smi')
display(cohort_smi.limit(250))

all = cohort_smi.select("person_id").count()
distinct = cohort_smi.select("person_id").distinct().count()
print(all)
print(distinct)