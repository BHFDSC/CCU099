# Databricks notebook source
# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

# MAGIC %run ./CCU099_01_parameters

# COMMAND ----------

# MAGIC %run ./functions/functions

# COMMAND ----------

from pyspark.sql import functions as f
from functions.table_management import load_table, save_table

# COMMAND ----------

# MAGIC %md
# MAGIC # 1 Load tables

# COMMAND ----------

# This table is a curated table that helps understand the pseudo id label used/assigned for each person in the datasets available
token_pseudo_id_lookup = load_table('token_pseudo_id_lookup')

# there appears to be some duplicate rows in token_pseudo_id_lookup table - remove these
token_pseudo_id_lookup = (token_pseudo_id_lookup
                          .dropDuplicates())

# This curated table provides demographic information, harmonised from multiples sources. Some information (like address aka LSOA) might vary over time and different projects may want this curated in different ways. Please familiarise yourself with how these assets are curated in the HDS Documentation pages
demographics = load_table('demographics')

all = demographics.select("person_id").count()
distinct = demographics.select("person_id").distinct().count()
print(all)
print(distinct)

all = token_pseudo_id_lookup.select("pseudo_id").count()
distinct = token_pseudo_id_lookup.select("pseudo_id").distinct().count()
print(all)
print(distinct)

display(token_pseudo_id_lookup.limit(50))
display(demographics.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Source Person IDs types

# COMMAND ----------

# Select relevant person_id flags
cohort_person_id = (
    token_pseudo_id_lookup
    .select(f.col('pseudo_id').alias('person_id'), 'valid_nhs_number')
)

all = cohort_person_id.select("person_id").count()
distinct = cohort_person_id.select("person_id").distinct().count()
print(all)
print(distinct)

# COMMAND ----------

# MAGIC %md
# MAGIC # 3 Study dates

# COMMAND ----------

# Preparing date columns based on those defined in the params notebook. This will be important for joining any time-sensitive eligibility criteria, or measurements later in the pipeline
cohort_study_dates = (
    cohort_person_id
    .withColumn('cohort_entry_start_date', f.to_date(f.lit(cohort_entry_start_date)))
    .withColumn('cohort_entry_end_date', f.to_date(f.lit(cohort_entry_end_date)))
    .withColumn('sens_entry_start_date', f.to_date(f.lit(sens_entry_start_date)))
    .withColumn('sens_entry_end_date', f.to_date(f.lit(sens_entry_end_date)))
    .withColumn('follow_up_end_date', f.to_date(f.lit(follow_up_end_date)))
    .withColumn('production_date', f.to_date(f.lit(production_date)))
)

display(cohort_study_dates.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Append invariant demographics

# COMMAND ----------

# Joining the demographic information to the cohort date information 
cohort_demographics = (
    cohort_study_dates
    .join(
        demographics
        .select('person_id', 'sex', 'date_of_birth', 'ethnicity_5_group', 'death_flag',  'date_of_death'),
        on = 'person_id', how = 'left'
    )
)

count = (
    cohort_demographics
    .groupBy("person_id")
    .count()
)
display(count)

nhs = (
    cohort_demographics
    .filter('valid_nhs_number == "true"')
)

all = nhs.select("person_id").count()
distinct = nhs.select("person_id").distinct().count()
print(all)
print(distinct)

# COMMAND ----------

# MAGIC %md
# MAGIC # 5 Save table
# MAGIC Saving table back to the database. Usually best to do this after transformations but before any extensive inspection due to 'lazy programming' in spark

# COMMAND ----------


save_table(cohort_demographics, 'cohort_demographics')

# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Display
# MAGIC
# MAGIC We read back the saved table to query and inspect further. This means most of the middle parts of the notebook do not need to be rerun every time we return to the notebook if we're only interested in the previously saved data

# COMMAND ----------



cohort_demographics = load_table('cohort_demographics')
display(cohort_demographics.limit(50))