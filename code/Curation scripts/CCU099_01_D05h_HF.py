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

# This notebook establishes the prior history of a diagnosis/medical event. For HF also need events during follow up

cohort_demographics = load_table('cohort_demographics')
hes_apc_diagnosis = load_table('hes_apc_diagnosis')
gdppr = load_table('gdppr', method = 'gdppr')
nhfa = load_table('nhfa_final')
deaths = load_table('deaths')
deaths_cause_of_death = load_table('deaths_cause_of_death')

display(deaths.limit(50))
display(deaths_cause_of_death.limit(50))
display(nhfa.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Prepare Codelists
# MAGIC A csv style file (or notebook that can be converted into csv) should exist for this in the codelists folder. It should be a list of codes (or labels) in a given coding system (icd10, snomed, etc) that define a concept of interest - eg myocardial infarction aka MI. This section reads them in and reformats them for further use.

# COMMAND ----------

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

codelist_snomed = (
    codelist_snomed
    .select(
        'code', 'phenotype'))

display(codelist_snomed)


# COMMAND ----------

codelist_snomed = (codelist_snomed
                   .withColumn('code', f.col('code').cast('string')))
display(codelist_snomed)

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

gdppr_prepared = (
    gdppr
    .select(
        'person_id', 'date', 'code',
        f.lit('gdppr').alias('data_source')
    )
)



# COMMAND ----------

hes_apc_prepared = (
    hes_apc_diagnosis
     .withColumn('position', f.when(f.col('diag_position') == 1, "First").otherwise("Other"))
    .select(
        'person_id', 'code', 'position',
        f.col('epistart').alias('date'),
        f.lit('hes_apc').alias('data_source')
    )
)

# COMMAND ----------

death_prepared = (
    deaths_cause_of_death
    .select(
        'person_id', 'code',
        f.col('date_of_death').alias('date'),
        f.lit('death').alias('data_source')
    )
)

# COMMAND ----------

nhfa_prepared = (
    nhfa
    .select(
        f.col('subject_id').alias('person_id'),
        f.col('admission_date').alias('date'),
        f.col('hf_diag_nicor').alias('confirmed'),
        f.col('hf_diag_nicor_order').alias('incident'),
        f.col('hf_admission_emergency').alias('emergency'),
        f.col('hf_admission_elective').alias('planned'),
        f.lit('nhfa').alias('data_source')
    )
)



# Combine emergency and planned fields and convert to numbers as will be easier to rank

nhfa_prepared = (
    nhfa_prepared
    .withColumn(
        "emergencynew", 
        f.when(f.col("emergency") == "yes", 2).otherwise(
            f.when(f.col("planned") == "yes", 1).otherwise(
                f.when(
                    (f.col("planned") == "no") & (f.col("emergency").isNull()),2).otherwise(
                            f.when(
                                (f.col("emergency") == "no") & (f.col("planned").isNull()), 1)
    ))))
    .withColumn(
        "incidentnew",
         f.when(f.col("incident") == "known prev diag", 2).otherwise(
            f.when(f.col("incident") == "new diag", 1)
    )
))

display(nhfa_prepared.limit(50))


# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Prepare cohort dates

# COMMAND ----------

# This notebook is looking at history of a condition at any time point as we use to exclude as well as for outcomes
cohort_prepared = (
    cohort_demographics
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
    )
    .filter("(date >= min_date) AND (date <= max_date)"))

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

hes_apc_matched = (
    hes_apc_matched    
    .filter("(date >= min_date) AND (date <= max_date)")
)

display(hes_apc_matched.limit(50))

# COMMAND ----------

# NHFA

nhfa_matched = (
    nhfa_prepared
    .join(
        cohort_prepared,
        on='person_id', how='inner'
    ))

nhfa_matched = (
    nhfa_matched    
    .filter("(date >= min_date) AND (date <= max_date)")
)

# Deaths
death_matched = (
    death_prepared
    .join(
        f.broadcast(codelist_icd10),
        on='code', how='inner'
    )
    .join(
        cohort_prepared,
        on='person_id', how='inner'
    ))

death_matched = (
    death_matched    
    .filter("(date >= min_date) AND (date <= max_date)")

)

# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Don't combine because need all the different sources

# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate prior events

# COMMAND ----------

# While these are called "prior" here,  they are all events from birth to end of follow up
# Grouping
_win = Window.partitionBy('person_id').orderBy('date')

# GP data, take earliest

prior_hf_gp = (
    gdppr_matched
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_hf_gp = (
    prior_hf_gp
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('hfgp'),
        f.first('date').alias('firsthf_date')
    )
)

