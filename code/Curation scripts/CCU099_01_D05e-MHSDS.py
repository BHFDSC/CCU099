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

# This notebook establishes prior contact with MHSDS and contact during follow up

cohort_demographics = load_table('cohort_demographics')
mhsds = load_table('mhsds')

display(cohort_demographics.limit(50))
display(mhsds.limit(50))


# COMMAND ----------

# MAGIC %md
# MAGIC # 3 Prepare dataset

# COMMAND ----------


#For MHSDS we are just interested in contact

mhsds_prepared = (
    mhsds
       .select(
        f.col('person_id_deid').alias('person_id'), 
        f.col('recordstartdate').alias('date')
    )
)

display(mhsds_prepared.limit(50))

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
        f.date_sub('cohort_entry_start_date', 1096).alias('min_date'),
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

mhsds_matched = (
    mhsds_prepared
    .join(
        cohort_prepared,
        on='person_id', how='inner'
    ))

mhsds_matched_prior = (
    mhsds_matched    
    .filter("(date >= min_date) AND (date <= max_date)")
)

mhsds_matchedfu = (
    mhsds_matched
    .filter("(date >= fumin_date) AND (date <= fumax_date)")
)


# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Don't combine as no GDPPR data

# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Aggregate

# COMMAND ----------

prior_mhsds_3yrlatest = (
   mhsds_matched_prior
    .groupBy("person_id")
    .agg(f.max("date").alias("last3yrmhsds_date"))
    .withColumn('mhsds3yr', f.lit(1))
)

prior_mhsds_3yrearliest = (
   mhsds_matched_prior
    .groupBy("person_id")
    .agg(f.min("date").alias("first3yrmhsds_date"))
)


# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Aggregate follow up events

# COMMAND ----------

_win = Window.partitionBy('person_id').orderBy('date')

fu_mhsds_first = (
    mhsds_matchedfu
    .withColumn('rank', f.row_number().over(_win))
    .filter('rank = 1')
    .withColumn('flag', f.lit(1))
)

fu_mhsds_first = (
    fu_mhsds_first
    .groupBy('person_id')
    .agg(
        f.first('flag').alias('fumhsds'),
        f.first('date').alias('firstfumhsds_date'),
    )
)
display(fu_mhsds_first.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Match with cohort

# COMMAND ----------

# We now retrieve the cohort from earlier to add the relevant information columns to the respective individuals

cohort = load_table('cohort_anx')

cohort_mhsds = (
    cohort
    .join(
        prior_mhsds_3yrlatest,
        on='person_id', how='left'
    )
    .join(
        prior_mhsds_3yrearliest,
        on='person_id', how='left'
    )
    .join(
        fu_mhsds_first,
        on='person_id', how='left'
    )
)

save_table(cohort_mhsds, 'cohort_mhsds')

# COMMAND ----------

# MAGIC %md
# MAGIC # 9 Display

# COMMAND ----------

cohort_mhsds = load_table('cohort_mhsds')
display(cohort_mhsds.limit(250))