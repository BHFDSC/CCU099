# Databricks notebook source
# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

# MAGIC %run ./CCU099_01_parameters

# COMMAND ----------

from pyspark.sql import functions as f, DataFrame
from pyspark.sql.window import Window
from functions import load_table, save_table, write_csv_file, apply_inclusion_criteria
from functools import reduce
import datetime

# COMMAND ----------

# MAGIC %md
# MAGIC # 1 Load tables

# COMMAND ----------

cohort = load_table('cohort_flag')
display(cohort.limit(50))

all = cohort.select(f.count(cohort.person_id)).show()
distinct = cohort.select(f.count_distinct(cohort.person_id)).show()

gdppr = load_table('gdppr', method = 'gdppr')

# find first ever recorded activity in GDPPR
gdppr = (
    gdppr
    .groupBy("person_id")
    .agg(f.min('record_date').alias('min_gdppr_date'))
    .withColumn('in_gdppr', f.lit(1))
)

display(gdppr.limit(50))    
cohort = (
    cohort
    .join(
        gdppr,
        on='person_id', how='left'  
    )
    .withColumnRenamed('firsthf_date', 'firsthfgp_date')
)


# COMMAND ----------

# MAGIC %run ./functions/functions

# COMMAND ----------

count_var(cohort, 'person_id')

# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Create required inclusion columns

# COMMAND ----------

cohort_pre_exclusions = (
    cohort
    .withColumn('age_on_mh', f.datediff('mh2019_date', 'date_of_birth') / 365.25)
    .withColumn('age_on_index', f.datediff('cohort_entry_end_date', 'date_of_birth') / 365.25)
    .withColumn('prior_hf', f.when(f.col('firsthfgp_date')<f.col('cohort_entry_end_date'), 1).otherwise(
        f.when(f.col('firsthfhes_date')<f.col('cohort_entry_end_date'), 1).otherwise(
            f.when(f.col('firsthfdeath_date')<f.col('cohort_entry_end_date'), 1).otherwise(
                f.when(f.col('firsthfnhfa_date')<f.col('cohort_entry_end_date'), 1).otherwise(0)))))
    .withColumn('prior_dementia', f.when(f.datediff('firstdementia_date', 'mh2019_date') < 183, 1).otherwise(0))
    .withColumn('row_id', f.monotonically_increasing_id())
    .withColumn('age_on_index_sens', f.datediff('sens_entry_end_date', 'date_of_birth') / 365.25)
    .withColumn('age_on_mh_sens', f.datediff('mh2018_date', 'date_of_birth') / 365.25)
    .withColumn('prior_dementia_sens', f.when(f.datediff('firstdementia_date', 'mh2018_date') < 183, 1).otherwise(0))
    .withColumn('prior_hfsens', f.when(f.col('firsthfgp_date')<f.col('sens_entry_end_date'), 1).otherwise(
        f.when(f.col('firsthfhes_date')<f.col('sens_entry_end_date'), 1).otherwise(
            f.when(f.col('firsthfdeath_date')<f.col('sens_entry_end_date'), 1).otherwise(
                f.when(f.col('firsthfnhfa_date')<f.col('sens_entry_end_date'), 1).otherwise(0)))))
)

cohort_pre_exclusions.crosstab("case2019", "case2018").show()


# COMMAND ----------

# MAGIC %md
# MAGIC # 3 Specify inclusion rules all patients main analysis

# COMMAND ----------

inclusion_criteria = {
    "with_valid_nhs_number": "valid_nhs_number IS TRUE",
    "with_in_gdppr": "in_gdppr == 1",
    "valid_date_of_birth": f"(date_of_birth > '1793-01-01') AND (date_of_birth < '{production_date}')",
    "valid_age_on_index": "(age_on_index >= 18) AND (age_on_index <= 100)",
    "known_sex_male_or_female": "(sex = 'M') OR (sex = 'F')",
    "valid_date_of_death": f"""
        (death_flag IS NULL)
        OR (
            (death_flag = 1) AND (date_of_death > '{cohort_entry_end_date}') AND (date_of_death < '{production_date}')
            AND (date_of_death >= date_of_birth)
        )
    """,
    "with_min_gdppr_date":  f"(min_gdppr_date <= '{cohort_entry_start_date}')",
    "not_admin": "(case2019==1) OR (case2019==0)",
    "with_no_prior_hf": "prior_hf == 0",
    "case_no_prior_dementia": "((case2019==1) AND (prior_dementia==0)) OR (case2019==0)",
    "case_valid_age_on_mh": "((case2019==1) AND (age_on_mh >= 18)) OR (case2019==0)",
    "no_mh_sixmo": "(case2019 ==1) OR ((case2019==0) AND  mhfu_date>cohort_entry_end_date) OR ((case2019==0) AND  (mhfu == 0))"
}

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Apply inclusion criteria