# Hospital hf

prior_hf_hes = (
    hes_apc_matched
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_hf_hes_all = (
    prior_hf_hes
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('hfhes'),
        f.first('date').alias('firsthfhes_date')
    )
)

# First hes primary diagnosis
prior_hf_hes_primary = (
    hes_apc_matched
    .filter('position == "First"')
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('hfhes_primary'),
        f.min('date').alias("firsthfhesprimary_date")
    )
)
w_person = Window.partitionBy("person_id")

prior_hf_hes_cat = (
    hes_apc_matched
    .filter('position == "First"')
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .groupBy('person_id', 'Cat')
    .agg(
        f.min('date').alias('firsthfcat')
))

prior_hf_hes_cat = (
    prior_hf_hes_cat
    .groupBy("person_id")
    .pivot("Cat")
    .agg(f.min("firsthfcat"))
    .select("person_id", 
        f.col('CM').alias('firstprimarycm_date'),
        f.col('HF').alias('firstprimaryspechf_date'),
        f.col('HESDeath').alias('firstprimarynonnhfa_date')
            ))

# deaths

prior_hf_death = (
    death_matched
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

prior_hf_death = (
    prior_hf_death
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('hfdeath'),
        f.first('date').alias('firsthfdeath_date')
    )
)

# nhfa

#grouping for nhfa
prior_hf_nhfa = (
    nhfa_matched
    .withColumn('hfnhfa', f.lit(1))
    .groupBy('person_id','hfnhfa')
    .agg(
        f.min('date').alias('firsthfnhfa_date'),
        f.max('incidentnew').alias('incident1'),
        f.max('emergencynew').alias('emergency1'),
    )
)

prior_hf_nhfa = (
    prior_hf_nhfa
    .withColumn(
        'incident',
         f.when(f.col("incident1") == 2, "known prev diag").otherwise(
            f.when(f.col("incident1") == 1, "new diag")
))
    .withColumn(
        'emergency',
         f.when(f.col("emergency1") == 2, "emergency").otherwise(
            f.when(f.col("emergency1") == 1, "planned")
))
    .select('person_id','hfnhfa', 'firsthfnhfa_date', 'incident', 'emergency'))
    
prior_hf_nhfa_confirmed = (
    nhfa_matched
    .filter('confirmed == "yes"')
    .withColumn('hfnhfa_confirmed', f.lit(1))
    .groupBy('person_id','hfnhfa_confirmed')
    .agg(
        f.min('date').alias('firsthfnhfaconf_date'),
        f.max('incidentnew').alias('incidentconf1'),
        f.max('emergencynew').alias('emergencyconf1'),
    )
)

prior_hf_nhfa_confirmed = (
    prior_hf_nhfa_confirmed
    .withColumn(
        'incidentconf',
         f.when(f.col("incidentconf1") == 2, "known prev diag").otherwise(
            f.when(f.col("incidentconf1") == 1, "new diag")
))
    .withColumn(
        'emergencyconf',
         f.when(f.col("emergencyconf1") == 2, "emergency").otherwise(
            f.when(f.col("emergencyconf1") == 1, "planned")
))
    .select('person_id','hfnhfa_confirmed', 'firsthfnhfaconf_date', 'incidentconf', 'emergencyconf'))


display(prior_hf_hes_primary.limit(50))
display(prior_hf_hes_primary.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant prior_MI information columns to the respective individuals

cohort = load_table('cohort_dementia')
#prior_smi_earliest_diag = load_table('prior_mi_earliest')

cohort_hf = (
    cohort
    .join(
        prior_hf_gp,
        on='person_id', how='left'
    )
    .join(
        prior_hf_hes_all,
        on='person_id', how='left'
    )
    .join(
        prior_hf_hes_primary,
        on='person_id', how='left'
    )
    .join(
        prior_hf_hes_cat,
        on='person_id', how='left'
    )
    .join(
        prior_hf_death,
        on='person_id', how='left'
    )
    .join(
        prior_hf_nhfa,
        on='person_id', how='left'
    )
    .join(
        prior_hf_nhfa_confirmed,
        on='person_id', how='left'
    )
)

display(cohort_hf.limit(50))
    
save_table(cohort_hf, 'cohort_hf')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_hf = load_table('cohort_hf')
display(cohort_hf.limit(250))
cohort_hf.groupBy('hfdeath').count().show()
cohort_hf.groupBy('hfgp').count().show()
cohort_hf.groupBy('hfnhfa').count().show()
cohort_hf.groupBy('hfhes').count().show()