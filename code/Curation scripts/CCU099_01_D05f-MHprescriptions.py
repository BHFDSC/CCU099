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

# This notebook establishes prior psychotropic meds and psychotropic meds during follow up

cohort_demographics = load_table('cohort_demographics')
meds = load_table('primary_care_meds')

display(cohort_demographics.limit(50))
display(meds.limit(50))


# COMMAND ----------

# MAGIC %md
# MAGIC # 3 Prepare dataset

# COMMAND ----------


#For prescriptions we need the BNF code, and whether it was dispensed.

meds_prepared = (
    meds
       .select(
        f.col('person_ID_DEID').alias('person_id'), 
        f.col('PrescribedBNFName').alias('name'),
        f.col('PrescribedBNFCode').alias('code'),
        f.col('NotDispensedIndicator').alias('dispensed'),
        f.col('ProcessingPeriodDate').alias('date'),
    )
)

display(meds_prepared.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Prepare cohort dates

# COMMAND ----------

# This notebook is looking at history of a condition BEFORE the study start. Their history can only occur between being born and the study start date. This code prepares that criteria to be applied later
#For medicines we only have from April 2018, so look just in that year prior. 
cohort_prepared = (
    cohort_demographics
    .select(
        'person_id',
        f.date_sub('cohort_entry_start_date', 365).alias('min_date'),
        f.date_sub('cohort_entry_start_date', 1).alias('max_date'),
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

meds_matched = (
    meds_prepared
    .withColumn('AD', f.when(f.col('code').startswith("040201") == True, "Antipsychotic").otherwise(
        f.when(f.col('code').startswith("040202") == True, "Antipsychotic depot").otherwise(
            f.when(f.col('code').startswith("040203") == True, "bipolar med").otherwise(
                f.when(f.col('code').startswith("0408010H0") == True, "bipolar med").otherwise(
                 f.when(f.col('code').startswith("040301") == True, "tricyclic AD").otherwise(
                      f.when(f.col('code').startswith("040303") == True, "SSRI AD").otherwise(
                          f.when(f.col('code').startswith("0403") == True, "other AD")
    )))))))
    .withColumn('Include', f.when(f.col('AD').isNull() , 0).otherwise(1))
    .filter('Include = 1')
    .join(
        cohort_prepared,
        on='person_id', how='inner'
    ))

meds_matched_prior = (
    meds_matched    
    .filter("(date >= min_date) AND (date <= max_date)")
)

meds_matchedfu = (
    meds_matched
    .filter("(date >= fumin_date) AND (date <= fumax_date)")
)

display(meds_matched.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Don't combine as no GDPPR data

# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate

# COMMAND ----------

prior_meds_latest = (
    meds_matched_prior
    .groupBy("person_id", "AD")
    .agg(f.max("date").alias("LastMed"))
)

# 2. Get LastEverDiag per person_id
w_person = Window.partitionBy("person_id")

prior_meds_latest = (
    prior_meds_latest
    .withColumn("last1yrmed_date", f.max("LastMed").over(w_person))
)

# 3. Pivot wider
prior_meds_latest = (
    prior_meds_latest
    .groupBy("person_id", "last1yrmed_date")
    .pivot("AD")
    .agg(f.max("LastMed"))
    .withColumn('med1yr', f.lit(1))
)

prior_meds_latest = (
    prior_meds_latest
    .select("person_id", "last1yrmed_date", "med1yr",
            f.col('Antipsychotic').alias('last1yrantipsychotic_date'),
            f.col('Antipsychotic depot').alias('last1yrantipsychdepot_date'),
            f.col('bipolar med').alias('last1yrbpmed_date'),
            f.col('SSRI AD').alias('last1yrssri_date'),
            f.col('other AD').alias('last1yrotherdepmed_date'),
            f.col('tricyclic AD').alias('last1yrtricyclic_date'),
            )
)

display(prior_meds_latest.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Aggregate follow up events

# COMMAND ----------

fu_meds_first = (
    meds_matchedfu
    .groupBy("person_id")
    .agg(f.min("date").alias("firstfumed_date"))
    .withColumn("fumed", f.lit(1))
)



# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant information columns to the respective individuals

cohort = load_table('cohort_mhsds')

cohort_meds = (
    cohort
    .join(
        prior_meds_latest,
        on='person_id', how='left'
    )
    .join(
        fu_meds_first,
        on='person_id', how='left'
    )
)

save_table(cohort_meds, 'cohort_meds')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_meds = load_table('cohort_meds')
display(cohort_meds.limit(250))