# COMMAND ----------

cohort_filtered = apply_inclusion_criteria(
    cohort=cohort_pre_exclusions,
    inclusion_criteria=inclusion_criteria,
    flowchart_table='inclusion_flowchart',
)
count_var(cohort_filtered, 'person_id')
save_table(cohort_filtered, 'cohort_filtered')

cohort_filtered = load_table('cohort_filtered')
count_var(cohort_filtered, 'person_id')

cohort_filtered.crosstab("case2019", "case2018").show()

# COMMAND ----------

# MAGIC %md
# MAGIC # 5 Inclusion flowchart

# COMMAND ----------

inclusion_flowchart = load_table('inclusion_flowchart')
display(inclusion_flowchart)

# COMMAND ----------

# MAGIC %md
# MAGIC # Sensitivity inclusion columns

# COMMAND ----------

sens_pre_exclusions = (
    cohort_pre_exclusions
)

sens_pre_exclusions.crosstab("case2019", "case2018").show()

# COMMAND ----------

# MAGIC %md
# MAGIC # Sensitivity rules

# COMMAND ----------

sens_criteria = {
    "with_valid_nhs_number": "valid_nhs_number IS TRUE",
    "valid_date_of_birth": f"(date_of_birth > '1793-01-01') AND (date_of_birth < '{production_date}')",
    "valid_age_on_index": "(age_on_index_sens >= 18) AND (age_on_index_sens <= 100)",
    "known_sex_male_or_female": "(sex = 'M') OR (sex = 'F')",
    "valid_date_of_death": f"""
        (death_flag IS NULL)
        OR (
            (death_flag = 1) AND (date_of_death > '{sens_entry_end_date}') AND (date_of_death < '{production_date}')
            AND (date_of_death >= date_of_birth)
        )
    """,
    "with_no_prior_hf": "prior_hfsens == 0",
    "case_no_prior_dementia": "((case2018==1) AND (prior_dementia_sens==0)) OR (case2018==0)",
    "case_valid_age_on_mh": "((case2018==1) AND (age_on_mh_sens >= 18)) OR (case2018==0)",
    "no_mh_sixmo": "(case2018 ==1) OR ((case2018==0) AND  mhfu_date_sens>sens_entry_end_date) OR ((case2018==0) AND  mhfu_sens == 0)",
    "region present": "region != 'none'"
}


# COMMAND ----------

# MAGIC %md
# MAGIC # sensitivity apply

# COMMAND ----------

cohort_filtered_sens = apply_inclusion_criteria(
    cohort=sens_pre_exclusions,
    inclusion_criteria=sens_criteria,
    flowchart_table='sens_flowchart',
)

save_table(cohort_filtered_sens, 'cohort_filtered_sens')

cohort_filtered_sens.crosstab("case2019", "case2018").show()

# COMMAND ----------

# MAGIC %md
# MAGIC
# MAGIC # sensitivity flow

# COMMAND ----------

inclusion_flowchart_sens = load_table('sens_flowchart')
display(inclusion_flowchart_sens)

cohort_filtered

# COMMAND ----------

cohort_filtered.groupBy('hfdeath').count().show()
cohort_filtered.groupBy('hfgp').count().show()
cohort_filtered.groupBy('hfnhfa').count().show()
cohort_filtered.groupBy('hfhes').count().show()
cohort_filtered.groupBy('prior_hf').count().show()
cohort_filtered.groupBy('prior_dementia').count().show()