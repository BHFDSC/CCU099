# Databricks notebook source
# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

# MAGIC %run ./CCU099_01_parameters

# COMMAND ----------

from pyspark.sql import functions as f, DataFrame
from pyspark.sql.window import Window
from functions import load_table, save_table, read_csv_file
from functools import reduce
from pyspark.sql.functions import col

# COMMAND ----------

# MAGIC %md
# MAGIC # 1 Load tables
# MAGIC
# MAGIC Refer to Table Directory notebook to understand the shorthand names for the tables being loaded.

# COMMAND ----------

# This notebook establishes the prior history of a diagnosis/medical event - so begins with hes and gdppr tables where medical history is most complete

cohort_final = load_table('cohort_final')
hes_apc_diagnosis = load_table('hes_apc_diagnosis')

display(hes_apc_diagnosis.limit(50))
cohort_final.groupBy('matched').count().show()


# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Prepare Codelists
# MAGIC A csv style file (or notebook that can be converted into csv) should exist for this in the codelists folder. It should be a list of codes (or labels) in a given coding system (icd10, snomed, etc) that define a concept of interest - eg myocardial infarction aka MI. This section reads them in and reformats them for further use.

# COMMAND ----------

dict_codelists_icd10 = {
    "first_hf": "./codelists/hf_ICD10_codelist.txt",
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

hes_apc_prepared = (
    hes_apc_diagnosis
     .withColumn('position', f.when(f.col('diag_position') <4, "First").otherwise("Other"))
    .select(
        'person_id', 'code', 'position',
        f.col('epistart').alias('date'),
        f.lit('hes_apc').alias('data_source')
    )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Prepare cohort dates

# COMMAND ----------

# This notebook is looking at history of a condition at any time point as we use to exclude as well as for outcomes
cohort_prepared = (
    cohort_final
    .select(
        'person_id',
        f.col('date_of_birth').alias('min_date'),
        f.col('follow_up_end_date').alias('max_date')
    )
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 5 Perform matching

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

hes_apc_matched = (
    hes_apc_matched    
    .filter("(date >= min_date) AND (date <= max_date)")
)

display(hes_apc_matched.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Don't combine because need all the different sources

# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate prior events

# COMMAND ----------


# Grouping
_win = Window.partitionBy('person_id').orderBy('date')

# Hospital hf

hf_hes = (
    hes_apc_matched
    .filter('position == "First"')
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('hfhes_onethree'),
        f.min('date').alias("firsthfhes_onethree_date")
)
)


# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant information columns to the respective individuals

cohort = load_table('cohort_final')

cohort_final_hf = (
    cohort
    .join(
        hf_hes,
        on='person_id', how='left'
    )
)

display(cohort_final_hf.limit(50))

#19 May 2026: Just updated original HF script, join here rather than re-run

hf = load_table('cohort_hf')
hf = (
    hf
    .select("person_id", "hfhes_primary", "firsthfhesprimary_date")
    .withColumnRenamed("hfhes_primary", "hfhes_primary_v2")
    .withColumnRenamed("firsthfhesprimary_date", "firsthfhesprimary_datev2")
)

cohort_final_hf = (
    cohort_final_hf
    .join(
        hf,
        on='person_id', how='left')
)
    
save_table(cohort_final_hf, 'cohort_final_hf')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_hf = load_table('cohort_final_hf')
display(cohort_hf.limit(250))



# COMMAND ----------

check = (
    cohort_final_hf
    .filter("hfhes_primary_v2 = 1 AND hfhes_onethree = 0")
    .select("person_id")
)

display(check)


# COMMAND ----------

# Check SNOMED codes

gdppr = load_table('gdppr', method = 'gdppr')

dict_codelists_snomed = {
    "first_hf": "./codelists/hf_codelist.txt",
}

list_codelists_snomed = [
    read_csv_file(codelist_path)
    .withColumn('phenotype', f.lit(phenotype))
    .withColumnRenamed('SNOMED_code', 'code')
    for phenotype, codelist_path in dict_codelists_snomed.items()
]

codelist_snomed = reduce(DataFrame.unionByName, list_codelists_snomed)

codelist_snomed = (codelist_snomed
                   .withColumn('code', f.col('code').cast('string')))
display(codelist_snomed)

gdppr_prepared = (
    gdppr
    .select(
        'person_id', 'date', 'code',
        f.lit('gdppr').alias('data_source')
    )
)

cohort_final = load_table('cohort_final')

cohort_prepared = (
    cohort_final
    .select(
        'person_id',
        f.col('date_of_birth').alias('min_date'),
        f.col('follow_up_end_date').alias('max_date')
    )
)

gdppr_matched = (
    gdppr_prepared
    .join(
        f.broadcast(codelist_snomed),
        on='code', how='inner'
    )
    .join(
        cohort_prepared,
        on='person_id', how='inner'
    )
    .filter("(date >= min_date) AND (date <= max_date)"))

_win = Window.partitionBy('person_id').orderBy('date')

prior_hf_gp = (
    gdppr_matched
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_hf_gp = (
    prior_hf_gp
    .groupBy('person_id','SNOMED_code_description' )
    .agg(
        f.first('flag').alias('hfgp'),
        f.first('date').alias('firsthf_date')
    )
)

display(prior_hf_gp.limit(10))

category_counts = (
    prior_hf_gp.groupBy("SNOMED_code_description")
      .count()
      .orderBy("count", ascending=False)
)

display(category_counts)

vague = (
    prior_hf_gp.filter(
    col("SNOMED_code_description").isin(["Cardiac asthma (disorder)", "Chronic cor pulmonale (disorder)", "Chronic pulmonary heart disease (disorder)"])
)
)

vague_all = (
    gdppr_matched
    .join(
        f.broadcast(vague),
        on='person_id', how='inner'
    ))

display(vague_all)