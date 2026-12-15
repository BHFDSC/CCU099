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

# This notebook establishes first prescription of loop diuretics

cohort_comorb = load_table('cohort_comorb')
meds = load_table('primary_care_meds')

display(cohort_comorb.limit(50))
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

cohort_prepared = (
    cohort_comorb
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
# And a similar approach is taken for records sourced from hospital care rather than primary care

meds_matched = (
    meds_prepared
    .withColumn('Loop', f.when(f.col('code').startswith("020202") == True, 1).otherwise(0))
    .filter('Loop = 1')
    .join(
        cohort_prepared,
        on='person_id', how='inner'
    ))

meds_matched_prior = (
    meds_matched    
    .filter("(date >= min_date) AND (date <= max_date)")
)

display(meds_matched.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Don't combine as no GDPPR data

# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate

# COMMAND ----------

meds_earliest = (
    meds_matched_prior
    .groupBy("person_id")
    .agg(f.min("date").alias("firstloop_date"))
    .withColumn("loop", f.lit(1))
)

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant prior_MI information columns to the respective individuals

cohort = load_table('cohort_comorb')

cohort_loop = (
    cohort
    .join(
        meds_earliest,
        on='person_id', how='left'
)
)
save_table(cohort_loop, 'cohort_loop')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_loop = load_table('cohort_loop')
display(cohort_loop.limit(250))